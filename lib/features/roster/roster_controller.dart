import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/roster_repository.dart';
import '../../data/roster_serialization.dart';
import '../../data/staff_repository.dart';
import '../../domain/roster_diff.dart';
import '../../models/roster_version.dart';
import '../../models/user_role.dart';
import '../allocation/allocation_controller.dart';
import '../auth/auth_controller.dart';
import '../exams/exam_controller.dart';
import '../staff/staff_controller.dart';

class RosterController extends Notifier<List<RosterVersion>> {
  /// False until the database has answered for the first time.
  bool _loaded = true;

  @override
  List<RosterVersion> build() {
    final repo = ref.watch(rosterRepositoryProvider);

    // Memory only (the tests): nothing is read from a database.
    if (repo == null) {
      _loaded = true;
      return const [];
    }

    _loaded = false;
    final user = ref.watch(authProvider);

    // The coordinator reads every version. A staff member reads only the
    // versions that hold their own duties. Signing in or out starts this
    // again, so no old data is kept.
    final Stream<List<RosterVersion>> stream;
    if (user == null) {
      return const [];
    } else if (user.role == UserRole.coordinator) {
      stream = repo.watchVersions();
    } else if (user.staffId != null) {
      stream = repo.watchStaffRosters(user.staffId!);
    } else {
      return const [];
    }

    final reporter = ref.read(syncErrorProvider.notifier);
    final subscription = stream.listen(
      (incoming) {
        _loaded = true;
        // A database update that brings nothing new must not replace the list.
        if (!sameVersionLists(state, incoming)) state = incoming;
      },
      onError: (Object _) {
        reporter.report('Could not load the roster from the database.');
      },
    );
    ref.onDispose(subscription.cancel);

    return const []; // the first database update fills the list
  }

  /// Publishes the current draft roster as a new version (FR-12).
  /// Returns an error message, or null on success.
  /// [now] is only for tests. Normally the real time is used.
  String? publish({DateTime? now}) {
    // 1) Only the coordinator may publish.
    final user = ref.read(authProvider);
    if (user == null || user.role != UserRole.coordinator) {
      return 'Only the coordinator can publish a roster';
    }

    // 2) The earlier versions must be known, otherwise the new version
    //    would get a wrong number and a wrong change log.
    if (ref.read(rosterRepositoryProvider) != null && !_loaded) {
      return 'The roster is still loading. Please try again in a moment.';
    }

    // 3) There must be a draft, and it must match the current data.
    final run = ref.read(allocationProvider);
    if (run == null) return 'Run the allocation first';
    if (run.isOutdatedFor(ref.read(staffProvider), ref.read(examProvider))) {
      return 'Staff or exam data changed. Run the allocation again.';
    }

    final previous = state.isEmpty ? null : state.last;
    final duties = run.result.duties;

    // 4) Work out the change log.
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
      // 5) Do not create a new version when nothing changed.
      if (changes.isEmpty) return 'No changes since version ${previous.number}';
    }

    final version = RosterVersion(
      number: (previous?.number ?? 0) + 1,
      duties: List.unmodifiable(duties),
      staff: run.staff,
      exams: run.exams,
      vacancyCount: run.result.vacancies.length,
      publishedBy: user.name,
      publishedAt: (now ?? DateTime.now()).toUtc(),
      changes: List.unmodifiable(changes),
    );

    state = [...state, version];
    _persist(version);
    return null;
  }

  /// Saves to the database in the background. If it fails, the user is told.
  /// When the server does not answer in time (for example no internet), the
  /// save stays queued and the user is told to keep the app open.
  void _persist(RosterVersion version) {
    final repo = ref.read(rosterRepositoryProvider);
    if (repo == null) return; // memory only (the tests)

    final reporter = ref.read(syncErrorProvider.notifier);
    unawaited(
      repo
          .publish(version)
          .timeout(const Duration(seconds: 8))
          .catchError((Object error) {
        try {
          reporter.report(
            error is TimeoutException
                ? 'The roster is not confirmed by the server yet. It will be '
                    'saved when the connection returns. Keep the app open.'
                : 'Could not save the roster to the database. '
                    'Check your connection and your permissions.',
          );
        } catch (_) {
          // The app is already closed or signed out, nobody to tell.
        }
      }),
    );
  }
}

final rosterProvider =
    NotifierProvider<RosterController, List<RosterVersion>>(
        RosterController.new);