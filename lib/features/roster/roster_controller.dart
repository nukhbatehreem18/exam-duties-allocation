import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/roster_diff.dart';
import '../../models/roster_version.dart';
import '../../models/user_role.dart';
import '../allocation/allocation_controller.dart';
import '../auth/auth_controller.dart';
import '../exams/exam_controller.dart';
import '../staff/staff_controller.dart';

class RosterController extends Notifier<List<RosterVersion>> {
  @override
  List<RosterVersion> build() => const []; // nothing published at the start

  /// Publishes the current draft roster as a new version (FR-12).
  /// Returns an error message, or null on success.
  /// [now] is only for tests. Normally the real time is used.
  String? publish({DateTime? now}) {
    // 1) Only the coordinator may publish.
    final user = ref.read(authProvider);
    if (user == null || user.role != UserRole.coordinator) {
      return 'Only the coordinator can publish a roster';
    }

    // 2) There must be a draft, and it must match the current data.
    final run = ref.read(allocationProvider);
    if (run == null) return 'Run the allocation first';
    if (run.isOutdatedFor(ref.read(staffProvider), ref.read(examProvider))) {
      return 'Staff or exam data changed. Run the allocation again.';
    }

    final previous = state.isEmpty ? null : state.last;
    final duties = run.result.duties;

    // 3) Work out the change log.
    final List<String> changes;
    if (previous == null) {
      if (duties.isEmpty) return 'Nothing to publish: the roster has no duties';
      changes = [
        'Initial publication: ${duties.length} duties, '
            '${run.result.vacancies.length} vacancies',
      ];
    } else {
      changes = describeChanges(
        before: previous.duties,
        after: duties,
        staffNames: {
          ...previous.staffNames,
          for (final s in run.staff) s.id: s.name,
        },
        examTitles: {
          ...previous.examTitles,
          for (final e in run.exams) e.id: e.course,
        },
      );
      // 4) Do not create a new version when nothing changed.
      if (changes.isEmpty) return 'No changes since version ${previous.number}';
    }

    state = [
      ...state,
      RosterVersion(
        number: state.length + 1,
        duties: List.unmodifiable(duties),
        staff: run.staff,
        exams: run.exams,
        vacancyCount: run.result.vacancies.length,
        publishedBy: user.name,
        publishedAt: (now ?? DateTime.now()).toUtc(),
        changes: List.unmodifiable(changes),
      ),
    ];
    return null;
  }
}

final rosterProvider =
    NotifierProvider<RosterController, List<RosterVersion>>(
        RosterController.new);