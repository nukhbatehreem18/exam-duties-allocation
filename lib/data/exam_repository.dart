import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/exam_session.dart';

/// Where exam sessions are stored.
abstract class ExamRepository {
  /// All exams, updated live whenever the database changes.
  Stream<List<ExamSession>> watchAll();

  Future<void> save(ExamSession exam);

  Future<void> delete(String id);
}

/// Null means "memory only" (used by the tests). main.dart replaces it
/// with the Firestore version.
final examRepositoryProvider = Provider<ExamRepository?>((ref) => null);