import 'package:flutter_test/flutter_test.dart';
import 'package:exam_duties_allocation/data/roster_serialization.dart';
import 'package:exam_duties_allocation/domain/my_duties.dart';
import 'package:exam_duties_allocation/domain/staff_notifications.dart';
import 'package:exam_duties_allocation/models/duty.dart';
import 'package:exam_duties_allocation/models/exam_session.dart';
import 'package:exam_duties_allocation/models/roster_version.dart';
import 'package:exam_duties_allocation/models/staff.dart';

void main() {
  Staff staff(String id, String name) => Staff(
        id: id,
        name: name,
        email: '$id@bahria.edu.pk',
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

  const duties = [
    Duty(staffId: 's1', examId: 'a'),
    Duty(staffId: 's2', examId: 'a'),
    Duty(staffId: 's2', examId: 'b'),
  ];

  RosterVersion version(int number, List<Duty> list) => RosterVersion(
        number: number,
        duties: list,
        staff: people,
        exams: exams,
        vacancyCount: 1,
        publishedBy: 'Coordinator',
        publishedAt: DateTime.utc(2026, 12, 2, 10).add(Duration(hours: number)),
        changes: const ['Initial publication: 3 duties, 1 vacancies'],
      );

  test('a version survives the round trip to the database shape', () {
    final original = version(3, duties);

    final back = versionFromMap(versionToMap(original))!;

    expect(back.number, 3);
    expect(back.publishedBy, 'Coordinator');
    expect(back.publishedAt, original.publishedAt);
    expect(back.vacancyCount, 1);
    expect(back.changes, original.changes);
    expect(back.duties.map((d) => '${d.staffId}:${d.examId}'),
        ['s1:a', 's2:a', 's2:b']);
    expect(back.staff.map((s) => s.name), ['Ali', 'Sara', 'Hina']);
    expect(back.exams.map((e) => e.id), ['a', 'b']);
    expect(back.exams.first.durationMinutes, 120);
  });

  test('numbers and times are saved as whole numbers', () {
    final map = versionToMap(version(1, duties));

    expect(map['number'], isA<int>());
    expect(map['publishedAt'], isA<int>());
    final firstExam = (map['exams'] as List).first as Map;
    expect(firstExam['start'], isA<int>());
    expect(firstExam['end'], isA<int>());
  });

  test('a broken version document gives null', () {
    final good = versionToMap(version(1, duties));

    expect(versionFromMap(good), isNotNull);
    expect(versionFromMap({...good, 'number': 0}), isNull);
    expect(versionFromMap({...good, 'number': 'one'}), isNull);
    expect(versionFromMap({...good, 'publishedBy': null}), isNull);
    expect(versionFromMap({...good, 'publishedAt': 'now'}), isNull);
    expect(versionFromMap({...good, 'duties': 'none'}), isNull);
    expect(versionFromMap({...good, 'staff': null}), isNull);
    expect(versionFromMap({...good, 'exams': 5}), isNull);
    expect(versionFromMap({...good, 'changes': 'text'}), isNull);
  });

  test('a broken entry inside a version is skipped, the rest is kept', () {
    final good = versionToMap(version(1, duties));
    final broken = {
      ...good,
      'duties': [
        ...(good['duties'] as List),
        {'staffId': 's1'},
        'junk',
      ],
      'staff': [
        ...(good['staff'] as List),
        {'id': 's9', 'name': ''},
      ],
      'exams': [
        ...(good['exams'] as List),
        {'id': 'z', 'course': ''},
      ],
    };

    final back = versionFromMap(broken)!;

    expect(back.duties.length, 3);
    expect(back.staff.length, 3);
    expect(back.exams.length, 2);
  });

  test('a missing vacancy count is treated as zero', () {
    final map = versionToMap(version(1, duties))..remove('vacancyCount');

    expect(versionFromMap(map)!.vacancyCount, 0);
  });

  test('every staff member gets a document with only their own duties', () {
    final docs = staffRosterDocs(version(1, duties));

    expect(docs.map((d) => d['staffId']), ['s1', 's2', 's3']);
    expect(docs.map((d) => (d['exams'] as List).length), [1, 2, 0]);
    for (final d in docs) {
      expect(d.keys.toSet(),
          {'staffId', 'version', 'publishedBy', 'publishedAt', 'exams'});
    }
  });

  test('a staff document becomes a version with only that person duties', () {
    final doc = staffRosterDocs(version(2, duties))
        .firstWhere((d) => d['staffId'] == 's2');

    final back = staffRosterFromMap(doc)!;

    expect(back.number, 2);
    expect(back.staff, isEmpty);
    expect(back.duties.every((d) => d.staffId == 's2'), true);
    expect(examsForStaff(back, 's2').map((e) => e.id), ['a', 'b']);
    expect(examsForStaff(back, 's1'), isEmpty);
  });

  test('a broken staff document gives null, a broken exam is skipped', () {
    final good = staffRosterDocs(version(1, duties)).first;

    expect(staffRosterFromMap(good), isNotNull);
    expect(staffRosterFromMap({...good, 'staffId': ''}), isNull);
    expect(staffRosterFromMap({...good, 'staffId': 5}), isNull);
    expect(staffRosterFromMap({...good, 'version': 0}), isNull);
    expect(staffRosterFromMap({...good, 'publishedAt': null}), isNull);
    expect(staffRosterFromMap({...good, 'publishedBy': 3}), isNull);
    expect(staffRosterFromMap({...good, 'exams': 'none'}), isNull);

    final withJunk = {
      ...good,
      'exams': [
        ...(good['exams'] as List),
        {'id': 'z', 'course': ''},
      ],
    };
    expect(staffRosterFromMap(withJunk)!.exams.length, 1);
  });

  test('sorting and comparing lists of versions', () {
    final v1 = version(1, duties);
    final v2 = version(2, duties);
    final v3 = version(3, duties);

    expect(sortedVersions([v3, v1, v2]).map((v) => v.number), [1, 2, 3]);
    expect(sameVersionLists([v1, v2], [v2, v1]), true);
    expect(sameVersionLists([v1], [v1, v2]), false);
    expect(sameVersionLists([v1, v2], [v1, v3]), false);
    expect(sameVersionLists(const [], const []), true);
  });

  test('notifications can be built from the per-person documents', () {
    final v1 = version(1, const [
      Duty(staffId: 's1', examId: 'a'),
      Duty(staffId: 's2', examId: 'a'),
    ]);
    // In version 2 Sara is replaced by Hina on exam a.
    final v2 = version(2, const [
      Duty(staffId: 's1', examId: 'a'),
      Duty(staffId: 's3', examId: 'a'),
    ]);

    RosterVersion forPerson(RosterVersion v, String id) => staffRosterFromMap(
        staffRosterDocs(v).firstWhere((d) => d['staffId'] == id))!;

    final sara =
        notificationsFor([forPerson(v1, 's2'), forPerson(v2, 's2')], 's2');
    expect(sara.map((n) => n.versionNumber), [2, 1]);
    expect(sara.first.changes.single.kind, ChangeKind.removed);

    final hina =
        notificationsFor([forPerson(v1, 's3'), forPerson(v2, 's3')], 's3');
    expect(hina.length, 1);
    expect(hina.first.versionNumber, 2);
    expect(hina.first.changes.single.kind, ChangeKind.added);

    // Ali's duty did not change, so version 2 means nothing to him.
    final ali =
        notificationsFor([forPerson(v1, 's1'), forPerson(v2, 's1')], 's1');
    expect(ali.length, 1);
    expect(ali.first.versionNumber, 1);
  });
}