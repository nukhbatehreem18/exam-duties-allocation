import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/domain/duty_sheet.dart';
import 'package:exam_duties_allocation/domain/roster_report.dart';
import 'package:exam_duties_allocation/models/duty.dart';
import 'package:exam_duties_allocation/models/exam_session.dart';
import 'package:exam_duties_allocation/models/roster_version.dart';
import 'package:exam_duties_allocation/models/staff.dart';

void main() {
  final people = [
    const Staff(
        id: 's1',
        name: 'Sara',
        email: 's1@bahria.edu.pk',
        maxDuties: 3,
        maxMinutes: 600),
    const Staff(
        id: 's2',
        name: 'Ali',
        email: 's2@bahria.edu.pk',
        maxDuties: 3,
        maxMinutes: 600),
  ];

  // 1 Dec 2026 is a Tuesday.
  final exam = ExamSession(
    id: 'a',
    course: 'Course A',
    room: 'Room 1',
    start: DateTime(2026, 12, 1, 9, 0),
    end: DateTime(2026, 12, 1, 11, 0),
    requiredInvigilators: 2,
  );

  RosterVersion version(List<Duty> duties, {int vacancies = 0}) =>
      RosterVersion(
        number: 3,
        duties: duties,
        staff: people,
        exams: [exam],
        vacancyCount: vacancies,
        publishedBy: 'Coordinator',
        publishedAt: DateTime.utc(2026, 12, 2, 10, 0),
        changes: const [],
      );

  const duties = [
    Duty(staffId: 's1', examId: 'a'),
    Duty(staffId: 's2', examId: 'a'),
  ];
  final entry = ReportEntry(exam, 'Sara');

  test('headers and cells always have the same number of columns', () {
    for (final view in ReportView.values) {
      expect(sheetCells(view, entry).length, sheetHeaders(view).length);
    }
  });

  test('staff view cells show course, room, date and time', () {
    expect(sheetCells(ReportView.staff, entry),
        ['Course A', 'Room 1', 'Tue, 1 Dec 2026', '9:00 AM - 11:00 AM']);
  });

  test('date and room view cells end with the staff name', () {
    expect(sheetCells(ReportView.date, entry),
        ['Course A', 'Room 1', '9:00 AM - 11:00 AM', 'Sara']);
    expect(sheetCells(ReportView.room, entry),
        ['Course A', 'Tue, 1 Dec 2026', '9:00 AM - 11:00 AM', 'Sara']);
  });

  test('the file name contains the version and the view', () {
    final v = version(duties);
    expect(dutySheetFileName(v, ReportView.staff), 'duty_sheet_v3_by_staff.pdf');
    expect(dutySheetFileName(v, ReportView.date), 'duty_sheet_v3_by_date.pdf');
    expect(dutySheetFileName(v, ReportView.room), 'duty_sheet_v3_by_room.pdf');
  });

  test('a real PDF is created for every view', () async {
    final v = version(duties, vacancies: 1);

    for (final view in ReportView.values) {
      final bytes = await buildDutySheetPdf(version: v, view: view);
      expect(bytes.length, greaterThan(500));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    }
  });

  test('an empty roster still gives a valid PDF', () async {
    final v = version(const [], vacancies: 2);

    for (final view in ReportView.values) {
      final bytes = await buildDutySheetPdf(version: v, view: view);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    }
  });

  test('duty counts use the right singular and plural', () {
    expect(dutyCountText(0), '0 duties');
    expect(dutyCountText(1), '1 duty');
    expect(dutyCountText(2), '2 duties');
  });
}