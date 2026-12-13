import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/data/email_sender.dart';
import 'package:exam_duties_allocation/data/staff_repository.dart';
import 'package:exam_duties_allocation/domain/duty_emails.dart';
import 'package:exam_duties_allocation/features/allocation/allocation_controller.dart';
import 'package:exam_duties_allocation/features/auth/auth_controller.dart';
import 'package:exam_duties_allocation/features/roster/roster_controller.dart';
import 'package:exam_duties_allocation/features/staff/staff_controller.dart';
import 'package:exam_duties_allocation/models/availability_slot.dart';
import 'package:exam_duties_allocation/models/staff.dart';

/// A fake sender that remembers the emails it was asked to send.
class FakeEmailSender implements EmailSender {
  final sent = <DutyEmail>[];
  final failFor = <String>{};
  bool explode = false;

  @override
  Duration get pause => Duration.zero;

  @override
  Future<String?> send(DutyEmail email) async {
    if (explode) throw Exception('boom');
    if (failFor.contains(email.toEmail)) {
      return 'could not reach the email service';
    }
    sent.add(email);
    return null;
  }
}

void main() {
  AvailabilitySlot wholeDay() => AvailabilitySlot(
        start: DateTime(2026, 12, 14, 8, 0),
        end: DateTime(2026, 12, 14, 14, 0),
      );

  /// Ali (s1), Sara (s2) and Hina (s3) are available, the coordinator is
  /// signed in and the allocation has been run. The result is:
  /// e1 -> s1 and s2, e2 -> s3.
  ProviderContainer prepared(FakeEmailSender? sender) {
    final c = ProviderContainer(
      overrides: [
        if (sender != null) emailSenderProvider.overrideWithValue(sender),
      ],
    );
    addTearDown(c.dispose);

    final staff = c.read(staffProvider.notifier);
    staff.addSlot('s1', wholeDay());
    staff.addSlot('s2', wholeDay());
    staff.add(const Staff(
      id: 's3',
      name: 'Hina',
      email: 'hina@bahria.edu.pk',
      maxDuties: 2,
      maxMinutes: 240,
    ));
    staff.addSlot('s3', wholeDay());

    c.read(authProvider.notifier).login('coordinator@bahria.edu.pk', '123456');
    c.read(allocationProvider.notifier).run();
    return c;
  }

  List<String> recipients(FakeEmailSender s) =>
      s.sent.map((e) => e.toEmail).toList();

  test('the first publication emails everybody who has a duty', () async {
    final sender = FakeEmailSender();
    final c = prepared(sender);

    expect(c.read(rosterProvider.notifier).publish(), isNull);
    await pumpEventQueue();

    expect(recipients(sender),
        ['ali@bahria.edu.pk', 'sara@bahria.edu.pk', 'hina@bahria.edu.pk']);
    expect(sender.sent.every(
            (e) => e.subject == 'Exam duty update: Roster version 1'),
        true);
    expect(c.read(syncErrorProvider), 'Duty emails: 3 sent.');
  });

  test('a replacement emails only the two people it concerns', () async {
    final sender = FakeEmailSender();
    final c = prepared(sender);
    c.read(rosterProvider.notifier).publish();
    await pumpEventQueue();

    final error = c
        .read(allocationProvider.notifier)
        .replace(examId: 'e1', oldStaffId: 's2', newStaffId: 's3');
    expect(error, isNull);
    expect(c.read(rosterProvider.notifier).publish(), isNull);
    await pumpEventQueue();

    expect(recipients(sender).skip(3),
        ['sara@bahria.edu.pk', 'hina@bahria.edu.pk']);
    expect(sender.sent.length, 5); // Ali got nothing the second time
  });

  test('publishing without any change sends nothing', () async {
    final sender = FakeEmailSender();
    final c = prepared(sender);
    c.read(rosterProvider.notifier).publish();
    await pumpEventQueue();

    final error = c.read(rosterProvider.notifier).publish();
    await pumpEventQueue();

    expect(error, 'No changes since version 1');
    expect(sender.sent.length, 3);
  });

  test('a failed email does not stop the publication and is reported',
      () async {
    final sender = FakeEmailSender()..failFor.add('sara@bahria.edu.pk');
    final c = prepared(sender);

    final error = c.read(rosterProvider.notifier).publish();
    await pumpEventQueue();

    expect(error, isNull);
    expect(c.read(rosterProvider).length, 1);
    expect(sender.sent.length, 2);
    expect(c.read(syncErrorProvider), contains('2 sent'));
    expect(c.read(syncErrorProvider), contains('1 failed'));
  });

  test('a sender that crashes does not break the publication', () async {
    final sender = FakeEmailSender()..explode = true;
    final c = prepared(sender);

    final error = c.read(rosterProvider.notifier).publish();
    await pumpEventQueue();

    expect(error, isNull);
    expect(c.read(rosterProvider).length, 1);
  });

  test('without an email sender publishing works and nothing is said',
      () async {
    final c = prepared(null);

    final error = c.read(rosterProvider.notifier).publish();
    await pumpEventQueue();

    expect(error, isNull);
    expect(c.read(rosterProvider).length, 1);
    expect(c.read(syncErrorProvider), isNull);
  });
}