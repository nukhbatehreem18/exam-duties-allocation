import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/roster_version.dart';

/// Where published roster versions are stored.
abstract class RosterRepository {
  /// All published versions with full details. For the coordinator only.
  Stream<List<RosterVersion>> watchVersions();

  /// The versions as one staff member sees them: only their own duties.
  /// Updated live, so a new publication arrives without refreshing.
  Stream<List<RosterVersion>> watchStaffRosters(String staffId);

  /// Saves one new version. A version can never be changed afterwards.
  Future<void> publish(RosterVersion version);
}

/// Null means "memory only" (used by the tests). main.dart replaces it
/// with the Firestore version.
final rosterRepositoryProvider = Provider<RosterRepository?>((ref) => null);