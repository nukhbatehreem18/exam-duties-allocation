import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/domain/staff_notifications.dart';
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

  RosterVersion version(int number, List<Duty> duties, List<ExamSession> exams) =>
      RosterVersion(
        number: number,
        duties: duties,
        staff: const [],
        exams: exams,
        vacancyCount: 0,
        publishedBy: 'Coordinator',
        publishedAt: DateTime.utc(2026, 12, 2, 10, 0).add(Duration(hours: number)),
        changes: const [],
      );

  final exams = [exam('a', 9, 11), exam('b', 11, 13), exam('c', 14, 15)];

  List<String> ids(DutyNotification n) =>
      n.changes.map((c) => c.exam.id).toList();

  test('version 1 lists every duty of the person as added', () {
    final list = notificationsFor([
      version(1, const [
        Duty(staffId: 's1', examId: 'a'),
        Duty(staffId: 's1', examId: 'c'),
        Duty(staffId: 's2', examId: 'b'),
      ], exams),
    ], 's1');

    expect(list.length, 1);
    expect(list.first.versionNumber, 1);
    expect(list.first.changes.every((c) => c.kind == ChangeKind.added), true);
    expect(ids(list.first), ['a', 'c']);
  });

  test('a person without duties gets no notification', () {
    final list = notificationsFor([
      version(1, const [Duty(staffId: 's1', examId: 'a')], exams),
    ], 's9');

    expect(list, isEmpty);
  });

  test('a replacement notifies the leaver and the newcomer, nobody else', () {
    final versions = [
      version(1, const [
        Duty(staffId: 's1', examId: 'a'),
        Duty(staffId: 's2', examId: 'a'),
      ], exams),
      version(2, const [
        Duty(staffId: 's1', examId: 'a'),
        Duty(staffId: 's3', examId: 'a'),
      ], exams),
    ];

    final leaver = notificationsFor(versions, 's2');
    expect(leaver.map((n) => n.versionNumber), [2, 1]); // newest first
    expect(leaver.first.changes.single.kind, ChangeKind.removed);

    final newcomer = notificationsFor(versions, 's3');
    expect(newcomer.length, 1);
    expect(newcomer.first.versionNumber, 2);
    expect(newcomer.first.changes.single.kind, ChangeKind.added);

    final unaffected = notificationsFor(versions, 's1');
    expect(unaffected.length, 1);
    expect(unaffected.first.versionNumber, 1);
  });

  test('a version that changes nothing for the person gives no notification',
      () {
    final same = const [Duty(staffId: 's1', examId: 'a')];
    final list = notificationsFor([
      version(1, same, exams),
      version(2, same, exams),
    ], 's1');

    expect(list.length, 1);
    expect(list.first.versionNumber, 1);
  });

  test('a removed exam that was deleted later is still described', () {
    final list = notificationsFor([
      version(1, const [Duty(staffId: 's1', examId: 'a')], exams),
      version(2, const [], [exam('b', 11, 13)]), // exam a no longer exists
    ], 's1');

    expect(list.first.versionNumber, 2);
    expect(list.first.changes.single.kind, ChangeKind.removed);
    expect(list.first.changes.single.exam.id, 'a');
  });

  test('changes are sorted by exam start time', () {
    final list = notificationsFor([
      version(1, const [
        Duty(staffId: 's1', examId: 'c'),
        Duty(staffId: 's1', examId: 'a'),
      ], exams),
    ], 's1');

    expect(ids(list.first), ['a', 'c']);
  });

  test('moving to another exam is one removed and one added', () {
    final list = notificationsFor([
      version(1, const [Duty(staffId: 's1', examId: 'a')], exams),
      version(2, const [Duty(staffId: 's1', examId: 'b')], exams),
    ], 's1');

    final second = list.first;
    expect(second.versionNumber, 2);
    expect(ids(second), ['a', 'b']);
    expect(second.changes.map((c) => c.kind),
        [ChangeKind.removed, ChangeKind.added]);
  });
}