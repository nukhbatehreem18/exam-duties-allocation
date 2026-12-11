import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'staff_login_repository.dart';

/// Creates the login accounts with Firebase Authentication and writes the
/// profile document users/{uid} (role "staff", and the link to the staff
/// record). The rules of Firestore only let the coordinator write it.
class FirebaseStaffLoginRepository implements StaffLoginRepository {
  FirebaseStaffLoginRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const _helperAppName = 'login-creator';
  static const _connectionMessage =
      'Could not create the login account. Check your internet connection '
      'and try again.';

  /// A second Firebase app that is used only to create accounts. Creating an
  /// account signs the new person in on THAT app, so the coordinator stays
  /// signed in on the main app.
  Future<FirebaseAuth> _helperAuth() async {
    FirebaseApp app;
    try {
      app = Firebase.app(_helperAppName);
    } catch (_) {
      app = await Firebase.initializeApp(
        name: _helperAppName,
        options: Firebase.app().options,
      );
    }
    return FirebaseAuth.instanceFor(app: app);
  }

  static String _messageFor(String code) {
    switch (code) {
      case 'invalid-email':
        return 'The email address is not valid.';
      case 'weak-password':
        return 'The password is too weak. Use at least 6 characters.';
      case 'network-request-failed':
        return _connectionMessage;
      case 'operation-not-allowed':
        return 'Email and password sign-in is not enabled in Firebase.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      default:
        return 'Could not create the login account ($code).';
    }
  }

  @override
  Future<String?> createLogin({
    required String email,
    required String password,
    required String name,
    required String staffId,
  }) async {
    FirebaseAuth auth;
    try {
      auth = await _helperAuth();
    } catch (_) {
      return _connectionMessage;
    }

    try {
      String? uid;
      var createdNow = false;

      try {
        final credential = await auth.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        uid = credential.user?.uid;
        createdNow = true;
      } on FirebaseAuthException catch (e) {
        if (e.code != 'email-already-in-use') return _messageFor(e.code);

        // The account exists, maybe from a staff member who was removed
        // earlier. It is linked again only when the password matches.
        try {
          final credential = await auth.signInWithEmailAndPassword(
            email: email.trim(),
            password: password,
          );
          uid = credential.user?.uid;
        } on FirebaseAuthException {
          return 'A login account with this email already exists, with a '
              'different password. Use that password, or switch off '
              '"Create a login account".';
        }
      }

      if (uid == null) return 'The login account could not be created.';

      try {
        await _db.collection('users').doc(uid).set(<String, dynamic>{
          'name': name.trim(),
          'role': 'staff',
          'staffId': staffId,
        });
      } catch (_) {
        // Do not leave an account without a profile behind.
        if (createdNow) {
          try {
            await auth.currentUser?.delete();
          } catch (_) {
            // It stays unused: an account without a profile cannot sign in.
          }
        }
        return 'The login profile could not be saved. If this email already '
            'has a login, remove that staff member first.';
      }
      return null;
    } catch (_) {
      return _connectionMessage;
    } finally {
      try {
        await auth.signOut();
      } catch (_) {
        // Nothing to do, this app is only used here.
      }
    }
  }

  @override
  Future<void> removeLogin(String staffId) async {
    final snapshot = await _db
        .collection('users')
        .where('staffId', isEqualTo: staffId)
        .get();
    for (final doc in snapshot.docs) {
      if (doc.data()['role'] == 'staff') await doc.reference.delete();
    }
  }
}