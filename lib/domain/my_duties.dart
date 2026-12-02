import '../models/exam_session.dart';
import '../models/roster_version.dart';

/// The exams that one staff member has in a published roster version,
/// sorted by start time. Only that person's duties are returned.
List<ExamSession> examsForStaff(RosterVersion version, String staffId) {
  final byId = {for (final e in version.exams) e.id: e};
  final result = <ExamSession>[];

  for (final duty in version.duties) {
    if (duty.staffId != staffId) continue;
    final exam = byId[duty.examId];
    if (exam != null) result.add(exam);
  }

  result.sort((a, b) => a.start.compareTo(b.start));
  return result;
}