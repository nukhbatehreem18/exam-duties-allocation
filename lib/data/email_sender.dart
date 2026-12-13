import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/duty_emails.dart';

/// Sends emails. The app only talks to this interface, so the tests use a
/// fake one and the real app uses EmailJS.
abstract class EmailSender {
  /// How long to wait between two emails (EmailJS allows one per second).
  Duration get pause;

  /// Sends one email. Returns an error message, or null on success.
  /// Never throws.
  Future<String?> send(DutyEmail email);
}

/// Null means "no emails" (used by the tests, and when EmailJS is not set up).
/// main.dart replaces it with the real sender.
final emailSenderProvider = Provider<EmailSender?>((ref) => null);