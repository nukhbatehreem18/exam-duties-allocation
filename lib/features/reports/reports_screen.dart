import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/time_utils.dart';
import '../../domain/roster_report.dart';
import '../../models/roster_version.dart';
import '../roster/roster_controller.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  ReportView _view = ReportView.staff;

  /// The second line of one report entry. It leaves out what the section
  /// title already says (staff, date or room).
  String _line(ReportEntry e) {
    final dateFmt = DateFormat('EEE, d MMM yyyy');
    final timeFmt = DateFormat('HH:mm');
    final time =
        '${timeFmt.format(e.exam.start)} - ${timeFmt.format(e.exam.end)}';

    switch (_view) {
      case ReportView.staff:
        return '${e.exam.room} | ${dateFmt.format(e.exam.start)} | $time';
      case ReportView.date:
        return '${e.exam.room} | $time | ${e.staffName}';
      case ReportView.room:
        return '${dateFmt.format(e.exam.start)} | $time | ${e.staffName}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final versions = ref.watch(rosterProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: versions.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No roster has been published yet. Reports are made from '
                  'the published roster.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : _report(context, versions.last),
    );
  }

  Widget _report(BuildContext context, RosterVersion latest) {
    final sections = buildReport(latest, _view);
    final published =
        DateFormat('d MMM yyyy, HH:mm').format(toKarachi(latest.publishedAt));

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Roster version ${latest.number}, published $published '
                '(UTC+05:00)'),
            if (latest.vacancyCount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('${latest.vacancyCount} vacancies in this version'),
              ),
            const SizedBox(height: 12),
            SegmentedButton<ReportView>(
              segments: const [
                ButtonSegment(value: ReportView.staff, label: Text('By staff')),
                ButtonSegment(value: ReportView.date, label: Text('By date')),
                ButtonSegment(value: ReportView.room, label: Text('By room')),
              ],
              selected: {_view},
              onSelectionChanged: (selected) =>
                  setState(() => _view = selected.first),
            ),
            const SizedBox(height: 12),
            if (sections.isEmpty) const Text('Nothing to show.'),
            for (final s in sections)
              Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      title: Text(s.title),
                      subtitle: Text(
                        '${s.entries.length} duties, '
                        '${formatMinutes(s.totalMinutes)}',
                      ),
                    ),
                    if (s.entries.isEmpty)
                      const ListTile(dense: true, title: Text('No duties')),
                    for (final e in s.entries)
                      ListTile(
                        dense: true,
                        title: Text(e.exam.course),
                        subtitle: Text(_line(e)),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}