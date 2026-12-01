import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/features/allocation/allocation_controller.dart';
import 'package:exam_duties_allocation/features/exams/exam_controller.dart';
import 'package:exam_duties_allocation/features/staff/staff_controller.dart';
import 'package:exam_duties_allocation/models/availability_slot.dart';
import 'package:exam_duties_allocation/models/staff.dart';

void main() {
  // Sample data: staff s1, s2 and exams e1 (09-11, needs 2), e2 (11-13, needs 1).
  AvailabilitySlot wholeDay() => AvailabilitySlot(
        start: DateTime(2026, 12, 14, 8, 0),
        end: DateTime(2026, 12, 14, 14, 0),
      );

  List<String> pairs(ProviderContainer c) => c
      .read(allocationProvider)!
      .result
      .duties
      .map((d) => '${d.staffId}:${d.examId}')
      .toList();

  /// Staff s1, s2 and a third person s3, all available, then allocate.
  ProviderContainer prepared() {
    final c = ProviderContainer();
    addTearDown(c.dispose);

    final staff = c.read(staffProvider.notifier);
    staff.addSlot('s1', wholeDay());
    staff.addSlot('s2', wholeDay());
    staff.add(const Staff(
      id: 's3',
      name: 'Hina',
      email: 'hina@bahria.edu.pk',
      maxDuties: 2,
      maxMinutes: 240,
    ));
    staff.addSlot('s3', wholeDay());

    c.read(allocationProvider.notifier).run();
    return c;
  }

  test('a valid replacement changes the roster and keeps it up to date', () {
    final c = prepared();
    expect(pairs(c), contains('s2:e1'));

    final error = c
        .read(allocationProvider.notifier)
        .replace(examId: 'e1', oldStaffId: 's2', newStaffId: 's3');

    expect(error, isNull);
    expect(pairs(c), contains('s3:e1'));
    expect(pairs(c), isNot(contains('s2:e1')));
    expect(pairs(c).length, 3);

    final run = c.read(allocationProvider)!;
    expect(
      run.isOutdatedFor(c.read(staffProvider), c.read(examProvider)),
      false,
    );
  });

  test('an invalid replacement returns an error and changes nothing', () {
    final c = prepared();

    // s1 is already on exam e1.
    final error = c
        .read(allocationProvider.notifier)
        .replace(examId: 'e1', oldStaffId: 's2', newStaffId: 's1');

    expect(error, contains('Already assigned'));
    expect(pairs(c), contains('s2:e1'));
  });

  test('replacement is refused before any allocation', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);

    final error = c
        .read(allocationProvider.notifier)
        .replace(examId: 'e1', oldStaffId: 's1', newStaffId: 's2');

    expect(error, 'Run the allocation first');
  });

  test('replacement is refused when staff data changed after allocation', () {
    final c = prepared();

    c.read(staffProvider.notifier).add(const Staff(
          id: 'late',
          name: 'Late',
          email: 'late@bahria.edu.pk',
          maxDuties: 2,
          maxMinutes: 240,
        ));

    final error = c
        .read(allocationProvider.notifier)
        .replace(examId: 'e1', oldStaffId: 's2', newStaffId: 's3');

    expect(error, 'Staff or exam data changed. Run the allocation again.');
  });
}