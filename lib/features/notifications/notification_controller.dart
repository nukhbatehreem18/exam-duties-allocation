import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/staff_notifications.dart';
import '../auth/auth_controller.dart';
import '../roster/roster_controller.dart';

/// Remembers, for each staff member, the last roster version they have seen.
class SeenController extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() => const {}; // nobody has seen anything yet

  /// Marks versions up to [versionNumber] as read. Never goes backwards.
  void markSeen(String staffId, int versionNumber) {
    if ((state[staffId] ?? 0) >= versionNumber) return;
    state = {...state, staffId: versionNumber};
  }
}

final seenProvider =
    NotifierProvider<SeenController, Map<String, int>>(SeenController.new);

/// Notifications of the logged-in staff member, newest first.
/// The coordinator and a logged-out user have none.
final myNotificationsProvider = Provider<List<DutyNotification>>((ref) {
  final staffId = ref.watch(authProvider)?.staffId;
  if (staffId == null) return const [];
  return notificationsFor(ref.watch(rosterProvider), staffId);
});

/// How many notifications the logged-in staff member has not read yet.
final unreadCountProvider = Provider<int>((ref) {
  final staffId = ref.watch(authProvider)?.staffId;
  if (staffId == null) return 0;
  final seen = ref.watch(seenProvider)[staffId] ?? 0;
  return ref
      .watch(myNotificationsProvider)
      .where((n) => n.versionNumber > seen)
      .length;
});