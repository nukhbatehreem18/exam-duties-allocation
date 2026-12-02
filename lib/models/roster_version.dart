import 'duty.dart';
import 'exam_session.dart';
import 'staff.dart';

/// One published roster. A version is never changed after it is created.
class RosterVersion {
  final int number; // 1, 2, 3 ...
  final List<Duty> duties;

  /// Copies of the staff and exams the roster was made from, so the
  /// version still reads correctly after staff or exams change later.
  final List<Staff> staff;
  final List<ExamSession> exams;

  final int vacancyCount;
  final String publishedBy;

  /// Stored in UTC. Show it with toKarachi() (UTC+05:00).
  final DateTime publishedAt;

  /// The change log of this version (what changed since the previous one).
  final List<String> changes;

  const RosterVersion({
    required this.number,
    required this.duties,
    required this.staff,
    required this.exams,
    required this.vacancyCount,
    required this.publishedBy,
    required this.publishedAt,
    required this.changes,
  });

  Map<String, String> get staffNames => {for (final s in staff) s.id: s.name};
  Map<String, String> get examTitles => {for (final e in exams) e.id: e.course};
}