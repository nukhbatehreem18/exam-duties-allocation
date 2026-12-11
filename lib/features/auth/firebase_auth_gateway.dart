import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../models/app_user.dart';
import 'auth_gateway.dart';

/// Real login with Firebase Authentication. The role and the staff link
/// come from the profile document users/{uid}.
class FirebaseAuthGateway implements AuthGateway {
  FirebaseAuthGateway({FirebaseAuth? auth, FirebaseFirestore? firestore})
      : _auth = auth ?? FirebaseAuth.instance,
        _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  static const _wrongCredentialCodes = {
    'invalid-credential',
    'user-not-found',
    'wrong-password',
    'invalid-email',
  };

  @override
  Future<AppUser?> signIn(String email, String password) async {
    final UserCredential credential;
    try {
      credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      if (_wrongCredentialCodes.contains(e.code)) return null;
      rethrow;
    }

    final user = credential.user;
    if (user == null) return null;

    try {
      final profile = await _db.collection('users').doc(user.uid).get();
      final appUser = userFromProfile(
        uid: user.uid,
        email: email.trim(),
        data: profile.data(),
      );
      // Signed in, but the account has no profile: refuse it.
      if (appUser == null) await _auth.signOut();
      return appUser;
    } catch (_) {
      await _auth.signOut();
      rethrow;
    }
  }

  /// The user who was already signed in when the app started, or null.
  /// Firebase remembers the sign-in on the device, so the password is not
  /// asked again after the app was closed. Never throws.
  Future<AppUser?> restoreSession() async {
    User? user;
    try {
      user = await _auth
          .authStateChanges()
          .first
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      return null;
    }
    if (user == null) return null;

    try {
      final profile = await _db
          .collection('users')
          .doc(user.uid)
          .get()
          .timeout(const Duration(seconds: 8));
      final appUser = userFromProfile(
        uid: user.uid,
        email: user.email ?? '',
        data: profile.data(),
      );
      // A signed-in account without a profile must not be used.
      if (appUser == null) await _auth.signOut();
      return appUser;
    } catch (_) {
      // No connection or no permission: the user signs in again.
      return null;
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();
}