/// The three values of your EmailJS account (emailjs.com).
/// They are public by design: the template decides what can be sent.
class EmailConfig {
  static const serviceId = 'service_0z4migp';
  static const templateId = 'template_kgi1e3h';
  static const publicKey = '-sJzayq0eJKJ-zIGZ';

  /// False until the three values above have been replaced.
  static bool get isConfigured =>
      !serviceId.startsWith('PASTE_') &&
      !templateId.startsWith('PASTE_') &&
      !publicKey.startsWith('PASTE_');
}