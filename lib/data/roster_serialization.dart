import '../domain/my_duties.dart';
import '../models/duty.dart';
import '../models/exam_session.dart';
import '../models/roster_version.dart';
import 'exam_serialization.dart';
import 'staff_serialization.dart';

Map<String, dynamic> _examWithId(ExamSession exam) =>
    <String, dynamic>{'id': exam.id, ...examToMap(exam)};

/// The full version document (collection "roster_versions").
/// Times are milliseconds since 1970 UTC. The version keeps its own copy of
/// the staff and the exams, so it still reads correctly after they change.
Map<String, dynamic> versionToMap(RosterVersion version) {
  return <String, dynamic>{
    'number': version.number,
    'publishedBy': version.publishedBy,
    'publishedAt': version.publishedAt.millisecondsSinceEpoch,
    'vacancyCount': version.vacancyCount,
    'changes': version.changes,
    'duties': <Map<String, dynamic>>[
      for (final d in version.duties)
        <String, dynamic>{'staffId': d.staffId, 'examId': d.examId},
    ],
    'staff': <Map<String, dynamic>>[
      for (final s in version.staff)
        <String, dynamic>{'id': s.id, ...staffToMap(s)},
    ],
    'exams': <Map<String, dynamic>>[
      for (final e in version.exams) _examWithId(e),
    ],
  };
}

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is double && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  return null;
}

/// The entries of a list that are maps. Null when [value] is not a list.
List<Map<String, dynamic>>? _mapList(Object? value) {
  if (value is! List) return null;
  return [
    for (final item in value)
      if (item is Map) Map<String, dynamic>.from(item),
  ];
}

/// Builds a version from its document. Returns null when the document is
/// broken. A broken entry inside it (one duty, one staff, one exam) is
/// skipped, the rest is kept.
RosterVersion? versionFromMap(Map<String, dynamic> data) {
  final number = _asInt(data['number']);
  final publishedAt = _asInt(data['publishedAt']);
  final publishedBy = data['publishedBy'];
  final rawChanges = data['changes'];
  final rawDuties = _mapList(data['duties']);
  final rawStaff = _mapList(data['staff']);
  final rawExams = _mapList(data['exams']);

  if (number == null || number < 1) return null;
  if (publishedAt == null) return null;
  if (publishedBy is! String) return null;
  if (rawChanges is! List) return null;
  if (rawDuties == null || rawStaff == null || rawExams == null) return null;

  final duties = <Duty>[];
  for (final item in rawDuties) {
    final staffId = item['staffId'];
    final examId = item['examId'];
    if (staffId is String && staffId.isNotEmpty && examId is String) {
      duties.add(Duty(staffId: staffId, examId: examId));
    }
  }

  final people = [];
  for (final item in rawStaff) {
    final id = item['id'];
    if (id is! String) continue;
    final staff = staffFromMap(id, item);
    if (staff != null) people.add(staff);
  }

  final exams = <ExamSession>[];
  for (final item in rawExams) {
    final id = item['id'];
    if (id is! String) continue;
    final exam = examFromMap(id, item);
    if (exam != null) exams.add(exam);
  }

  final vacancies = _asInt(data['vacancyCount']) ?? 0;

  return RosterVersion(
    number: number,
    duties: duties,
    staff: [for (final s in people) s],
    exams: exams,
    vacancyCount: vacancies < 0 ? 0 : vacancies,
    publishedBy: publishedBy,
    publishedAt: DateTime.fromMillisecondsSinceEpoch(publishedAt, isUtc: true),
    changes: [
      for (final c in rawChanges)
        if (c is String) c,
    ],
  );
}

/// One document per staff member for a version (collection "staff_rosters").
/// It holds ONLY that person's duties, so a staff member can be allowed to
/// read it without seeing anybody else's data. A person without duties also
/// gets a document (an empty list), so a later change can be noticed.
List<Map<String, dynamic>> staffRosterDocs(RosterVersion version) {
  final ids = <String>{
    for (final s in version.staff) s.id,
    for (final d in version.duties) d.staffId,
  }.toList()
    ..sort();

  return [
    for (final id in ids)
      <String, dynamic>{
        'staffId': id,
        'version': version.number,
        'publishedBy': version.publishedBy,
        'publishedAt': version.publishedAt.millisecondsSinceEpoch,
        'exams': <Map<String, dynamic>>[
          for (final e in examsForStaff(version, id)) _examWithId(e),
        ],
      },
  ];
}

/// Turns a per-person document back into a small [RosterVersion] that holds
/// only that person's duties. The screens and the notification logic of the
/// staff side work with it unchanged. Returns null when the document is
/// broken.
RosterVersion? staffRosterFromMap(Map<String, dynamic> data) {
  final staffId = data['staffId'];
  final number = _asInt(data['version']);
  final publishedAt = _asInt(data['publishedAt']);
  final publishedBy = data['publishedBy'];
  final rawExams = _mapList(data['exams']);

  if (staffId is! String || staffId.isEmpty) return null;
  if (number == null || number < 1) return null;
  if (publishedAt == null) return null;
  if (publishedBy is! String) return null;
  if (rawExams == null) return null;

  final exams = <ExamSession>[];
  for (final item in rawExams) {
    final id = item['id'];
    if (id is! String) continue;
    final exam = examFromMap(id, item);
    if (exam != null) exams.add(exam);
  }

  return RosterVersion(
    number: number,
    duties: [for (final e in exams) Duty(staffId: staffId, examId: e.id)],
    staff: const [],
    exams: exams,
    vacancyCount: 0,
    publishedBy: publishedBy,
    publishedAt: DateTime.fromMillisecondsSinceEpoch(publishedAt, isUtc: true),
    changes: const [],
  );
}

/// Oldest version first.
List<RosterVersion> sortedVersions(List<RosterVersion> list) {
  return [...list]..sort((a, b) => a.number.compareTo(b.number));
}

/// True when both lists hold the same version numbers. A published version
/// never changes, so the numbers are enough. A database update that brings
/// nothing new must not replace the list.
bool sameVersionLists(List<RosterVersion> a, List<RosterVersion> b) {
  if (a.length != b.length) return false;
  final x = sortedVersions(a);
  final y = sortedVersions(b);
  for (var i = 0; i < x.length; i++) {
    if (x[i].number != y[i].number) return false;
  }
  return true;
}