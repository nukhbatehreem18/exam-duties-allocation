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

  VoidCallback? pressed(WidgetTester tester, IconData icon) => tester
      .widget<IconButton>(find.widgetWithIcon(IconButton, icon))
      .onPressed;

  testWidgets('the PDF buttons are disabled before any publication',
      (tester) async {
    final c = ProviderContainer();
    addTearDown(c.dispose);

    await show(tester, c);

    expect(pressed(tester, Icons.picture_as_pdf), isNull);
    expect(pressed(tester, Icons.print), isNull);
  });

  testWidgets('the PDF buttons work once a roster is published',
      (tester) async {
    final c = ProviderContainer();
    addTearDown(c.dispose);

    final staff = c.read(staffProvider.notifier);
    staff.addSlot('s1', wholeDay());
    staff.addSlot('s2', wholeDay());
    c.read(authProvider.notifier).login('coordinator@bahria.edu.pk', '123456');
    c.read(allocationProvider.notifier).run();
    expect(c.read(rosterProvider.notifier).publish(), isNull);

    await show(tester, c);

    expect(pressed(tester, Icons.picture_as_pdf), isNotNull);
    expect(pressed(tester, Icons.print), isNotNull);
  });
}