import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/time_utils.dart';
import 'roster_controller.dart';

class VersionHistoryScreen extends ConsumerWidget {
  const VersionHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Newest version first.
    final versions = ref.watch(rosterProvider).reversed.toList();
    final stampFmt = DateFormat('d MMM yyyy, HH:mm');
    const bold = TextStyle(fontWeight: FontWeight.bold);

    return Scaffold(
      appBar: AppBar(title: const Text('Version History')),
      body: versions.isEmpty
          ? const Center(child: Text('No roster has been published yet'))
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 700),
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: versions.length,
                  itemBuilder: (context, i) {
                    final v = versions[i];
                    final names = v.staffNames;
                    final exams = [...v.exams]
                      ..sort((a, b) => a.start.compareTo(b.start));

                    return Card(
                      child: ExpansionTile(
                        initiallyExpanded: i == 0,
                        title: Text('Version ${v.number}'),
                        subtitle: Text(
                          'Published by ${v.publishedBy} | '
                          '${stampFmt.format(toKarachi(v.publishedAt))} '
                          '(UTC+05:00)',
                        ),
                        children: [
                          const ListTile(
                            dense: true,
                            title: Text('Changes', style: bold),
                          ),
                          for (final c in v.changes)
                            ListTile(
                              dense: true,
                              leading: const Icon(Icons.edit_note),
                              title: Text(c),
                            ),
                          const ListTile(
                            dense: true,
                            title: Text('Roster', style: bold),
                          ),
                          for (final e in exams)
                            ListTile(
                              dense: true,
                              title: Text(e.course),
                              subtitle: Text(_assigned(v.duties
                                  .where((d) => d.examId == e.id)
                                  .map((d) => names[d.staffId] ?? d.staffId)
                                  .toList())),
                            ),
                          if (v.vacancyCount > 0)
                            ListTile(
                              dense: true,
                              leading: const Icon(Icons.warning_amber),
                              title: Text('${v.vacancyCount} vacancies'),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
    );
  }

  static String _assigned(List<String> people) =>
      people.isEmpty ? 'No one assigned' : people.join(', ');
}