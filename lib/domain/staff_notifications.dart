import '../models/exam_session.dart';
import '../models/roster_version.dart';
import 'my_duties.dart';

enum ChangeKind { added, removed }

/// One change in one staff member's duties.
class DutyChange {
  final ChangeKind kind;
  final ExamSession exam;

  const DutyChange(this.kind, this.exam);
}

/// What changed for one staff member in one published version.
class DutyNotification {
  final int versionNumber;
  final DateTime publishedAt; // UTC. Show it with toKarachi().
  final List<DutyChange> changes;

  const DutyNotification({
    required this.versionNumber,
    required this.publishedAt,
    required this.changes,
  });
}

Map<String, ExamSession> _examsById(RosterVersion version, String staffId) {
  return {for (final e in examsForStaff(version, staffId)) e.id: e};
}

/// The notifications of one staff member, newest first (FR-12).
///
/// Every version is compared with the version before it, from this person's
/// point of view only. A version in which nothing changed for this person
/// gives no notification. Version 1 lists all their duties as "added".
List<DutyNotification> notificationsFor(
  List<RosterVersion> versions,
  String staffId,
) {
  final result = <DutyNotification>[];

  for (var i = 0; i < versions.length; i++) {
    final current = versions[i];
    final nowExams = _examsById(current, staffId);
    final beforeExams =
        i == 0 ? <String, ExamSession>{} : _examsById(versions[i - 1], staffId);

    final changes = <DutyChange>[
      for (final e in nowExams.values)
        if (!beforeExams.containsKey(e.id)) DutyChange(ChangeKind.added, e),
      for (final e in beforeExams.values)
        if (!nowExams.containsKey(e.id)) DutyChange(ChangeKind.removed, e),
    ];
    if (changes.isEmpty) continue;

    // Same order every time: by exam start, then added/removed, then id.
    changes.sort((a, b) {
      final byStart = a.exam.start.compareTo(b.exam.start);
      if (byStart != 0) return byStart;
      final byKind = a.kind.index.compareTo(b.kind.index);
      if (byKind != 0) return byKind;
      return a.exam.id.compareTo(b.exam.id);
    });

    result.add(DutyNotification(
      versionNumber: current.number,
      publishedAt: current.publishedAt,
      changes: changes,
    ));
  }

  return result.reversed.toList();
}