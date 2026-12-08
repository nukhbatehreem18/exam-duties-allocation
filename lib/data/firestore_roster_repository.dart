import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/roster_version.dart';
import 'roster_repository.dart';
import 'roster_serialization.dart';

/// Stores the published rosters in Firestore:
///   roster_versions/{number}        the full version (coordinator only)
///   staff_rosters/{staffId}_{number} one person's duties in that version
class FirestoreRosterRepository implements RosterRepository {
  FirestoreRosterRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  @override
  Stream<List<RosterVersion>> watchVersions() {
    return _db.collection('roster_versions').snapshots().map((snapshot) {
      final list = <RosterVersion>[];
      for (final doc in snapshot.docs) {
        final version = versionFromMap(doc.data());
        if (version != null) list.add(version);
      }
      return sortedVersions(list);
    });
  }

  @override
  Stream<List<RosterVersion>> watchStaffRosters(String staffId) {
    return _db
        .collection('staff_rosters')
        .where('staffId', isEqualTo: staffId)
        .snapshots()
        .map((snapshot) {
      final list = <RosterVersion>[];
      for (final doc in snapshot.docs) {
        final version = staffRosterFromMap(doc.data());
        if (version != null) list.add(version);
      }
      return sortedVersions(list);
    });
  }

  /// One batch: either the full version and every person's document are
  /// saved, or nothing is.
  @override
  Future<void> publish(RosterVersion version) {
    final batch = _db.batch();
    batch.set(
      _db.collection('roster_versions').doc('${version.number}'),
      versionToMap(version),
    );
    for (final doc in staffRosterDocs(version)) {
      batch.set(
        _db
            .collection('staff_rosters')
            .doc('${doc['staffId']}_${version.number}'),
        doc,
      );
    }
    return batch.commit();
  }
}