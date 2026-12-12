import 'dart:convert';
import 'package:http/http.dart' as http;
import '../domain/duty_emails.dart';
import 'email_config.dart';
import 'email_sender.dart';

const _endpoint = 'https://api.emailjs.com/api/v1.0/email/send';

/// The JSON body that EmailJS expects.
Map<String, dynamic> emailJsBody(
  DutyEmail email, {
  required String serviceId,
  required String templateId,
  required String publicKey,
}) {
  return <String, dynamic>{
    'service_id': serviceId,
    'template_id': templateId,
    'user_id': publicKey,
    'template_params': <String, String>{
      'to_email': email.toEmail,
      'to_name': email.toName,
      'subject': email.subject,
      'message': email.message,
    },
  };
}

/// Sends the emails through EmailJS (emailjs.com).
class EmailJsSender implements EmailSender {
  EmailJsSender({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  @override
  Duration get pause => const Duration(milliseconds: 1100);

  @override
  Future<String?> send(DutyEmail email) async {
    try {
      final response = await _client
          .post(
            Uri.parse(_endpoint),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(emailJsBody(
              email,
              serviceId: EmailConfig.serviceId,
              templateId: EmailConfig.templateId,
              publicKey: EmailConfig.publicKey,
            )),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) return null;

      final text = response.body.trim();
      final reason = text.length > 100 ? text.substring(0, 100) : text;
      return 'the email service refused it (${response.statusCode}: $reason)';
    } catch (_) {
      return 'could not reach the email service';
    }
  }
}