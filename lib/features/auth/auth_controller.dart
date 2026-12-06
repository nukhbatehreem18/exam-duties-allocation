import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/app_user.dart';
import 'auth_gateway.dart';

class AuthController extends Notifier<AppUser?> {
  @override
  AppUser? build() => null; // nobody is logged in at the start

  /// Quick fake login without waiting. Used by the tests only.
  bool login(String email, String password) {
    final user = FakeAuthGateway.find(email, password);
    if (user == null) return false;
    state = user;
    return true;
  }

  /// Real login through the gateway. Returns an error message, or null.
  Future<String?> signIn(String email, String password) async {
    try {
      final user = await ref.read(authGatewayProvider).signIn(email, password);
      if (user == null) return 'Invalid email or password';
      state = user;
      return null;
    } catch (_) {
      return 'Could not sign in. Check your internet connection and try again.';
    }
  }

  Future<void> logout() async {
    state = null;
    try {
      await ref.read(authGatewayProvider).signOut();
    } catch (_) {
      // Signing out of Firebase failed, but the app is already signed out.
    }
  }
}

final authProvider =
    NotifierProvider<AuthController, AppUser?>(AuthController.new);