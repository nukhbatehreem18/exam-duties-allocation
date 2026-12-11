import 'package:exam_duties_allocation/data/staff_login_repository.dart';

/// A fake that remembers which logins the app asked for.
class FakeLoginRepository implements StaffLoginRepository {
  final created = <Map<String, String>>[];
  final removed = <String>[];
  String? errorToReturn;
  bool failRemove = false;

  @override
  Future<String?> createLogin({
    required String email,
    required String password,
    required String name,
    required String staffId,
  }) async {
    created.add({
      'email': email,
      'password': password,
      'name': name,
      'staffId': staffId,
    });
    return errorToReturn;
  }

  @override
  Future<void> removeLogin(String staffId) async {
    if (failRemove) throw Exception('permission denied');
    removed.add(staffId);
  }
}