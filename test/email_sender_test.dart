import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:exam_duties_allocation/data/emailjs_sender.dart';
import 'package:exam_duties_allocation/domain/duty_emails.dart';

void main() {
  const email = DutyEmail(
    toEmail: 'a@b.com',
    toName: 'Ali',
    subject: 'Subject',
    message: 'Line 1\nLine 2',
  );

  test('the body has the fields that EmailJS expects', () {
    final body = emailJsBody(
      email,
      serviceId: 'svc',
      templateId: 'tpl',
      publicKey: 'key',
    );

    expect(body['service_id'], 'svc');
    expect(body['template_id'], 'tpl');
    expect(body['user_id'], 'key');
    expect(body['template_params'], {
      'to_email': 'a@b.com',
      'to_name': 'Ali',
      'subject': 'Subject',
      'message': 'Line 1\nLine 2',
    });
  });

  test('a successful answer gives no error and sends one JSON request',
      () async {
    late http.Request seen;
    final sender = EmailJsSender(
      client: MockClient((request) async {
        seen = request;
        return http.Response('OK', 200);
      }),
    );

    expect(await sender.send(email), isNull);
    expect(seen.method, 'POST');
    expect(seen.url.host, 'api.emailjs.com');
    expect(seen.headers['Content-Type'], contains('application/json'));
    expect(jsonDecode(seen.body)['template_params']['to_email'], 'a@b.com');
  });

  test('a refusal gives the status and the reason', () async {
    final sender = EmailJsSender(
      client: MockClient(
        (request) async => http.Response('The Public Key is invalid', 400),
      ),
    );

    final error = await sender.send(email);

    expect(error, contains('400'));
    expect(error, contains('Public Key'));
  });

  test('a network failure gives a short message and never throws', () async {
    final sender = EmailJsSender(
      client: MockClient((request) async => throw Exception('no internet')),
    );

    expect(await sender.send(email), 'could not reach the email service');
  });

  test('one second is kept between two emails', () {
    expect(EmailJsSender().pause, const Duration(milliseconds: 1100));
  });
}