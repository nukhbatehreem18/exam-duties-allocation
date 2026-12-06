import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/data/exam_serialization.dart';
import 'package:exam_duties_allocation/models/exam_session.dart';

void main() {
  ExamSession exam(String id, String room, int day, int sh, int eh,
          {int required = 2}) =>
      ExamSession(
        id: id,
        course: 'Course $id',
        room: room,
        start: DateTime(2026, 12, day, sh, 0),
        end: DateTime(2026, 12, day, eh, 0),
        requiredInvigilators: required,
      );

  test('an exam survives the round trip to the database shape', () {
    final original = exam('a', 'Room 1', 14, 9, 11, required: 3);

    final back = examFromMap('a', examToMap(original))!;

    expect(back.id, 'a');
    expect(back.course, 'Course a');
    expect(back.room, 'Room 1');
    expect(back.start.isAtSameMomentAs(original.start), true);
    expect(back.end.isAtSameMomentAs(original.end), true);
    expect(back.requiredInvigilators, 3);
    expect(back.durationMinutes, 120);
  });

  test('times and counts are saved as whole numbers, duration is not saved',
      () {
    final map = examToMap(exam('a', 'Room 1', 14, 9, 11));

    expect(map['start'], isA<int>());
    expect(map['end'], isA<int>());
    expect(map['requiredInvigilators'], isA<int>());
    expect(map.containsKey('durationMinutes'), false);
  });

  test('numbers typed as 2.0 in the console are accepted', () {
    final start = DateTime(2026, 12, 14, 9).millisecondsSinceEpoch;
    final end = DateTime(2026, 12, 14, 11).millisecondsSinceEpoch;

    final e = examFromMap('a', {
      'course': 'A',
      'room': 'R',
      'start': start.toDouble(),
      'end': end.toDouble(),
      'requiredInvigilators': 2.0,
    })!;

    expect(e.requiredInvigilators, 2);
    expect(e.durationMinutes, 120);
  });

  test('a broken document gives null instead of breaking the list', () {
    final start = DateTime(2026, 12, 14, 9).millisecondsSinceEpoch;
    final end = DateTime(2026, 12, 14, 11).millisecondsSinceEpoch;
    final good = {
      'course': 'A',
      'room': 'R',
      'start': start,
      'end': end,
      'requiredInvigilators': 2,
    };

    expect(examFromMap('x', good), isNotNull);
    expect(examFromMap('x', {...good, 'course': ''}), isNull);
    expect(examFromMap('x', {...good, 'course': 7}), isNull);
    expect(examFromMap('x', {...good, 'room': '  '}), isNull);
    expect(examFromMap('x', {...good, 'room': null}), isNull);
    expect(examFromMap('x', {...good, 'start': 'soon'}), isNull);
    expect(examFromMap('x', {...good, 'end': null}), isNull);
    expect(examFromMap('x', {...good, 'requiredInvigilators': 0}), isNull);
    expect(examFromMap('x', {...good, 'requiredInvigilators': '2'}), isNull);
    expect(examFromMap('x', {...good, 'requiredInvigilators': 1.5}), isNull);
  });

  test('an exam that ends before or when it starts is skipped', () {
    final t = DateTime(2026, 12, 14, 9).millisecondsSinceEpoch;
    final earlier = DateTime(2026, 12, 14, 8).millisecondsSinceEpoch;

    Map<String, dynamic> doc(int s, int e) => {
          'course': 'A',
          'room': 'R',
          'start': s,
          'end': e,
          'requiredInvigilators': 1,
        };

    expect(examFromMap('x', doc(t, earlier)), isNull);
    expect(examFromMap('x', doc(t, t)), isNull);
  });

  test('sorting is by start time, then room, then id', () {
    final sorted = sortedExams([
      exam('c', 'Room 2', 14, 11, 13),
      exam('b', 'room 1', 14, 9, 11),
      exam('a', 'Room 1', 14, 9, 11),
      exam('d', 'Room 1', 13, 15, 16),
    ]);

    expect(sorted.map((e) => e.id), ['d', 'a', 'b', 'c']);
  });

  test('the same exams in another order count as the same list', () {
    final a = [exam('a', 'R1', 14, 9, 11), exam('b', 'R2', 14, 11, 13)];
    final b = [exam('b', 'R2', 14, 11, 13), exam('a', 'R1', 14, 9, 11)];

    expect(sameExamLists(a, b), true);
  });

  test('a change in course, room, time or count is noticed', () {
    final base = [exam('a', 'R1', 14, 9, 11)];

    expect(sameExamLists(base, [exam('a', 'R2', 14, 9, 11)]), false);
    expect(sameExamLists(base, [exam('a', 'R1', 14, 9, 12)]), false);
    expect(sameExamLists(base, [exam('a', 'R1', 15, 9, 11)]), false);
    expect(sameExamLists(base, [exam('a', 'R1', 14, 9, 11, required: 5)]),
        false);
    expect(sameExamLists(base, [exam('z', 'R1', 14, 9, 11)]), false);
    expect(sameExamLists(base, const []), false);
  });

  test('the same moment in UTC and local time is the same exam', () {
    final local = exam('a', 'R1', 14, 9, 11);
    final utc = ExamSession(
      id: 'a',
      course: local.course,
      room: local.room,
      start: local.start.toUtc(),
      end: local.end.toUtc(),
      requiredInvigilators: local.requiredInvigilators,
    );

    expect(sameExamLists([local], [utc]), true);
  });
}