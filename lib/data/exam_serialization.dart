import '../models/exam_session.dart';

/// The shape of one exam document in Firestore (collection "exams"):
///   course, room: text
///   start, end: milliseconds since 1970 UTC (whole numbers)
///   requiredInvigilators: whole number
/// The duration is not saved. It is always calculated from start and end,
/// so the two can never disagree.
Map<String, dynamic> examToMap(ExamSession exam) {
  return <String, dynamic>{
    'course': exam.course,
    'room': exam.room,
    'start': exam.start.millisecondsSinceEpoch,
    'end': exam.end.millisecondsSinceEpoch,
    'requiredInvigilators': exam.requiredInvigilators,
  };
}

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is double && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  return null;
}

/// Builds an [ExamSession] from a document. Returns null when the document
/// is broken, so one bad document never breaks the whole list.
ExamSession? examFromMap(String id, Map<String, dynamic> data) {
  final course = data['course'];
  final room = data['room'];
  final start = _asInt(data['start']);
  final end = _asInt(data['end']);
  final required = _asInt(data['requiredInvigilators']);

  if (course is! String || course.trim().isEmpty) return null;
  if (room is! String || room.trim().isEmpty) return null;
  if (start == null || end == null || end <= start) return null;
  if (required == null || required <= 0) return null;

  return ExamSession(
    id: id,
    course: course.trim(),
    room: room.trim(),
    start: DateTime.fromMillisecondsSinceEpoch(start),
    end: DateTime.fromMillisecondsSinceEpoch(end),
    requiredInvigilators: required,
  );
}

/// By start time, then room (ignoring case), then id. Same order every time.
List<ExamSession> sortedExams(List<ExamSession> list) {
  return [...list]..sort((a, b) {
      final byStart = a.start.compareTo(b.start);
      if (byStart != 0) return byStart;
      final byRoom = a.room.toLowerCase().compareTo(b.room.toLowerCase());
      if (byRoom != 0) return byRoom;
      return a.id.compareTo(b.id);
    });
}

bool _sameExam(ExamSession a, ExamSession b) {
  return a.id == b.id &&
      a.course == b.course &&
      a.room == b.room &&
      a.start.isAtSameMomentAs(b.start) &&
      a.end.isAtSameMomentAs(b.end) &&
      a.requiredInvigilators == b.requiredInvigilators;
}

/// True when both lists hold the same exams with the same data, whatever
/// the order. A database update that changes nothing must not replace the
/// list, otherwise a finished allocation would wrongly look outdated.
bool sameExamLists(List<ExamSession> a, List<ExamSession> b) {
  if (a.length != b.length) return false;
  final x = [...a]..sort((p, q) => p.id.compareTo(q.id));
  final y = [...b]..sort((p, q) => p.id.compareTo(q.id));
  for (var i = 0; i < x.length; i++) {
    if (!_sameExam(x[i], y[i])) return false;
  }
  return true;
}