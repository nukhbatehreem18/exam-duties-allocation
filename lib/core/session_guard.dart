import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../data/staff_repository.dart';
import '../features/auth/auth_controller.dart';
import 'app_prefs.dart';
import 'session_timeout.dart';

/// The clock of the app. The tests replace it to move the time forward.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Signs the user out when the app stayed in the background for too long.
///
/// When the app goes to the background the time is noted (also on the device,
/// in case the system closes the app). When it comes back, the user is signed
/// out if the time away was [limit] or more.
class SessionGuard extends ConsumerStatefulWidget {
  const SessionGuard({
    super.key,
    required this.child,
    this.enabled = true,
    this.limit = backgroundLogoutAfter,
  });

  final Widget child;
  final bool enabled;
  final Duration limit;

  @override
  ConsumerState<SessionGuard> createState() => _SessionGuardState();
}

class _SessionGuardState extends ConsumerState<SessionGuard>
    with WidgetsBindingObserver {
  DateTime? _leftAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.enabled) return;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _leftTheApp();
    } else if (state == AppLifecycleState.resumed) {
      _backInTheApp();
    }
  }

  void _leftTheApp() {
    if (_leftAt != null) return; // "hidden" and "paused" both arrive
    if (ref.read(authProvider) == null) return; // nobody to sign out

    final now = ref.read(clockProvider)();
    _leftAt = now;
    unawaited(ref
        .read(appPrefsProvider)
        .writeInt(leftAtKey, now.millisecondsSinceEpoch));
  }

  void _backInTheApp() {
    final leftAt = _leftAt;
    _leftAt = null;
    if (leftAt == null) return;
    unawaited(ref.read(appPrefsProvider).remove(leftAtKey));

    final expired = isSessionExpired(
      leftAtMillis: leftAt.millisecondsSinceEpoch,
      now: ref.read(clockProvider)(),
      limit: widget.limit,
    );
    if (!expired || ref.read(authProvider) == null) return;

    unawaited(ref.read(authProvider.notifier).logout());
    ref.read(syncErrorProvider.notifier).report(
          'You were signed out because the app stayed in the background '
          'for too long. Please sign in again.',
        );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}