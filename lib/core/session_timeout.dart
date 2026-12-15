import 'package:flutter/foundation.dart';

/// How long the app may stay in the background before the user has to sign
/// in again. Change the number to change the time.
const Duration backgroundLogoutAfter = Duration(minutes: 15);

/// Where the time of leaving the app is saved on the device.
const String leftAtKey = 'app_left_at';

/// The automatic sign-out is only used on a phone. In a browser the session
/// follows the normal behaviour of the browser.
bool get sessionTimeoutApplies => !kIsWeb;

/// True when the app has been away for [limit] or more.
/// [leftAtMillis] is the time it went to the background (milliseconds since
/// 1970), or null when it did not.
bool isSessionExpired({
  required int? leftAtMillis,
  required DateTime now,
  Duration limit = backgroundLogoutAfter,
}) {
  if (leftAtMillis == null) return false;

  final away =
      now.difference(DateTime.fromMillisecondsSinceEpoch(leftAtMillis));
  // A clock that went backwards cannot be trusted: sign out to be safe.
  return away.isNegative || away >= limit;
}