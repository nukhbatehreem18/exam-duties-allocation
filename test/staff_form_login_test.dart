import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:exam_duties_allocation/data/staff_login_repository.dart';
import 'package:exam_duties_allocation/features/staff/staff_controller.dart';
import 'package:exam_duties_allocation/features/staff/staff_form_screen.dart';
import 'fake_login_repository.dart';

void main() {
  /// Opens the Add Staff form from a small start page, as the app does.
  Future<ProviderContainer> open(
    WidgetTester tester, {
    FakeLoginRepository? repo,
  }) async {
    tester.view.physicalSize = const Size(1000, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final c = ProviderContainer(
      overrides: [
        if (repo != null) staffLoginRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(c.dispose);

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => context.push('/form'),
                child: const Text('Open form'),
              ),
            ),
          ),
        ),
        GoRoute(path: '/form', builder: (_, _) => const StaffFormScreen()),
      ],
    );

    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open form'));
    await tester.pumpAndSettle();
    return c;
  }

  Future<void> fill(WidgetTester tester, {String? password}) async {
    Finder field(String label) => find.widgetWithText(TextFormField, label);

    await tester.enterText(field('Name'), 'Hina');
    await tester.enterText(field('Email'), 'hina@gmail.com');
    await tester.enterText(field('Max duties'), '2');
    await tester.enterText(field('Max duty hours'), '4');
    if (password != null) {
      await tester.enterText(field('Initial password'), password);
    }
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
  }

  testWidgets('without a login repository there are no login options',
      (tester) async {
    await open(tester);

    expect(find.text('Create a login account'), findsNothing);
    expect(find.widgetWithText(TextFormField, 'Initial password'),
        findsNothing);
  });

  testWidgets('with a login repository the options are shown', (tester) async {
    await open(tester, repo: FakeLoginRepository());

    expect(find.text('Create a login account'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Initial password'),
        findsOneWidget);
  });

  testWidgets('a short password stops the save', (tester) async {
    final repo = FakeLoginRepository();
    final c = await open(tester, repo: repo);

    await fill(tester, password: '12345');
    await save(tester);

    expect(find.text('The password needs at least 6 characters'),
        findsOneWidget);
    expect(repo.created, isEmpty);
    expect(c.read(staffProvider).length, 2); // only the sample staff
  });

  testWidgets('a valid save creates the login and adds the staff member',
      (tester) async {
    final repo = FakeLoginRepository();
    final c = await open(tester, repo: repo);

    await fill(tester, password: '123456');
    await save(tester);

    expect(repo.created.length, 1);
    expect(repo.created.single['email'], 'hina@gmail.com');
    expect(repo.created.single['password'], '123456');
    expect(repo.created.single['name'], 'Hina');

    final staff = c.read(staffProvider);
    expect(staff.length, 3);
    // The login is linked to the staff record that was just added.
    expect(repo.created.single['staffId'], staff.last.id);
    // The form is closed.
    expect(find.text('Open form'), findsOneWidget);
  });

  testWidgets('a login error keeps the form open and adds nobody',
      (tester) async {
    final repo = FakeLoginRepository()
      ..errorToReturn = 'A login account with this email already exists.';
    final c = await open(tester, repo: repo);

    await fill(tester, password: '123456');
    await save(tester);

    expect(find.text('A login account with this email already exists.'),
        findsOneWidget);
    expect(c.read(staffProvider).length, 2);
    expect(find.text('Open form'), findsNothing);
  });

  testWidgets('switching the login off adds the staff member without one',
      (tester) async {
    final repo = FakeLoginRepository();
    final c = await open(tester, repo: repo);

    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'Initial password'),
        findsNothing);

    await fill(tester);
    await save(tester);

    expect(repo.created, isEmpty);
    expect(c.read(staffProvider).length, 3);
  });
}