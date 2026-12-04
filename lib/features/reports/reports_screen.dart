import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import '../../core/time_utils.dart';
import '../../domain/duty_sheet.dart';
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
    final timeFmt = DateFormat('h:mm a');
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

  /// Runs a PDF action and shows a message if it fails.
  Future<void> _runPdf(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not create the PDF. Please try again.'),
        ),
      );
    }
  }

  /// Saves the duty sheet (download in the browser, share sheet on a phone).
  Future<void> _download(RosterVersion version) => _runPdf(() async {
        final bytes = await buildDutySheetPdf(version: version, view: _view);
        await Printing.sharePdf(
          bytes: bytes,
          filename: dutySheetFileName(version, _view),
        );
      });

  /// Opens the print dialog.
  Future<void> _print(RosterVersion version) => _runPdf(() async {
        await Printing.layoutPdf(
          name: dutySheetFileName(version, _view),
          onLayout: (_) => buildDutySheetPdf(version: version, view: _view),
        );
      });

  @override
  Widget build(BuildContext context) {
    final versions = ref.watch(rosterProvider);
    final latest = versions.isEmpty ? null : versions.last;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        actions: [
          IconButton(
            tooltip: 'Download PDF',
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: latest == null ? null : () => _download(latest),
          ),
          IconButton(
            tooltip: 'Print',
            icon: const Icon(Icons.print),
            onPressed: latest == null ? null : () => _print(latest),
          ),
        ],
      ),
      body: latest == null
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
          : _report(context, latest),
    );
  }

  Widget _report(BuildContext context, RosterVersion latest) {
    final sections = buildReport(latest, _view);
    final published =
        DateFormat('d MMM yyyy, h:mm a').format(toKarachi(latest.publishedAt));

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Roster version ${latest.number}, published $published'),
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
                        '${dutyCountText(s.entries.length)}, '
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