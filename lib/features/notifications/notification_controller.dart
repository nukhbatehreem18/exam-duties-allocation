import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_prefs.dart';
import '../../domain/staff_notifications.dart';
import '../auth/auth_controller.dart';
import '../roster/roster_controller.dart';

String _numberKey(String staffId) => 'seen_version_$staffId';
String _timeKey(String staffId) => 'seen_time_$staffId';

/// Remembers, for each staff member, the last roster version they have read.
/// The mark is also saved on the device, so it survives closing the app.
class SeenController extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() => const {}; // nothing read in this session yet

  /// Marks versions up to [versionNumber] as read. Never goes backwards.
  void markSeen(String staffId, int versionNumber) {
    if ((state[staffId] ?? 0) < versionNumber) {
      state = {...state, staffId: versionNumber};
    }
    _remember(staffId, versionNumber);
  }

  /// Saves the mark on the device: the version number and the time that
  /// version was published. The time makes sure that a database that was
  /// emptied and filled again (the numbers start from 1 again) is not
  /// mistaken for the old one.
  void _remember(String staffId, int versionNumber) {
    final matches =
        ref.read(rosterProvider).where((v) => v.number == versionNumber);
    if (matches.isEmpty) return;

    final at = matches.first.publishedAt.millisecondsSinceEpoch;
    final prefs = ref.read(appPrefsProvider);
    final savedNumber = prefs.readInt(_numberKey(staffId)) ?? 0;
    final savedAt = prefs.readInt(_timeKey(staffId)) ?? 0;

    // Only ever move the saved mark forward.
    if (versionNumber > savedNumber || at > savedAt) {
      unawaited(prefs.writeInt(_numberKey(staffId), versionNumber));
      unawaited(prefs.writeInt(_timeKey(staffId), at));
    }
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

/// The version numbers of the notifications that the logged-in staff member
/// has not read yet.
final unreadVersionsProvider = Provider<Set<int>>((ref) {
  final staffId = ref.watch(authProvider)?.staffId;
  if (staffId == null) return const {};

  final readNow = ref.watch(seenProvider)[staffId] ?? 0;
  final prefs = ref.read(appPrefsProvider);
  final savedNumber = prefs.readInt(_numberKey(staffId)) ?? 0;
  final savedAt = prefs.readInt(_timeKey(staffId)) ?? 0;

  // Read in this session, or read earlier and saved on the device.
  bool isRead(DutyNotification n) =>
      n.versionNumber <= readNow ||
      (n.versionNumber <= savedNumber &&
          n.publishedAt.millisecondsSinceEpoch <= savedAt);

  return {
    for (final n in ref.watch(myNotificationsProvider))
      if (!isRead(n)) n.versionNumber,
  };
});

/// How many notifications the logged-in staff member has not read yet.
final unreadCountProvider =
    Provider<int>((ref) => ref.watch(unreadVersionsProvider).length);