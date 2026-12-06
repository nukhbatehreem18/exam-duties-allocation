import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/staff.dart';
import 'staff_repository.dart';
import 'staff_serialization.dart';

/// Stores the staff in the Firestore collection "staff".
class FirestoreStaffRepository implements StaffRepository {
  FirestoreStaffRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _db.collection('staff');

  @override
  Stream<List<Staff>> watchAll() {
    return _collection.snapshots().map((snapshot) {
      final list = <Staff>[];
      for (final doc in snapshot.docs) {
        final staff = staffFromMap(doc.id, doc.data());
        if (staff != null) list.add(staff);
      }
      return sortedStaff(list);
    });
  }

  @override
  Future<void> save(Staff staff) {
    return _collection.doc(staff.id).set(staffToMap(staff));
  }

  @override
  Future<void> delete(String id) => _collection.doc(id).delete();
}