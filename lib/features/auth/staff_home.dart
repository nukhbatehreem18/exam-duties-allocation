import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import '../../core/time_utils.dart';
import '../../domain/duty_sheet.dart';
import '../../domain/my_duties.dart';
import '../../models/roster_version.dart';
import '../notifications/notification_controller.dart';
import '../roster/roster_controller.dart';
import 'auth_controller.dart';

class StaffHome extends ConsumerWidget {
  const StaffHome({super.key});

  /// Saves the duty sheet (download in the browser, share sheet on a phone).
  Future<void> _downloadSheet(
    BuildContext context,
    RosterVersion latest,
    String staffId,
    String name,
  ) async {
    try {
      final bytes = await buildStaffDutySheetPdf(
        version: latest,
        staffId: staffId,
        staffName: name,
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename: staffDutySheetFileName(latest, name),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not create the PDF. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider);
    final versions = ref.watch(rosterProvider);
    final unread = ref.watch(unreadCountProvider);

    final latest = versions.isEmpty ? null : versions.last;
    final staffId = user?.staffId;
    final canExport = latest != null && staffId != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Duties'),
        actions: [
          IconButton(
            tooltip: 'My duty sheet (PDF)',
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: canExport
                ? () => _downloadSheet(
                      context,
                      latest,
                      staffId,
                      user?.name ?? 'Staff',
                    )
                : null,
          ),
          IconButton(
            tooltip: 'Notifications',
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () => context.push('/staff/notifications'),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authProvider.notifier).logout(),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Welcome, ${user?.name ?? ''}',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 16),
              ..._content(context, staffId, versions),
            ],
          ),
        ),
      ),
    );
  }

  /// Staff only ever see the latest PUBLISHED roster, never the draft.
  List<Widget> _content(
      BuildContext context, String? staffId, List<RosterVersion> versions) {
    if (staffId == null) {
      return const [Text('No staff profile is linked to this account.')];
    }
    if (versions.isEmpty) {
      return const [
        Text(
          'No roster has been published yet. Your duties will appear '
          'here after the coordinator publishes the roster.',
        ),
      ];
    }

    final latest = versions.last;
    final exams = examsForStaff(latest, staffId);
    final total = exams.fold<int>(0, (sum, e) => sum + e.durationMinutes);
    final published =
        DateFormat('d MMM yyyy, h:mm a').format(toKarachi(latest.publishedAt));
    final dateFmt = DateFormat('EEE, d MMM yyyy');
    final timeFmt = DateFormat('h:mm a');

    return [
      Text('Roster version ${latest.number}, published $published'),
      const SizedBox(height: 8),
      if (exams.isEmpty)
        const Text('You have no duties in this roster.')
      else ...[
        Text('${exams.length} duties, ${formatMinutes(total)} in total'),
        const SizedBox(height: 8),
        for (final e in exams)
          Card(
            child: ListTile(
              title: Text(e.course),
              subtitle: Text(
                '${e.room} | ${dateFmt.format(e.start)}\n'
                '${timeFmt.format(e.start)} - ${timeFmt.format(e.end)} '
                '(${formatMinutes(e.durationMinutes)})',
              ),
              isThreeLine: true,
            ),
          ),
      ],
    ];
  }
}