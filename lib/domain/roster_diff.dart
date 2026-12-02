import 'dart:math';
import '../models/duty.dart';

/// Describes what changed between two duty lists, one line per change.
/// Example: "SEN-311: Sara Ahmed replaced by Hina".
/// The result is sorted by exam id, so it is always repeatable.
List<String> describeChanges({
  required List<Duty> before,
  required List<Duty> after,
  required Map<String, String> staffNames,
  required Map<String, String> examTitles,
}) {
  String staffName(String id) => staffNames[id] ?? id;

  final examIds = <String>{
    ...before.map((d) => d.examId),
    ...after.map((d) => d.examId),
  }.toList()
    ..sort();

  final changes = <String>[];
  for (final examId in examIds) {
    final title = examTitles[examId] ?? examId;

    final oldIds =
        before.where((d) => d.examId == examId).map((d) => d.staffId).toSet();
    final newIds =
        after.where((d) => d.examId == examId).map((d) => d.staffId).toSet();

    final removed = oldIds.difference(newIds).toList()..sort();
    final added = newIds.difference(oldIds).toList()..sort();
    final pairs = min(removed.length, added.length);

    // One person out and one person in on the same exam = a replacement.
    for (var i = 0; i < pairs; i++) {
      changes.add('$title: ${staffName(removed[i])} replaced by '
          '${staffName(added[i])}');
    }
    for (var i = pairs; i < removed.length; i++) {
      changes.add('$title: ${staffName(removed[i])} removed');
    }
    for (var i = pairs; i < added.length; i++) {
      changes.add('$title: ${staffName(added[i])} added');
    }
  }
  return changes;
}