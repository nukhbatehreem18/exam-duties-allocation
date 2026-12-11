import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Creates and removes the login accounts of staff members.
abstract class StaffLoginRepository {
  /// Creates the login account of a staff member (or links an existing one
  /// when the password matches). Returns an error message, or null on success.
  Future<String?> createLogin({
    required String email,
    required String password,
    required String name,
    required String staffId,
  });

  /// Removes the login profile of a staff member, so they cannot sign in
  /// any more. Throws when it fails.
  Future<void> removeLogin(String staffId);
}

/// Null means "memory only" (used by the tests): no login accounts are
/// created. main.dart replaces it with the Firebase version.
final staffLoginRepositoryProvider =
    Provider<StaffLoginRepository?>((ref) => null);