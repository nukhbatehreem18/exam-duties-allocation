import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/data/staff_serialization.dart';
import 'package:exam_duties_allocation/models/availability_slot.dart';
import 'package:exam_duties_allocation/models/staff.dart';

void main() {
  Staff person(String id, String name,
          {int maxDuties = 3,
          int maxMinutes = 360,
          List<AvailabilitySlot> slots = const []}) =>
      Staff(
        id: id,
        name: name,
        email: '$id@bahria.edu.pk',
        maxDuties: maxDuties,
        maxMinutes: maxMinutes,
        availability: slots,
      );

  AvailabilitySlot slot(int sh, int eh) => AvailabilitySlot(
        start: DateTime(2026, 12, 14, sh, 0),
        end: DateTime(2026, 12, 14, eh, 0),
      );

  test('a staff member survives the round trip to the database shape', () {
    final original = person('s1', 'Ali Khan', slots: [slot(8, 12), slot(13, 15)]);

    final back = staffFromMap('s1', staffToMap(original))!;

    expect(back.id, 's1');
    expect(back.name, 'Ali Khan');
    expect(back.email, 's1@bahria.edu.pk');
    expect(back.maxDuties, 3);
    expect(back.maxMinutes, 360);
    expect(back.availability.length, 2);
    expect(back.availability[1].start.isAtSameMomentAs(slot(13, 15).start), true);
    expect(back.availability[1].end.isAtSameMomentAs(slot(13, 15).end), true);
  });

  test('minutes and times are saved as whole numbers', () {
    final map = staffToMap(person('s1', 'Ali', slots: [slot(8, 12)]));

    expect(map['maxDuties'], isA<int>());
    expect(map['maxMinutes'], isA<int>());
    final saved = (map['availability'] as List).single as Map;
    expect(saved['start'], isA<int>());
    expect(saved['end'], isA<int>());
  });

  test('a document without availability gives an empty list', () {
    final staff = staffFromMap('s1', {
      'name': 'Ali Khan',
      'email': 'ali@bahria.edu.pk',
      'maxDuties': 3,
      'maxMinutes': 360,
    })!;

    expect(staff.availability, isEmpty);
  });

  test('numbers typed as 3.0 in the console are accepted', () {
    final staff = staffFromMap('s1', {
      'name': 'Ali',
      'email': 'a@b.c',
      'maxDuties': 3.0,
      'maxMinutes': 360.0,
    })!;

    expect(staff.maxDuties, 3);
    expect(staff.maxMinutes, 360);
  });

  test('a broken document gives null instead of breaking the list', () {
    const good = {
      'name': 'Ali',
      'email': 'a@b.c',
      'maxDuties': 3,
      'maxMinutes': 360,
    };

    expect(staffFromMap('x', good), isNotNull);
    expect(staffFromMap('x', {...good, 'name': ''}), isNull);
    expect(staffFromMap('x', {...good, 'name': 5}), isNull);
    expect(staffFromMap('x', {...good, 'email': null}), isNull);
    expect(staffFromMap('x', {...good, 'maxDuties': 0}), isNull);
    expect(staffFromMap('x', {...good, 'maxDuties': '3'}), isNull);
    expect(staffFromMap('x', {...good, 'maxMinutes': -60}), isNull);
    expect(staffFromMap('x', {...good, 'maxMinutes': 90.5}), isNull);
    expect(staffFromMap('x', {...good, 'availability': 'none'}), isNull);
  });

  test('a broken slot is skipped and the good slot is kept', () {
    final goodStart = DateTime(2026, 12, 14, 8).millisecondsSinceEpoch;
    final goodEnd = DateTime(2026, 12, 14, 12).millisecondsSinceEpoch;

    final staff = staffFromMap('s1', {
      'name': 'Ali',
      'email': 'a@b.c',
      'maxDuties': 3,
      'maxMinutes': 360,
      'availability': [
        {'start': goodStart, 'end': goodEnd},
        {'start': goodEnd, 'end': goodStart}, // ends before it starts
        {'start': 'x', 'end': goodEnd}, // wrong type
        {'end': goodEnd}, // no start
        'not a slot',
      ],
    })!;

    expect(staff.availability.length, 1);
  });

  test('sorting is by name ignoring case, then by id', () {
    final sorted = sortedStaff([
      person('s3', 'sara'),
      person('s2', 'Ali'),
      person('s1', 'Sara'),
    ]);

    expect(sorted.map((s) => s.id), ['s2', 's1', 's3']);
  });

  test('the same staff in another order counts as the same list', () {
    final a = [person('s1', 'Ali'), person('s2', 'Sara', slots: [slot(8, 12)])];
    final b = [person('s2', 'Sara', slots: [slot(8, 12)]), person('s1', 'Ali')];

    expect(sameStaffLists(a, b), true);
  });

  test('a change in data, limits or slots is noticed', () {
    final base = [person('s1', 'Ali', slots: [slot(8, 12)])];

    expect(sameStaffLists(base, [person('s1', 'Ali', slots: [slot(8, 13)])]),
        false);
    expect(sameStaffLists(base, [person('s1', 'Ali', slots: [])]), false);
    expect(
        sameStaffLists(
            base, [person('s1', 'Ali', maxDuties: 4, slots: [slot(8, 12)])]),
        false);
    expect(sameStaffLists(base, [person('s1', 'Alina', slots: [slot(8, 12)])]),
        false);
    expect(sameStaffLists(base, const []), false);
  });

  test('the same moment in UTC and local time is the same slot', () {
    final local = AvailabilitySlot(
      start: DateTime(2026, 12, 14, 8),
      end: DateTime(2026, 12, 14, 12),
    );
    final utc = AvailabilitySlot(
      start: local.start.toUtc(),
      end: local.end.toUtc(),
    );

    expect(
      sameStaffLists([person('s1', 'Ali', slots: [local])],
          [person('s1', 'Ali', slots: [utc])]),
      true,
    );
  });
}