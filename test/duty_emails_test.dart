import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/domain/duty_emails.dart';
import 'package:exam_duties_allocation/models/duty.dart';
import 'package:exam_duties_allocation/models/exam_session.dart';
import 'package:exam_duties_allocation/models/roster_version.dart';
import 'package:exam_duties_allocation/models/staff.dart';

void main() {
  Staff staff(String id, String name, {String? email}) => Staff(
        id: id,
        name: name,
        email: email ?? '$id@gmail.com',
        maxDuties: 3,
        maxMinutes: 360,
      );

  ExamSession exam(String id, int sh, int eh) => ExamSession(
        id: id,
        course: 'Course $id',
        room: 'R-$id',
        start: DateTime(2026, 12, 14, sh),
        end: DateTime(2026, 12, 14, eh),
        requiredInvigilators: 2,
      );

  final people = [staff('s1', 'Ali'), staff('s2', 'Sara'), staff('s3', 'Hina')];
  final exams = [exam('a', 9, 11), exam('b', 11, 13)];

  RosterVersion version(int number, List<Duty> duties,
          {List<Staff>? staffList}) =>
      RosterVersion(
        number: number,
        duties: duties,
        staff: staffList ?? people,
        exams: exams,
        vacancyCount: 0,
        publishedBy: 'Coordinator',
        publishedAt: DateTime.utc(2026, 12, 2, 10),
        changes: const [],
      );

  final v1 = version(1, const [
    Duty(staffId: 's1', examId: 'a'),
    Duty(staffId: 's2', examId: 'a'),
    Duty(staffId: 's2', examId: 'b'),
  ]);

  List<String> recipients(DutyEmailPlan plan) =>
      plan.emails.map((e) => e.toEmail).toList();

  test('the first publication emails everybody who has duties, nobody else',
      () {
    final plan = planDutyEmails(previous: null, current: v1);

    expect(recipients(plan), ['s1@gmail.com', 's2@gmail.com']);
    expect(plan.skipped, 0);
  });

  test('the email says what changed, in Karachi time, only for that person',
      () {
    final plan = planDutyEmails(previous: null, current: v1);
    final ali = plan.emails.first;

    expect(ali.subject, 'Exam duty update: Roster version 1');
    expect(ali.toName, 'Ali');
    expect(ali.message, contains('Hello Ali,'));
    expect(ali.message,
        contains('Roster version 1 was published on 2 Dec 2026, 3:00 PM.'));
    expect(
      ali.message,
      contains('- New duty: Course a, R-a, Mon, 14 Dec 2026, '
          '9:00 AM - 11:00 AM'),
    );
    // Sara's second duty (exam b) is not in Ali's email.
    expect(ali.message, isNot(contains('Course b')));
    expect(ali.message, isNot(contains('Sara')));
  });

  test('a replacement emails the person who left and the one who joined only',
      () {
    final v2 = version(2, const [
      Duty(staffId: 's1', examId: 'a'),
      Duty(staffId: 's3', examId: 'a'),
      Duty(staffId: 's2', examId: 'b'),
    ]);

    final plan = planDutyEmails(previous: v1, current: v2);

    expect(recipients(plan), ['s2@gmail.com', 's3@gmail.com']);
    expect(plan.emails[0].message, contains('- Duty removed: Course a'));
    expect(plan.emails[0].message, isNot(contains('New duty')));
    expect(plan.emails[1].message, contains('- New duty: Course a'));
  });

  test('a version in which nothing changed sends no email', () {
    final same = version(2, v1.duties);

    final plan = planDutyEmails(previous: v1, current: same);

    expect(plan.emails, isEmpty);
    expect(plan.skipped, 0);
  });

  test('a person without a valid email address is skipped and counted', () {
    final broken = [
      staff('s1', 'Ali'),
      staff('s2', 'Sara', email: 'not-an-email'),
      staff('s3', 'Hina'),
    ];

    final plan =
        planDutyEmails(previous: null, current: version(1, v1.duties, staffList: broken));

    expect(recipients(plan), ['s1@gmail.com']);
    expect(plan.skipped, 1);
  });

  test('a staff member who was removed is still told, from the old record',
      () {
    // Sara and her duties are gone from version 2.
    final v2 = version(
      2,
      const [Duty(staffId: 's1', examId: 'a')],
      staffList: [staff('s1', 'Ali'), staff('s3', 'Hina')],
    );

    final plan = planDutyEmails(previous: v1, current: v2);

    expect(recipients(plan), ['s2@gmail.com']);
    expect(plan.emails.single.message, contains('Duty removed: Course a'));
    expect(plan.emails.single.message, contains('Duty removed: Course b'));
  });

  test('the summary line for the coordinator', () {
    expect(emailSummary(sent: 2, failures: const [], skipped: 0),
        'Duty emails: 2 sent.');
    expect(
      emailSummary(
        sent: 1,
        failures: const ['could not reach the email service'],
        skipped: 1,
      ),
      'Duty emails: 1 sent, 1 failed (could not reach the email service), '
      '1 skipped (no valid email address).',
    );
  });
    test('the email also lists all the duties the person has now', () {
    final v2 = version(2, const [
      Duty(staffId: 's1', examId: 'a'),
      Duty(staffId: 's3', examId: 'a'),
      Duty(staffId: 's2', examId: 'b'),
    ]);

    final plan = planDutyEmails(previous: v1, current: v2);
    final sara = plan.emails.first; // s2 lost exam a, still has exam b

    expect(sara.message, contains('- Duty removed: Course a'));
    expect(sara.message, contains('Your duties now:'));
    expect(sara.message,
        contains('- Course b, R-b, Mon, 14 Dec 2026, 11:00 AM - 1:00 PM'));
  });

  test('a person who has no duty left is told so', () {
    final v2 = version(
      2,
      const [Duty(staffId: 's1', examId: 'a')],
      staffList: [staff('s1', 'Ali'), staff('s3', 'Hina')],
    );

    final plan = planDutyEmails(previous: v1, current: v2);

    expect(plan.emails.single.message,
        contains('You now have no duties in this roster.'));
    expect(plan.emails.single.message, isNot(contains('Your duties now:')));
  });
}