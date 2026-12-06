import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:exam_duties_allocation/features/auth/auth_controller.dart';
import 'package:exam_duties_allocation/features/auth/login_screen.dart';
import 'package:exam_duties_allocation/models/user_role.dart';

void main() {
  Future<ProviderContainer> show(WidgetTester tester) async {
    final c = ProviderContainer();
    addTearDown(c.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const MaterialApp(home: LoginScreen()),
    ));
    await tester.pumpAndSettle();
    return c;
  }

  Future<void> login(WidgetTester tester, String email, String password) async {
    await tester.enterText(find.byType(TextField).at(0), email);
    await tester.enterText(find.byType(TextField).at(1), password);
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();
  }

  testWidgets('empty fields show a message', (tester) async {
    final c = await show(tester);

    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(find.text('Enter your email and password'), findsOneWidget);
    expect(c.read(authProvider), isNull);
  });

  testWidgets('a wrong password shows an error', (tester) async {
    final c = await show(tester);

    await login(tester, 'staff@bahria.edu.pk', 'wrong');

    expect(find.text('Invalid email or password'), findsOneWidget);
    expect(c.read(authProvider), isNull);
  });

  testWidgets('a correct login signs the coordinator in', (tester) async {
    final c = await show(tester);

    await login(tester, 'coordinator@bahria.edu.pk', '123456');

    expect(c.read(authProvider)!.role, UserRole.coordinator);
  });
}