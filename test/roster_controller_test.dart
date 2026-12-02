import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/features/allocation/allocation_controller.dart';
import 'package:exam_duties_allocation/features/auth/auth_controller.dart';
import 'package:exam_duties_allocation/features/roster/roster_controller.dart';
import 'package:exam_duties_allocation/features/staff/staff_controller.dart';
import 'package:exam_duties_allocation/models/availability_slot.dart';
import 'package:exam_duties_allocation/models/staff.dart';

void main() {
  AvailabilitySlot wholeDay() => AvailabilitySlot(
        start: DateTime(2026, 12, 14, 8, 0),
        end: DateTime(2026, 12, 14, 14, 0),
      );

  /// Coordinator logged in. Staff s1, s2 and s3 (Hina) are available.
  /// If [allocate] is true, the allocation has already been run.
  ProviderContainer prepared({bool allocate = true}) {
    final c = ProviderContainer();
    addTearDown(c.dispose);

    c.read(authProvider.notifier).login('coordinator@bahria.edu.pk', '123456');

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

    if (allocate) c.read(allocationProvider.notifier).run();
    return c;
  }

  final time1 = DateTime.utc(2026, 12, 2, 10, 0);

  test('the first publication creates version 1 with user and time', () {
    final c = prepared();

    final error = c.read(rosterProvider.notifier).publish(now: time1);

    expect(error, isNull);
    final versions = c.read(rosterProvider);
    expect(versions.length, 1);
    expect(versions.first.number, 1);
    expect(versions.first.publishedBy, 'Coordinator');
    expect(versions.first.publishedAt, time1);
    expect(versions.first.changes.first, startsWith('Initial publication'));
  });

  test('a staff user cannot publish', () {
    final c = prepared();
    final auth = c.read(authProvider.notifier);
    auth.logout();
    auth.login('staff@bahria.edu.pk', '123456');

    final error = c.read(rosterProvider.notifier).publish();

    expect(error, 'Only the coordinator can publish a roster');
    expect(c.read(rosterProvider), isEmpty);
  });

  test('nobody logged in cannot publish', () {
    final c = prepared();
    c.read(authProvider.notifier).logout();

    final error = c.read(rosterProvider.notifier).publish();

    expect(error, 'Only the coordinator can publish a roster');
  });

  test('publishing before any allocation is refused', () {
    final c = prepared(allocate: false);

    final error = c.read(rosterProvider.notifier).publish();

    expect(error, 'Run the allocation first');
  });

  test('publishing is refused when data changed after the allocation', () {
    final c = prepared();
    c.read(staffProvider.notifier).add(const Staff(
          id: 'late',
          name: 'Late',
          email: 'late@bahria.edu.pk',
          maxDuties: 2,
          maxMinutes: 240,
        ));

    final error = c.read(rosterProvider.notifier).publish();

    expect(error, 'Staff or exam data changed. Run the allocation again.');
    expect(c.read(rosterProvider), isEmpty);
  });

  test('an empty roster cannot be published', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(authProvider.notifier).login('coordinator@bahria.edu.pk', '123456');
    c.read(allocationProvider.notifier).run(); // nobody has availability

    final error = c.read(rosterProvider.notifier).publish();

    expect(error, 'Nothing to publish: the roster has no duties');
    expect(c.read(rosterProvider), isEmpty);
  });

  test('publishing again without changes does not create a version', () {
    final c = prepared();
    final roster = c.read(rosterProvider.notifier);
    roster.publish(now: time1);

    final error = roster.publish();

    expect(error, 'No changes since version 1');
    expect(c.read(rosterProvider).length, 1);
  });

  test('a replacement creates version 2 with a change log', () {
    final c = prepared();
    final roster = c.read(rosterProvider.notifier);
    roster.publish(now: time1);

    final replaceError = c
        .read(allocationProvider.notifier)
        .replace(examId: 'e1', oldStaffId: 's2', newStaffId: 's3');
    expect(replaceError, isNull);

    final time2 = DateTime.utc(2026, 12, 2, 11, 30);
    final error = roster.publish(now: time2);

    expect(error, isNull);
    final versions = c.read(rosterProvider);
    expect(versions.length, 2);
    expect(versions.last.number, 2);
    expect(versions.last.publishedAt, time2);
    expect(versions.last.changes,
        ['SEN-311 Software Construction: Sara Ahmed replaced by Hina']);
  });

  test('an old version is never changed by later work', () {
    final c = prepared();
    final roster = c.read(rosterProvider.notifier);
    roster.publish(now: time1);
    final v1 = c.read(rosterProvider).first;
    final v1Pairs = v1.duties.map((d) => '${d.staffId}:${d.examId}').toList();

    c.read(allocationProvider.notifier)
        .replace(examId: 'e1', oldStaffId: 's2', newStaffId: 's3');
    roster.publish(now: time1.add(const Duration(hours: 1)));

    final v1After = c.read(rosterProvider).first;
    expect(v1After.duties.map((d) => '${d.staffId}:${d.examId}').toList(),
        v1Pairs);
    expect(v1After.duties.any((d) => d.staffId == 's2' && d.examId == 'e1'),
        true);
    expect(() => v1After.duties.add(v1After.duties.first),
        throwsUnsupportedError);
  });

  test('running the allocation again keeps the published versions', () {
    final c = prepared();
    c.read(rosterProvider.notifier).publish(now: time1);

    c.read(allocationProvider.notifier).run();

    expect(c.read(rosterProvider).length, 1);
  });
}