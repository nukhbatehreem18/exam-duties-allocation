import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/exam_session.dart';
import 'exam_repository.dart';
import 'exam_serialization.dart';

/// Stores the exam sessions in the Firestore collection "exams".
class FirestoreExamRepository implements ExamRepository {
  FirestoreExamRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _db.collection('exams');

  @override
  Stream<List<ExamSession>> watchAll() {
    return _collection.snapshots().map((snapshot) {
      final list = <ExamSession>[];
      for (final doc in snapshot.docs) {
        final exam = examFromMap(doc.id, doc.data());
        if (exam != null) list.add(exam);
      }
      return sortedExams(list);
    });
  }

  @override
  Future<void> save(ExamSession exam) {
    return _collection.doc(exam.id).set(examToMap(exam));
  }

  @override
  Future<void> delete(String id) => _collection.doc(id).delete();
}