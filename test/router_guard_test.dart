import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:exam_duties_allocation/core/app_router.dart';
import 'package:exam_duties_allocation/features/auth/auth_controller.dart';

void main() {
  Future<void> open(WidgetTester tester, ProviderContainer container) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: container.read(routerProvider)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the coordinator cannot open the staff pages', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container
        .read(authProvider.notifier)
        .login('coordinator@bahria.edu.pk', '123456');
    await open(tester, container);
    final router = container.read(routerProvider);

    router.go('/staff');
    await tester.pumpAndSettle();
    expect(find.text('Coordinator Dashboard'), findsOneWidget);

    router.go('/staff/notifications');
    await tester.pumpAndSettle();
    expect(find.text('Coordinator Dashboard'), findsOneWidget);
    expect(find.text('Notifications'), findsNothing);
  });

  testWidgets('a staff member can open the notifications page',
      (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container
        .read(authProvider.notifier)
        .login('staff@bahria.edu.pk', '123456');
    await open(tester, container);

    container.read(routerProvider).go('/staff/notifications');
    await tester.pumpAndSettle();

    expect(find.text('Notifications'), findsOneWidget);
    expect(find.textContaining('No notifications yet'), findsOneWidget);
  });
}