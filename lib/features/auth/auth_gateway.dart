import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/app_user.dart';
import '../../models/user_role.dart';

/// Signs people in and out. The app only talks to this interface, so the
/// fake login (used by the tests) and the real Firebase login can be swapped.
abstract class AuthGateway {
  /// Returns the user, or null when the email or password is wrong.
  /// Throws when the sign-in could not be tried (for example no internet).
  Future<AppUser?> signIn(String email, String password);

  Future<void> signOut();
}

/// Fake users. Used by the tests and as the default.
class FakeAuthGateway implements AuthGateway {
  const FakeAuthGateway();

  static const _password = '123456';

  static const _users = {
    'coordinator@bahria.edu.pk': AppUser(
      id: 'u1',
      name: 'Coordinator',
      role: UserRole.coordinator,
    ),
    'staff@bahria.edu.pk': AppUser(
      id: 'u2',
      name: 'Ali (Staff)',
      role: UserRole.staff,
      staffId: 's1', // Ali Khan
    ),
    'sara@bahria.edu.pk': AppUser(
      id: 'u3',
      name: 'Sara (Staff)',
      role: UserRole.staff,
      staffId: 's2', // Sara Ahmed
    ),
  };

  /// The matching fake user, or null when email or password is wrong.
  static AppUser? find(String email, String password) {
    final user = _users[email.trim().toLowerCase()];
    return (user != null && password == _password) ? user : null;
  }

  @override
  Future<AppUser?> signIn(String email, String password) async =>
      find(email, password);

  @override
  Future<void> signOut() async {}
}

/// Builds the app user from the profile document in Firestore
/// (users/{uid}). Returns null when the account has no profile.
/// An unknown or missing role falls back to the safest one: staff.
AppUser? userFromProfile({
  required String uid,
  required String email,
  required Map<String, dynamic>? data,
}) {
  if (data == null) return null;

  final role = roleFromString('${data['role'] ?? ''}');
  final name = data['name'];
  final staffId = data['staffId'];

  return AppUser(
    id: uid,
    name: (name is String && name.trim().isNotEmpty) ? name.trim() : email,
    role: role,
    staffId: (role == UserRole.staff &&
            staffId is String &&
            staffId.trim().isNotEmpty)
        ? staffId.trim()
        : null,
  );
}

/// The app uses the fake gateway unless main.dart replaces it.
final authGatewayProvider =
    Provider<AuthGateway>((ref) => const FakeAuthGateway());