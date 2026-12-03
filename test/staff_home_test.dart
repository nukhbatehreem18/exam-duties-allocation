import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:exam_duties_allocation/features/allocation/allocation_controller.dart';
import 'package:exam_duties_allocation/features/auth/auth_controller.dart';
import 'package:exam_duties_allocation/features/auth/staff_home.dart';
import 'package:exam_duties_allocation/features/roster/roster_controller.dart';
import 'package:exam_duties_allocation/features/staff/staff_controller.dart';
import 'package:exam_duties_allocation/models/availability_slot.dart';
import 'package:exam_duties_allocation/models/staff.dart';

void main() {
  AvailabilitySlot wholeDay() => AvailabilitySlot(
        start: DateTime(2026, 12, 14, 8, 0),
        end: DateTime(2026, 12, 14, 14, 0),
      );

  const sen = 'SEN-311 Software Construction'; // exam e1, needs 2 people
  const csc = 'CSC-210 Data Structures'; // exam e2, needs 1 person

  /// Staff s1 and s2 (and Hina if [withHina]) are available. The coordinator
  /// runs the allocation and publishes version 1. Then nobody is logged in.
  ProviderContainer published({bool withHina = false}) {
    final c = ProviderContainer();
    addTearDown(c.dispose);

    final staff = c.read(staffProvider.notifier);
    staff.addSlot('s1', wholeDay());
    staff.addSlot('s2', wholeDay());
    if (withHina) {
      staff.add(const Staff(
        id: 's3',
        name: 'Hina',
        email: 'hina@bahria.edu.pk',
        maxDuties: 2,
        maxMinutes: 240,
      ));
      staff.addSlot('s3', wholeDay());
    }

    final auth = c.read(authProvider.notifier);
    auth.login('coordinator@bahria.edu.pk', '123456');
    c.read(allocationProvider.notifier).run();
    expect(c.read(rosterProvider.notifier).publish(), isNull);
    auth.logout();
    return c;
  }

  Future<void> show(WidgetTester tester, ProviderContainer c) async {
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const MaterialApp(home: StaffHome()),
    ));
    await tester.pumpAndSettle();
  }

  test('staff logins are linked to their staff records', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final auth = c.read(authProvider.notifier);

    auth.login('staff@bahria.edu.pk', '123456');
    expect(c.read(authProvider)!.staffId, 's1');

    auth.login('sara@bahria.edu.pk', '123456');
    expect(c.read(authProvider)!.staffId, 's2');

    auth.login('coordinator@bahria.edu.pk', '123456');
    expect(c.read(authProvider)!.staffId, isNull);
  });

  testWidgets('before any publication staff see a clear message',
      (tester) async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(authProvider.notifier).login('staff@bahria.edu.pk', '123456');

    await show(tester, c);

    expect(find.textContaining('No roster has been published yet'),
        findsOneWidget);
  });

  testWidgets('Sara sees only her own duty', (tester) async {
    final c = published();
    c.read(authProvider.notifier).login('sara@bahria.edu.pk', '123456');

    await show(tester, c);

    expect(find.text(sen), findsOneWidget);
    expect(find.text(csc), findsNothing);
  });

  testWidgets('Ali sees both of his duties', (tester) async {
    final c = published();
    c.read(authProvider.notifier).login('staff@bahria.edu.pk', '123456');

    await show(tester, c);

    expect(find.text(sen), findsOneWidget);
    expect(find.text(csc), findsOneWidget);
  });

  testWidgets('a draft change is invisible to staff until it is published',
      (tester) async {
    final c = published(withHina: true);

    // Draft only: the coordinator replaces Sara with Hina but does not publish.
    c.read(authProvider.notifier).login('coordinator@bahria.edu.pk', '123456');
    final error = c
        .read(allocationProvider.notifier)
        .replace(examId: 'e1', oldStaffId: 's2', newStaffId: 's3');
    expect(error, isNull);
    c.read(authProvider.notifier).login('sara@bahria.edu.pk', '123456');

    await show(tester, c);

    // Version 1 is still the latest published roster, and Sara is on it.
    expect(find.text(sen), findsOneWidget);
  });
}