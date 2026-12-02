import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/domain/my_duties.dart';
import 'package:exam_duties_allocation/models/duty.dart';
import 'package:exam_duties_allocation/models/exam_session.dart';
import 'package:exam_duties_allocation/models/roster_version.dart';

void main() {
  ExamSession exam(String id, int sh, int eh) => ExamSession(
        id: id,
        course: 'Course $id',
        room: 'R-$id',
        start: DateTime(2026, 12, 1, sh, 0),
        end: DateTime(2026, 12, 1, eh, 0),
        requiredInvigilators: 1,
      );

  RosterVersion version(List<Duty> duties, List<ExamSession> exams) =>
      RosterVersion(
        number: 1,
        duties: duties,
        staff: const [],
        exams: exams,
        vacancyCount: 0,
        publishedBy: 'Coordinator',
        publishedAt: DateTime.utc(2026, 12, 2, 10, 0),
        changes: const [],
      );

  final exams = [exam('a', 9, 11), exam('b', 11, 13), exam('c', 14, 15)];

  test('returns only the duties of the given staff member', () {
    final v = version(const [
      Duty(staffId: 's1', examId: 'a'),
      Duty(staffId: 's2', examId: 'b'),
      Duty(staffId: 's1', examId: 'c'),
    ], exams);

    expect(examsForStaff(v, 's1').map((e) => e.id), ['a', 'c']);
    expect(examsForStaff(v, 's2').map((e) => e.id), ['b']);
  });

  test('the result is sorted by start time', () {
    final v = version(const [
      Duty(staffId: 's1', examId: 'c'),
      Duty(staffId: 's1', examId: 'a'),
    ], exams);

    expect(examsForStaff(v, 's1').map((e) => e.id), ['a', 'c']);
  });

  test('a person without duties gets an empty list', () {
    final v = version(const [Duty(staffId: 's1', examId: 'a')], exams);
    expect(examsForStaff(v, 's9'), isEmpty);
  });

  test('a duty whose exam is missing from the version is skipped', () {
    final v = version(const [
      Duty(staffId: 's1', examId: 'a'),
      Duty(staffId: 's1', examId: 'gone'),
    ], exams);

    expect(examsForStaff(v, 's1').map((e) => e.id), ['a']);
  });
}