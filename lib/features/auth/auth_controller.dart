import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/app_user.dart';
import '../../models/user_role.dart';

/// Fake users for now. To be replaced by Firebase later.
const _fakeUsers = {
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

const _fakePassword = '123456';

class AuthController extends Notifier<AppUser?> {
  @override
  AppUser? build() => null; // nobody is logged in at the start

  /// Returns true for a valid email and password, otherwise false.
  bool login(String email, String password) {
    final user = _fakeUsers[email.trim().toLowerCase()];
    if (user != null && password == _fakePassword) {
      state = user;
      return true;
    }
    return false;
  }

  void logout() => state = null;
}

final authProvider =
    NotifierProvider<AuthController, AppUser?>(AuthController.new);