import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/time_utils.dart';
import '../../domain/staff_notifications.dart';
import '../auth/auth_controller.dart';
import '../roster/roster_controller.dart';
import 'notification_controller.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staffId = ref.watch(authProvider)?.staffId;
    final notes = ref.watch(myNotificationsProvider);
    final unread = ref.watch(unreadCountProvider);
    final seen = staffId == null ? 0 : (ref.watch(seenProvider)[staffId] ?? 0);

    void markAllRead() {
      final id = staffId;
      final versions = ref.read(rosterProvider);
      if (id == null || versions.isEmpty) return;
      ref.read(seenProvider.notifier).markSeen(id, versions.last.number);
    }

    final Widget body;
    if (staffId == null) {
      body = const Center(
        child: Text('No staff profile is linked to this account.'),
      );
    } else if (notes.isEmpty) {
      body = const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No notifications yet. You will be notified when a roster is '
            'published or your duties change.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    } else {
      body = Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final n in notes) _card(n, isNew: n.versionNumber > seen),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          TextButton(
            onPressed: unread == 0 ? null : markAllRead,
            child: const Text('Mark all as read'),
          ),
        ],
      ),
      body: body,
    );
  }

  Widget _card(DutyNotification n, {required bool isNew}) {
    final stampFmt = DateFormat('d MMM yyyy, HH:mm');
    final dateFmt = DateFormat('EEE, d MMM yyyy');
    final timeFmt = DateFormat('HH:mm');

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            title: Text(
              isNew
                  ? 'Roster version ${n.versionNumber} (new)'
                  : 'Roster version ${n.versionNumber}',
              style: TextStyle(
                fontWeight: isNew ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            subtitle: Text(
              'Published ${stampFmt.format(toKarachi(n.publishedAt))} '
              '(UTC+05:00)',
            ),
          ),
          for (final c in n.changes)
            ListTile(
              dense: true,
              leading: Icon(
                c.kind == ChangeKind.added
                    ? Icons.add_circle_outline
                    : Icons.remove_circle_outline,
              ),
              title: Text(
                c.kind == ChangeKind.added
                    ? 'New duty: ${c.exam.course}'
                    : 'Duty removed: ${c.exam.course}',
              ),
              subtitle: Text(
                '${c.exam.room} | ${dateFmt.format(c.exam.start)} | '
                '${timeFmt.format(c.exam.start)} - '
                '${timeFmt.format(c.exam.end)}',
              ),
            ),
        ],
      ),
    );
  }
}