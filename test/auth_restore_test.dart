import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:exam_duties_allocation/core/app_router.dart';
import 'package:exam_duties_allocation/features/auth/auth_controller.dart';
import 'package:exam_duties_allocation/models/app_user.dart';
import 'package:exam_duties_allocation/models/user_role.dart';

void main() {
  const coordinator = AppUser(
    id: 'u1',
    name: 'Coordinator',
    role: UserRole.coordinator,
  );
  const sara = AppUser(
    id: 'u3',
    name: 'Sara (Staff)',
    role: UserRole.staff,
    staffId: 's2',
  );

  ProviderContainer make(AppUser? restored) {
    final c = ProviderContainer(
      overrides: [initialUserProvider.overrideWithValue(restored)],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<void> open(WidgetTester tester, ProviderContainer c) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp.router(routerConfig: c.read(routerProvider)),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('nobody is signed in when no session was restored', () {
    expect(make(null).read(authProvider), isNull);
  });

  test('a restored user is signed in from the start', () {
    final c = make(sara);

    expect(c.read(authProvider), sara);
    expect(c.read(authProvider)!.staffId, 's2');
  });

  test('logout clears a restored user', () async {
    final c = make(coordinator);

    await c.read(authProvider.notifier).logout();

    expect(c.read(authProvider), isNull);
  });

  testWidgets('a restored coordinator goes straight to the dashboard',
      (tester) async {
    await open(tester, make(coordinator));

    expect(find.text('Coordinator Dashboard'), findsOneWidget);
    expect(find.text('Login'), findsNothing);
  });

  testWidgets('a restored staff member goes straight to My Duties',
      (tester) async {
    await open(tester, make(sara));

    expect(find.text('My Duties'), findsOneWidget);
    expect(find.text('Login'), findsNothing);
  });
}