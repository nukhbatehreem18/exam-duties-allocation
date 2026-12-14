import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:exam_duties_allocation/features/allocation/allocation_controller.dart';
import 'package:exam_duties_allocation/features/allocation/allocation_screen.dart';
import 'package:exam_duties_allocation/features/exams/exam_controller.dart';
import 'package:exam_duties_allocation/features/exams/exam_list_screen.dart';
import 'package:exam_duties_allocation/features/staff/staff_controller.dart';
import 'package:exam_duties_allocation/features/staff/staff_list_screen.dart';

void main() {
  /// Shows a screen with the sample data (2 staff: Ali and Sara, 2 exams).
  Future<ProviderContainer> show(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1000, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final c = ProviderContainer();
    addTearDown(c.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(home: screen),
    ));
    await tester.pumpAndSettle();
    return c;
  }

  testWidgets('deleting a staff member asks first, Cancel keeps them',
      (tester) async {
    final c = await show(tester, const StaffListScreen());

    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();

    expect(find.text('Delete Ali Khan?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(c.read(staffProvider).length, 2);
  });

  testWidgets('confirming removes the staff member', (tester) async {
    final c = await show(tester, const StaffListScreen());

    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(c.read(staffProvider).map((s) => s.id), ['s2']);
  });

  testWidgets('deleting an exam asks first and then removes it',
      (tester) async {
    final c = await show(tester, const ExamListScreen());

    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    expect(find.text('Delete SEN-311 Software Construction?'),
        findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(c.read(examProvider).length, 2);

    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(c.read(examProvider).map((e) => e.id), ['e2']);
  });

  testWidgets('running the allocation again asks first', (tester) async {
    final c = await show(tester, const AllocationScreen());

    // The first run has no draft to lose, so nothing is asked.
    await tester.tap(find.text('Run allocation'));
    await tester.pumpAndSettle();
    expect(find.text('Run the allocation again?'), findsNothing);
    final first = c.read(allocationProvider)!.createdAt;

    // Cancel keeps the draft.
    await tester.tap(find.text('Run allocation again'));
    await tester.pumpAndSettle();
    expect(find.text('Run the allocation again?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(c.read(allocationProvider)!.createdAt, first);

    // Confirming makes a new draft.
    await tester.tap(find.text('Run allocation again'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Run again'));
    await tester.pumpAndSettle();
    expect(c.read(allocationProvider)!.createdAt, isNot(first));
  });
}