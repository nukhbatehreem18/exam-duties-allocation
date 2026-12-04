import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/time_utils.dart';
import '../../domain/my_duties.dart';
import '../../models/roster_version.dart';
import '../notifications/notification_controller.dart';
import '../roster/roster_controller.dart';
import 'auth_controller.dart';

class StaffHome extends ConsumerWidget {
  const StaffHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider);
    final versions = ref.watch(rosterProvider);
    final unread = ref.watch(unreadCountProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Duties'),
        actions: [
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
              ..._content(context, user?.staffId, versions),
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
        DateFormat('d MMM yyyy, HH:mm').format(toKarachi(latest.publishedAt));
    final dateFmt = DateFormat('EEE, d MMM yyyy');
    final timeFmt = DateFormat('HH:mm');

    return [
      Text('Roster version ${latest.number}, published $published (UTC+05:00)'),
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