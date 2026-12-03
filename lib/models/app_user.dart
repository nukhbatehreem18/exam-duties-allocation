import 'user_role.dart';

/// The person who is logged in.
class AppUser {
  final String id;
  final String name;
  final UserRole role;

  /// For staff users: the id of their Staff record. Null for the coordinator.
  final String? staffId;

  const AppUser({
    required this.id,
    required this.name,
    required this.role,
    this.staffId,
  });
}