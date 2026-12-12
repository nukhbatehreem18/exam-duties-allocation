import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'core/app_router.dart';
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
import 'data/email_config.dart';
import 'data/email_sender.dart';
import 'data/emailjs_sender.dart';

final _messengerKey = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Who was signed in when the app was closed? That person goes straight
  // to their home screen, without typing the password again.
  final authGateway = FirebaseAuthGateway();
  final restoredUser = await authGateway.restoreSession();

  runApp(
    ProviderScope(
      // The app uses the real Firebase. The tests use the fake / memory ones.
      overrides: [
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

    return MaterialApp.router(
      title: 'Exam Duties Allocation',
      scaffoldMessengerKey: _messengerKey,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      routerConfig: router,
    );
  }
}