import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/staff.dart';

/// Where staff records are stored.
abstract class StaffRepository {
  /// All staff, updated live whenever the database changes.
  Stream<List<Staff>> watchAll();

  Future<void> save(Staff staff);

  Future<void> delete(String id);
}

/// Null means "memory only" (used by the tests). main.dart replaces it
/// with the Firestore version.
final staffRepositoryProvider = Provider<StaffRepository?>((ref) => null);

/// The last problem while loading from or saving to the database.
/// main.dart shows it to the user and then clears it.
class SyncErrorController extends Notifier<String?> {
  @override
  String? build() => null;

  void report(String message) => state = message;

  void clear() => state = null;
}

final syncErrorProvider =
    NotifierProvider<SyncErrorController, String?>(SyncErrorController.new);