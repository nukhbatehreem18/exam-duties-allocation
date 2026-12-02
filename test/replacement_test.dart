import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/domain/replacement.dart';
import 'package:exam_duties_allocation/domain/rule_validator.dart';
import 'package:exam_duties_allocation/models/availability_slot.dart';
import 'package:exam_duties_allocation/models/duty.dart';
import 'package:exam_duties_allocation/models/exam_session.dart';
import 'package:exam_duties_allocation/models/staff.dart';

void main() {
  ExamSession exam(String id, int sh, int eh) => ExamSession(
        id: id,
        course: 'Course $id',
        room: 'R-$id',
        start: DateTime(2026, 12, 1, sh, 0),
        end: DateTime(2026, 12, 1, eh, 0),
        requiredInvigilators: 2,
      );

  Staff person(
    String id, {
    int availFrom = 8,
    int availTo = 16,
    int maxDuties = 5,
    int maxMinutes = 600,
  }) =>
      Staff(
        id: id,
        name: 'Staff $id',
        email: '$id@bahria.edu.pk',
        maxDuties: maxDuties,
        maxMinutes: maxMinutes,
        availability: [
          AvailabilitySlot(
            start: DateTime(2026, 12, 1, availFrom, 0),
            end: DateTime(2026, 12, 1, availTo, 0),
          ),
        ],
      );

  final sessions = [exam('a', 9, 11), exam('b', 11, 13), exam('c', 10, 12)];
  final staff = [
    person('s1'),
    person('s2'), // has a duty on c, which overlaps a
    person('s3', availFrom: 12), // not available at 09:00
    person('s4'), // free
    person('s5', maxDuties: 1), // already has one duty (b)
  ];

  List<Duty> roster() => [
        const Duty(staffId: 's1', examId: 'a'),
        const Duty(staffId: 's2', examId: 'c'),
        const Duty(staffId: 's5', examId: 'b'),
      ];

  ReplacementResult replaceOnA(String newId, [List<Duty>? duties]) =>
      replaceDuty(
        duties: duties ?? roster(),
        examId: 'a',
        oldStaffId: 's1',
        newStaffId: newId,
        staff: staff,
        sessions: sessions,
      );

  test('a valid replacement succeeds and keeps the list order', () {
    final r = replaceOnA('s4');
    expect(r.ok, true);
    expect(r.duties!.length, 3);
    expect(r.duties!.first.staffId, 's4');
    expect(r.duties!.first.examId, 'a');
    expect(r.duties!.any((d) => d.staffId == 's1' && d.examId == 'a'), false);
  });

  test('other duties are left untouched', () {
    final r = replaceOnA('s4');
    expect(r.duties!.any((d) => d.staffId == 's2' && d.examId == 'c'), true);
    expect(r.duties!.any((d) => d.staffId == 's5' && d.examId == 'b'), true);
  });

  test('refused when the new person is not available', () {
    final r = replaceOnA('s3');
    expect(r.ok, false);
    expect(r.error, 'Not available during this exam');
  });

  test('refused when the new person has an overlapping duty', () {
    final r = replaceOnA('s2');
    expect(r.ok, false);
    expect(r.error, contains('Time clash'));
  });

  test('refused when the new person reached the max duties', () {
    final r = replaceOnA('s5');
    expect(r.ok, false);
    expect(r.error, 'Maximum number of duties reached');
  });

  test('refused when replacing a person with themselves', () {
    final r = replaceOnA('s1');
    expect(r.ok, false);
    expect(r.error, 'Choose a different staff member');
  });

  test('refused when the duty does not exist', () {
    final r = replaceDuty(
      duties: roster(),
      examId: 'a',
      oldStaffId: 's9',
      newStaffId: 's4',
      staff: staff,
      sessions: sessions,
    );
    expect(r.ok, false);
    expect(r.error, 'The selected duty does not exist');
  });

  test('refused when the new staff member does not exist', () {
    final r = replaceOnA('zz');
    expect(r.ok, false);
    expect(r.error, 'Staff member not found');
  });

  test('refused when the new person is already on the same exam', () {
    final duties = [
      const Duty(staffId: 's1', examId: 'a'),
      const Duty(staffId: 's4', examId: 'a'),
    ];
    final r = replaceOnA('s4', duties);
    expect(r.ok, false);
    expect(r.error, 'Already assigned to this exam');
  });

  test('the original duty list is never changed', () {
    final duties = roster();
    replaceOnA('s4', duties);
    expect(duties.length, 3);
    expect(duties.first.staffId, 's1');
  });

  test('candidates list shows who is eligible and why others are blocked', () {
    final list = replacementCandidates(
      duties: roster(),
      examId: 'a',
      oldStaffId: 's1',
      staff: staff,
      sessions: sessions,
    );
    expect(list.length, 4); // everyone except s1

    final byId = {for (final c in list) c.staff.id: c.check};
    expect(byId['s4']!.allowed, true);
    expect(byId['s2']!.reason, BlockReason.timeClash);
    expect(byId['s3']!.reason, BlockReason.unavailable);
    expect(byId['s5']!.reason, BlockReason.maxDuties);
  });

  test('candidates and replaceDuty always agree (same rules)', () {
    final list = replacementCandidates(
      duties: roster(),
      examId: 'a',
      oldStaffId: 's1',
      staff: staff,
      sessions: sessions,
    );
    for (final c in list) {
      expect(replaceOnA(c.staff.id).ok, c.check.allowed);
    }
  });
}