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

  @override
  Future<void> signOut() => _auth.signOut();
}