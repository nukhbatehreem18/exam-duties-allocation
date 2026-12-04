import 'package:intl/intl.dart';
import '../models/exam_session.dart';
import '../models/roster_version.dart';

/// The three ways a roster can be grouped in a report (FR-10).
enum ReportView { staff, date, room }

/// One line of a report: one duty.
class ReportEntry {
  final ExamSession exam;
  final String staffName;

  const ReportEntry(this.exam, this.staffName);
}

/// One group of a report, for example one staff member, one day or one room.
class ReportSection {
  final String title;
  final List<ReportEntry> entries;

  const ReportSection(this.title, this.entries);

  /// Total duty time of this group, in integer minutes.
  int get totalMinutes =>
      entries.fold<int>(0, (sum, e) => sum + e.exam.durationMinutes);
}

class _Row {
  final String staffId;
  final ReportEntry entry;

  const _Row(this.staffId, this.entry);
}

/// Same order every time: by exam start, then room, then staff name, then id.
int _compareEntries(ReportEntry a, ReportEntry b) {
  final byStart = a.exam.start.compareTo(b.exam.start);
  if (byStart != 0) return byStart;
  final byRoom =
      a.exam.room.toLowerCase().compareTo(b.exam.room.toLowerCase());
  if (byRoom != 0) return byRoom;
  final byName =
      a.staffName.toLowerCase().compareTo(b.staffName.toLowerCase());
  if (byName != 0) return byName;
  return a.exam.id.compareTo(b.exam.id);
}

/// Builds a report of one published roster version (FR-10).
/// The version's own copy of staff and exams is used, so the report still
/// reads correctly after staff or exams change later.
List<ReportSection> buildReport(RosterVersion version, ReportView view) {
  final examsById = {for (final e in version.exams) e.id: e};
  final names = version.staffNames;

  // One row per duty. A duty whose exam is missing is skipped.
  final rows = <_Row>[];
  for (final duty in version.duties) {
    final exam = examsById[duty.examId];
    if (exam == null) continue;
    rows.add(_Row(
      duty.staffId,
      ReportEntry(exam, names[duty.staffId] ?? duty.staffId),
    ));
  }
  rows.sort((a, b) => _compareEntries(a.entry, b.entry));

  switch (view) {
    case ReportView.staff:
      return _byStaff(version, rows);
    case ReportView.date:
      return _byDate(rows);
    case ReportView.room:
      return _byRoom(rows);
  }
}

/// Every staff member is listed, also those without duties (workload).
List<ReportSection> _byStaff(RosterVersion version, List<_Row> rows) {
  final staff = [...version.staff]..sort((a, b) {
      final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      return byName != 0 ? byName : a.id.compareTo(b.id);
    });
  final known = {for (final s in staff) s.id};

  final sections = <ReportSection>[
    for (final s in staff)
      ReportSection(s.name, [
        for (final r in rows)
          if (r.staffId == s.id) r.entry,
      ]),
  ];

  // Duties of people who are not in the staff list must never disappear.
  final unknown = {
    for (final r in rows)
      if (!known.contains(r.staffId)) r.staffId,
  }.toList()
    ..sort();
  for (final id in unknown) {
    sections.add(ReportSection(id, [
      for (final r in rows)
        if (r.staffId == id) r.entry,
    ]));
  }
  return sections;
}

List<ReportSection> _byDate(List<_Row> rows) {
  final groups = <DateTime, List<ReportEntry>>{};
  for (final r in rows) {
    final d = r.entry.exam.start;
    final day = DateTime(d.year, d.month, d.day);
    groups.putIfAbsent(day, () => <ReportEntry>[]).add(r.entry);
  }

  final days = groups.keys.toList()..sort();
  final fmt = DateFormat('EEE, d MMM yyyy');
  return [
    for (final day in days) ReportSection(fmt.format(day), groups[day]!),
  ];
}

/// "Room 1" and "room 1 " are the same room.
List<ReportSection> _byRoom(List<_Row> rows) {
  final groups = <String, List<ReportEntry>>{};
  final titles = <String, String>{};
  for (final r in rows) {
    final room = r.entry.exam.room.trim();
    final key = room.toLowerCase();
    titles.putIfAbsent(key, () => room);
    groups.putIfAbsent(key, () => <ReportEntry>[]).add(r.entry);
  }

  final keys = groups.keys.toList()..sort();
  return [
    for (final key in keys) ReportSection(titles[key]!, groups[key]!),
  ];
}