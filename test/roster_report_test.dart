import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/domain/roster_report.dart';
import 'package:exam_duties_allocation/models/duty.dart';
import 'package:exam_duties_allocation/models/exam_session.dart';
import 'package:exam_duties_allocation/models/roster_version.dart';
import 'package:exam_duties_allocation/models/staff.dart';

void main() {
  Staff staff(String id, String name) => Staff(
        id: id,
        name: name,
        email: '$id@bahria.edu.pk',
        maxDuties: 3,
        maxMinutes: 600,
      );

  ExamSession exam(String id, String room, int day, int sh, int eh) =>
      ExamSession(
        id: id,
        course: 'Course $id',
        room: room,
        start: DateTime(2026, 12, day, sh, 0),
        end: DateTime(2026, 12, day, eh, 0),
        requiredInvigilators: 2,
      );

  RosterVersion version(
          List<Staff> people, List<ExamSession> exams, List<Duty> duties) =>
      RosterVersion(
        number: 1,
        duties: duties,
        staff: people,
        exams: exams,
        vacancyCount: 0,
        publishedBy: 'Coordinator',
        publishedAt: DateTime.utc(2026, 12, 2, 10, 0),
        changes: const [],
      );

  // 1 Dec is a Tuesday, 2 Dec is a Wednesday.
  // Names are not in id order, so the sorting is really tested.
  final people = [staff('s1', 'Sara'), staff('s2', 'Ali'), staff('s3', 'Hina')];
  final exams = [
    exam('a', 'Room 1', 1, 9, 11), // 120 min
    exam('b', 'room 1 ', 1, 11, 13), // 120 min, same room, other spelling
    exam('c', 'Room 2', 2, 9, 10), // 60 min
  ];
  const duties = [
    Duty(staffId: 's1', examId: 'a'),
    Duty(staffId: 's2', examId: 'a'),
    Duty(staffId: 's2', examId: 'b'),
    Duty(staffId: 's1', examId: 'c'),
  ];
  final v = version(people, exams, duties);

  List<String> ids(ReportSection s) => s.entries.map((e) => e.exam.id).toList();

  test('by staff: sorted by name, with duties and total minutes', () {
    final report = buildReport(v, ReportView.staff);

    expect(report.map((s) => s.title), ['Ali', 'Hina', 'Sara']);
    expect(ids(report[0]), ['a', 'b']);
    expect(report[0].totalMinutes, 240);
    expect(ids(report[2]), ['a', 'c']);
    expect(report[2].totalMinutes, 180);
  });

  test('by staff: a person without duties is still listed', () {
    final hina = buildReport(v, ReportView.staff)[1];

    expect(hina.title, 'Hina');
    expect(hina.entries, isEmpty);
    expect(hina.totalMinutes, 0);
  });

  test('by date: one section per day, sorted', () {
    final report = buildReport(v, ReportView.date);

    expect(report.map((s) => s.title), ['Tue, 1 Dec 2026', 'Wed, 2 Dec 2026']);
    expect(ids(report[0]), ['a', 'a', 'b']);
    expect(report[0].entries.map((e) => e.staffName), ['Ali', 'Sara', 'Ali']);
    expect(ids(report[1]), ['c']);
  });

  test('by room: the same room with another spelling is one section', () {
    final report = buildReport(v, ReportView.room);

    expect(report.map((s) => s.title), ['Room 1', 'Room 2']);
    expect(ids(report[0]), ['a', 'a', 'b']);
    expect(report[0].totalMinutes, 360);
    expect(report[1].totalMinutes, 60);
  });

  test('a duty whose exam is missing is skipped', () {
    final broken = version(people, exams, [
      ...duties,
      const Duty(staffId: 's1', examId: 'gone'),
    ]);

    final entries = buildReport(broken, ReportView.date)
        .expand((s) => s.entries)
        .length;
    expect(entries, 4);
  });

  test('a duty of a person who is not in the staff list is not lost', () {
    final report = buildReport(
      version(const [], exams, const [Duty(staffId: 's9', examId: 'a')]),
      ReportView.staff,
    );

    expect(report.length, 1);
    expect(report.first.title, 's9');
    expect(ids(report.first), ['a']);
  });

  test('an empty roster gives empty date and room reports', () {
    final empty = version(people, exams, const []);

    expect(buildReport(empty, ReportView.date), isEmpty);
    expect(buildReport(empty, ReportView.room), isEmpty);

    final byStaff = buildReport(empty, ReportView.staff);
    expect(byStaff.length, 3);
    expect(byStaff.every((s) => s.entries.isEmpty), true);
  });

  test('the order of the duties does not change the report', () {
    final reversed = version(people, exams, duties.reversed.toList());

    for (final view in ReportView.values) {
      final a = buildReport(v, view);
      final b = buildReport(reversed, view);
      expect(b.map((s) => s.title), a.map((s) => s.title));
      expect(b.map((s) => ids(s).join()), a.map((s) => ids(s).join()));
    }
  });
}