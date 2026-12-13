import 'package:intl/intl.dart';
import '../core/time_utils.dart';
import '../models/duty.dart';
import '../models/roster_version.dart';
import '../models/staff.dart';
import 'input_rules.dart';
import 'staff_notifications.dart';
import '../models/exam_session.dart';
import 'my_duties.dart';
/// One email to one staff member.
class DutyEmail {
  final String toEmail;
  final String toName;
  final String subject;
  final String message;

  const DutyEmail({
    required this.toEmail,
    required this.toName,
    required this.subject,
    required this.message,
  });
}

/// The emails of one publication.
class DutyEmailPlan {
  final List<DutyEmail> emails;

  /// Staff members whose duties changed but who have no valid email address.
  final int skipped;

  const DutyEmailPlan({required this.emails, required this.skipped});
}

/// Who gets an email when [current] is published, and what it says.
///
/// It uses the same comparison as the notification badge, so the email and
/// the badge always tell the same story. A staff member whose duties did not
/// change gets nothing. Everybody gets only their own changes.
DutyEmailPlan planDutyEmails({
  required RosterVersion? previous,
  required RosterVersion current,
}) {
  // Every staff member by id. The newest data wins, but a person who was
  // removed since the last version is still found in the previous one.
  final people = <String, Staff>{
    for (final s in previous?.staff ?? <Staff>[]) s.id: s,
    for (final s in current.staff) s.id: s,
  };

  final ids = <String>{
    ...people.keys,
    for (final d in current.duties) d.staffId,
    for (final d in previous?.duties ?? <Duty>[]) d.staffId,
  }.toList()
    ..sort();

    final versions = [?previous, current];
  final emails = <DutyEmail>[];
  var skipped = 0;

  for (final id in ids) {
    final notes = notificationsFor(versions, id)
        .where((n) => n.versionNumber == current.number)
        .toList();
    if (notes.isEmpty) continue; // nothing changed for this person

    final staff = people[id];
    if (staff == null || validateEmailFormat(staff.email) != null) {
      skipped++;
      continue;
    }
    emails.add(_buildEmail(staff, current, notes.first));
  }

  return DutyEmailPlan(emails: emails, skipped: skipped);
}

DutyEmail _buildEmail(
  Staff staff,
  RosterVersion version,
  DutyNotification notification,
) {
  final published = DateFormat('d MMM yyyy, h:mm a')
      .format(toKarachi(version.publishedAt));
  final dateFmt = DateFormat('EEE, d MMM yyyy');
  final timeFmt = DateFormat('h:mm a');

  String place(ExamSession e) => '${e.course}, ${e.room}, '
      '${dateFmt.format(e.start)}, '
      '${timeFmt.format(e.start)} - ${timeFmt.format(e.end)}';

  String describe(DutyChange change) {
    final label = change.kind == ChangeKind.added ? 'New duty' : 'Duty removed';
    return '- $label: ${place(change.exam)}';
  }

  // All the duties this person has in the new version, not only the changes.
  final now = examsForStaff(version, staff.id);

  final lines = <String>[
    'Hello ${staff.name},',
    '',
    'Roster version ${version.number} was published on $published.',
    'Your duties changed:',
    '',
    for (final change in notification.changes) describe(change),
    '',
    if (now.isEmpty)
      'You now have no duties in this roster.'
    else ...[
      'Your duties now:',
      '',
      for (final e in now) '- ${place(e)}',
    ],
    '',
    'Please open the app to see your full list of duties.',
  ];

  return DutyEmail(
    toEmail: staff.email.trim(),
    toName: staff.name,
    subject: 'Exam duty update: Roster version ${version.number}',
    message: lines.join('\n'),
  );
}

/// One line for the coordinator after the emails were sent.
String emailSummary({
  required int sent,
  required List<String> failures,
  required int skipped,
}) {
  final parts = <String>[];
  if (sent > 0) parts.add('$sent sent');
  if (failures.isNotEmpty) {
    parts.add('${failures.length} failed (${failures.first})');
  }
  if (skipped > 0) parts.add('$skipped skipped (no valid email address)');
  return 'Duty emails: ${parts.join(', ')}.';
}