import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:exam_duties_allocation/core/app_prefs.dart';
import 'package:exam_duties_allocation/core/session_guard.dart';
import 'package:exam_duties_allocation/core/session_timeout.dart';
import 'package:exam_duties_allocation/data/staff_repository.dart';
import 'package:exam_duties_allocation/features/auth/auth_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('isSessionExpired', () {
    final now = DateTime(2026, 12, 13, 12, 0);
    int ago(Duration d) => now.subtract(d).millisecondsSinceEpoch;

    test('no time of leaving means not expired', () {
      expect(isSessionExpired(leftAtMillis: null, now: now), false);
    });

    test('just under the limit is not expired', () {
      expect(
        isSessionExpired(
          leftAtMillis: ago(const Duration(minutes: 14, seconds: 59)),
          now: now,
        ),
        false,
      );
    });

    test('exactly the limit is expired', () {
      expect(
        isSessionExpired(
            leftAtMillis: ago(backgroundLogoutAfter), now: now),
        true,
      );
    });

    test('after the limit is expired', () {
      expect(
        isSessionExpired(
            leftAtMillis: ago(const Duration(hours: 2)), now: now),
        true,
      );
    });

    test('a clock that went backwards signs out to be safe', () {
      final future = now.add(const Duration(minutes: 5)).millisecondsSinceEpoch;
      expect(isSessionExpired(leftAtMillis: future, now: now), true);
    });

    test('a custom limit is respected', () {
      expect(
        isSessionExpired(
          leftAtMillis: ago(const Duration(minutes: 2)),
          now: now,
          limit: const Duration(minutes: 1),
        ),
        true,
      );
    });
  });

  group('prefs', () {
    test('MemoryPrefs reads, writes and removes', () async {
      final prefs = MemoryPrefs();
      expect(prefs.readInt('a'), isNull);

      await prefs.writeInt('a', 5);
      expect(prefs.readInt('a'), 5);

      await prefs.remove('a');
      expect(prefs.readInt('a'), isNull);
    });

    test('SharedAppPrefs keeps the values like MemoryPrefs', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = SharedAppPrefs(await SharedPreferences.getInstance());

      await prefs.writeInt('a', 7);
      expect(prefs.readInt('a'), 7);

      await prefs.remove('a');
      expect(prefs.readInt('a'), isNull);
    });
  });

  group('SessionGuard', () {
    late DateTime now;
    late MemoryPrefs prefs;
    late ProviderContainer container;

    setUp(() {
      now = DateTime(2026, 12, 13, 10, 0);
      prefs = MemoryPrefs();
      container = ProviderContainer(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          appPrefsProvider.overrideWithValue(prefs),
        ],
      );
      addTearDown(container.dispose);
      container
          .read(authProvider.notifier)
          .login('coordinator@bahria.edu.pk', '123456');
    });

    Future<void> show(WidgetTester tester, {bool enabled = true}) async {
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: SessionGuard(enabled: enabled, child: const Text('inside')),
        ),
      ));
      await tester.pump();
    }

    void go(WidgetTester tester, AppLifecycleState state) =>
        tester.binding.handleAppLifecycleStateChanged(state);

    testWidgets('signs out after too long in the background', (tester) async {
      await show(tester);

      go(tester, AppLifecycleState.paused);
      now = now.add(const Duration(minutes: 16));
      go(tester, AppLifecycleState.resumed);
      await tester.pump();

      expect(container.read(authProvider), isNull);
      expect(container.read(syncErrorProvider), contains('background'));
    });

    testWidgets('stays signed in after a short time away', (tester) async {
      await show(tester);

      go(tester, AppLifecycleState.paused);
      now = now.add(const Duration(minutes: 5));
      go(tester, AppLifecycleState.resumed);
      await tester.pump();

      expect(container.read(authProvider), isNotNull);
      expect(container.read(syncErrorProvider), isNull);
    });

    testWidgets('the time of leaving is saved, and cleared when back',
        (tester) async {
      await show(tester);

      go(tester, AppLifecycleState.paused);
      expect(prefs.readInt(leftAtKey), now.millisecondsSinceEpoch);

      go(tester, AppLifecycleState.resumed);
      await tester.pump();
      expect(prefs.readInt(leftAtKey), isNull);
    });

    testWidgets('an app that is only inactive is not signed out',
        (tester) async {
      await show(tester);

      go(tester, AppLifecycleState.inactive);
      now = now.add(const Duration(minutes: 20));
      go(tester, AppLifecycleState.resumed);
      await tester.pump();

      expect(container.read(authProvider), isNotNull);
    });

    testWidgets('nothing is saved when nobody is signed in', (tester) async {
      container.read(authProvider.notifier).state = null;
      await show(tester);

      go(tester, AppLifecycleState.paused);

      expect(prefs.readInt(leftAtKey), isNull);
    });

    testWidgets('a disabled guard never signs anybody out', (tester) async {
      await show(tester, enabled: false);

      go(tester, AppLifecycleState.paused);
      now = now.add(const Duration(hours: 3));
      go(tester, AppLifecycleState.resumed);
      await tester.pump();

      expect(container.read(authProvider), isNotNull);
      expect(prefs.readInt(leftAtKey), isNull);
    });
  });
}