import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/app_prefs.dart';
import 'core/app_router.dart';
import 'core/session_guard.dart';
import 'core/session_timeout.dart';
import 'data/email_config.dart';
import 'data/email_sender.dart';
import 'data/emailjs_sender.dart';
import 'data/exam_repository.dart';
import 'data/firebase_staff_login_repository.dart';
import 'data/firestore_exam_repository.dart';
import 'data/firestore_roster_repository.dart';
import 'data/firestore_staff_repository.dart';
import 'data/roster_repository.dart';
import 'data/staff_login_repository.dart';
import 'data/staff_repository.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/auth_gateway.dart';
import 'features/auth/firebase_auth_gateway.dart';
import 'firebase_options.dart';
import 'models/app_user.dart';

final _messengerKey = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  final prefs = SharedAppPrefs(await SharedPreferences.getInstance());
  final authGateway = FirebaseAuthGateway();

  // On a phone, an app that stayed in the background for too long (also when
  // it was closed there) asks for the password again. Otherwise the person
  // who was signed in goes straight to their home screen.
  AppUser? restoredUser;
  final expired = sessionTimeoutApplies &&
      isSessionExpired(
        leftAtMillis: prefs.readInt(leftAtKey),
        now: DateTime.now(),
      );
  if (expired) {
    try {
      await authGateway.signOut();
    } catch (_) {
      // Not signed out of Firebase, but the app asks for the password anyway.
    }
  } else {
    restoredUser = await authGateway.restoreSession();
  }
  await prefs.remove(leftAtKey);

  runApp(
    ProviderScope(
      // The app uses the real Firebase. The tests use the fake / memory ones.
      overrides: [
        appPrefsProvider.overrideWithValue(prefs),
        authGatewayProvider.overrideWithValue(authGateway),
        initialUserProvider.overrideWithValue(restoredUser),
        staffRepositoryProvider.overrideWithValue(FirestoreStaffRepository()),
        staffLoginRepositoryProvider
            .overrideWithValue(FirebaseStaffLoginRepository()),
        examRepositoryProvider.overrideWithValue(FirestoreExamRepository()),
        rosterRepositoryProvider.overrideWithValue(FirestoreRosterRepository()),
        emailSenderProvider.overrideWithValue(
          EmailConfig.isConfigured ? EmailJsSender() : null,
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    // Shows database problems on any screen, then clears them.
    ref.listen<String?>(syncErrorProvider, (_, message) {
      if (message == null) return;
      _messengerKey.currentState
          ?.showSnackBar(SnackBar(content: Text(message)));
      ref.read(syncErrorProvider.notifier).clear();
    });

    return SessionGuard(
      enabled: sessionTimeoutApplies,
      child: MaterialApp.router(
        title: 'Exam Duties Allocation',
        scaffoldMessengerKey: _messengerKey,
        theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
        routerConfig: router,
      ),
    );
  }
}