import '../models/duty.dart';
import '../models/exam_session.dart';
import '../models/staff.dart';
import 'rule_validator.dart';

/// One possible replacement, with the validator's verdict (FR-09).
class ReplacementCandidate {
  final Staff staff;
  final AssignmentCheck check;

  const ReplacementCandidate({required this.staff, required this.check});
}

/// Result of a replacement. On success [duties] holds the new duty list.
class ReplacementResult {
  final List<Duty>? duties;
  final String? error;

  const ReplacementResult.success(List<Duty> this.duties) : error = null;
  const ReplacementResult.failure(String this.error) : duties = null;

  bool get ok => duties != null;
}

/// The duty list without one staff member's duty on one exam.
List<Duty> _without(List<Duty> duties, String examId, String staffId) {
  return duties
      .where((d) => !(d.examId == examId && d.staffId == staffId))
      .toList();
}

/// Checks every other staff member as a replacement for [oldStaffId].
/// The same [RuleValidator] as the allocation engine is used, so both
/// paths follow identical rules.
List<ReplacementCandidate> replacementCandidates({
  required List<Duty> duties,
  required String examId,
  required String oldStaffId,
  required List<Staff> staff,
  required List<ExamSession> sessions,
}) {
  final matches = sessions.where((s) => s.id == examId).toList();
  if (matches.isEmpty) return <ReplacementCandidate>[];

  final exam = matches.first;
  final remaining = _without(duties, examId, oldStaffId);
  final validator = RuleValidator(sessions);

  return [
    for (final s in staff)
      if (s.id != oldStaffId)
        ReplacementCandidate(
          staff: s,
          check: validator.canAssign(
            staff: s,
            session: exam,
            duties: remaining,
          ),
        ),
  ];
}

/// Replaces [oldStaffId] with [newStaffId] on one exam, only if all rules pass.
ReplacementResult replaceDuty({
  required List<Duty> duties,
  required String examId,
  required String oldStaffId,
  required String newStaffId,
  required List<Staff> staff,
  required List<ExamSession> sessions,
}) {
  final hasOld =
      duties.any((d) => d.examId == examId && d.staffId == oldStaffId);
  if (!hasOld) {
    return const ReplacementResult.failure('The selected duty does not exist');
  }
  if (newStaffId == oldStaffId) {
    return const ReplacementResult.failure('Choose a different staff member');
  }

  final exams = sessions.where((s) => s.id == examId).toList();
  if (exams.isEmpty) return const ReplacementResult.failure('Exam not found');

  final people = staff.where((s) => s.id == newStaffId).toList();
  if (people.isEmpty) {
    return const ReplacementResult.failure('Staff member not found');
  }

  // Remove the old duty first, then ask the validator about the new person.
  final remaining = _without(duties, examId, oldStaffId);
  final check = RuleValidator(sessions).canAssign(
    staff: people.first,
    session: exams.first,
    duties: remaining,
  );
  if (!check.allowed) return ReplacementResult.failure(check.message!);

  // Keep the position of the duty in the list.
  return ReplacementResult.success([
    for (final d in duties)
      if (d.examId == examId && d.staffId == oldStaffId)
        Duty(staffId: newStaffId, examId: examId)
      else
        d,
  ]);
}