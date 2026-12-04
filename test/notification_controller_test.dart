import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/domain/staff_notifications.dart';
import 'package:exam_duties_allocation/features/allocation/allocation_controller.dart';
import 'package:exam_duties_allocation/features/auth/auth_controller.dart';
import 'package:exam_duties_allocation/features/notifications/notification_controller.dart';
import 'package:exam_duties_allocation/features/roster/roster_controller.dart';
import 'package:exam_duties_allocation/features/staff/staff_controller.dart';
import 'package:exam_duties_allocation/models/availability_slot.dart';
import 'package:exam_duties_allocation/models/staff.dart';

void main() {
  AvailabilitySlot wholeDay() => AvailabilitySlot(
        start: DateTime(2026, 12, 14, 8, 0),
        end: DateTime(2026, 12, 14, 14, 0),
      );

  /// Staff s1 (Ali), s2 (Sara) and s3 (Hina) are available. The coordinator
  /// allocates and publishes version 1. Allocation result:
  /// e1 -> s1 and s2, e2 -> s3.
  ProviderContainer published() {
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

    c.read(authProvider.notifier).login('coordinator@bahria.edu.pk', '123456');
    c.read(allocationProvider.notifier).run();
    expect(c.read(rosterProvider.notifier).publish(), isNull);
    return c;
  }

  /// The coordinator replaces Sara with Hina on e1 and publishes version 2.
  void publishVersion2(ProviderContainer c) {
    c.read(authProvider.notifier).login('coordinator@bahria.edu.pk', '123456');
    final error = c
        .read(allocationProvider.notifier)
        .replace(examId: 'e1', oldStaffId: 's2', newStaffId: 's3');
    expect(error, isNull);
    expect(c.read(rosterProvider.notifier).publish(), isNull);
  }

  test('unread count follows publications and "mark as read"', () {
    final c = published();
    final auth = c.read(authProvider.notifier);

    auth.login('sara@bahria.edu.pk', '123456');
    expect(c.read(unreadCountProvider), 1);

    c.read(seenProvider.notifier).markSeen('s2', 1);
    expect(c.read(unreadCountProvider), 0);

    publishVersion2(c);
    auth.login('sara@bahria.edu.pk', '123456');
    expect(c.read(unreadCountProvider), 1);

    final latest = c.read(myNotificationsProvider).first;
    expect(latest.versionNumber, 2);
    expect(latest.changes.single.kind, ChangeKind.removed);
  });

  test('a change that does not concern a person gives them nothing new', () {
    final c = published();
    publishVersion2(c);

    // Ali is still only on exam e1, so version 2 means nothing to him.
    c.read(authProvider.notifier).login('staff@bahria.edu.pk', '123456');
    final ali = c.read(myNotificationsProvider);
    expect(ali.length, 1);
    expect(ali.first.versionNumber, 1);

    // Hina took Sara's place, so she is told about the new duty.
    final hina = notificationsFor(c.read(rosterProvider), 's3');
    expect(hina.length, 2);
    expect(hina.first.versionNumber, 2);
    expect(hina.first.changes.single.kind, ChangeKind.added);
    expect(hina.first.changes.single.exam.id, 'e1');
  });

  test('the coordinator and a logged-out user have no notifications', () {
    final c = published();

    expect(c.read(myNotificationsProvider), isEmpty);
    expect(c.read(unreadCountProvider), 0);

    c.read(authProvider.notifier).logout();
    expect(c.read(myNotificationsProvider), isEmpty);
    expect(c.read(unreadCountProvider), 0);
  });

  test('markSeen never goes backwards', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final seen = c.read(seenProvider.notifier);

    seen.markSeen('s1', 3);
    seen.markSeen('s1', 1);

    expect(c.read(seenProvider)['s1'], 3);
  });
}