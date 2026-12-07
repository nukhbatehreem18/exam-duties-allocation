import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/exam_repository.dart';
import '../../data/exam_serialization.dart';
import '../../data/staff_repository.dart';
import '../../models/exam_session.dart';
import '../../models/user_role.dart';
import '../auth/auth_controller.dart';

/// Sample exams for the memory-only mode (used by the tests).
List<ExamSession> _sampleExams() => [
      ExamSession(
        id: 'e1',
        course: 'SEN-311 Software Construction',
        room: 'Room 101',
        start: DateTime(2026, 12, 14, 9, 0),
        end: DateTime(2026, 12, 14, 11, 0),
        requiredInvigilators: 2,
      ),
      ExamSession(
        id: 'e2',
        course: 'CSC-210 Data Structures',
        room: 'Room 102',
        start: DateTime(2026, 12, 14, 11, 0),
        end: DateTime(2026, 12, 14, 13, 0),
        requiredInvigilators: 1,
      ),
    ];

class ExamController extends Notifier<List<ExamSession>> {
  @override
  List<ExamSession> build() {
    final repo = ref.watch(examRepositoryProvider);

    // Memory only (the tests): sample data and no database.
    if (repo == null) return _sampleExams();

    // Only the coordinator reads the exams from the database.
    // Signing in or out starts this again, so no old data is kept.
    final isCoordinator = ref.watch(
      authProvider.select((user) => user?.role == UserRole.coordinator),
    );
    if (!isCoordinator) return const [];

    final reporter = ref.read(syncErrorProvider.notifier);
    final subscription = repo.watchAll().listen(
      (incoming) {
        // A database update that changes nothing must not replace the list.
        if (!sameExamLists(state, incoming)) state = incoming;
      },
      onError: (Object _) {
        reporter.report('Could not load the exam sessions from the database.');
      },
    );
    ref.onDispose(subscription.cancel);

    return const []; // the first database update fills the list
  }

  /// Saves to the database in the background. If it fails, the user is told.
  void _persist(Future<void> Function(ExamRepository repo) write) {
    final repo = ref.read(examRepositoryProvider);
    if (repo == null) return; // memory only (the tests)

    final reporter = ref.read(syncErrorProvider.notifier);
    unawaited(write(repo).catchError((Object _) {
      try {
        reporter.report('Could not save the exam sessions to the database. '
            'Check your connection and your permissions.');
      } catch (_) {
        // The app is already closed or signed out, nobody to tell.
      }
    }));
  }

  void add(ExamSession exam) {
    state = [...state, exam];
    _persist((repo) => repo.save(exam));
  }

  void update(ExamSession exam) {
    state = [
      for (final e in state)
        if (e.id == exam.id) exam else e,
    ];
    _persist((repo) => repo.save(exam));
  }

  void remove(String id) {
    state = state.where((e) => e.id != id).toList();
    _persist((repo) => repo.delete(id));
  }
}

final examProvider =
    NotifierProvider<ExamController, List<ExamSession>>(ExamController.new);