import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:exam_duties_allocation/features/allocation/allocation_controller.dart';
import 'package:exam_duties_allocation/features/auth/auth_controller.dart';
import 'package:exam_duties_allocation/features/reports/reports_screen.dart';
import 'package:exam_duties_allocation/features/roster/roster_controller.dart';
import 'package:exam_duties_allocation/features/staff/staff_controller.dart';
import 'package:exam_duties_allocation/models/availability_slot.dart';

void main() {
  AvailabilitySlot wholeDay() => AvailabilitySlot(
        start: DateTime(2026, 12, 14, 8, 0),
        end: DateTime(2026, 12, 14, 14, 0),
      );

  Future<void> show(WidgetTester tester, ProviderContainer c) async {
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const MaterialApp(home: ReportsScreen()),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('before any publication a clear message is shown',
      (tester) async {
    final c = ProviderContainer();
    addTearDown(c.dispose);

    await show(tester, c);

    expect(find.textContaining('No roster has been published yet'),
        findsOneWidget);
  });

  testWidgets('the published roster can be read by staff, date and room',
      (tester) async {
    final c = ProviderContainer();
    addTearDown(c.dispose);

    // Ali (s1) and Sara (s2) are available. The sample exams are on 14 Dec:
    // e1 (Room 101, needs 2 people) and e2 (Room 102, needs 1 person).
    final staff = c.read(staffProvider.notifier);
    staff.addSlot('s1', wholeDay());
    staff.addSlot('s2', wholeDay());
    c.read(authProvider.notifier).login('coordinator@bahria.edu.pk', '123456');
    c.read(allocationProvider.notifier).run();
    expect(c.read(rosterProvider.notifier).publish(), isNull);

    await show(tester, c);

    // By staff is the first view.
    expect(find.text('Ali Khan'), findsOneWidget);
    expect(find.text('Sara Ahmed'), findsOneWidget);

    await tester.tap(find.text('By date'));
    await tester.pumpAndSettle();
    expect(find.text('Mon, 14 Dec 2026'), findsOneWidget);

    await tester.tap(find.text('By room'));
    await tester.pumpAndSettle();
    expect(find.text('Room 101'), findsOneWidget);
    expect(find.text('Room 102'), findsOneWidget);
  });
}