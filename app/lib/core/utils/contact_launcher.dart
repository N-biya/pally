import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the dialer, WhatsApp chats and maps (PRD CUS-4, MSG-4). One place
/// so tests can swap it and so WhatsApp Business support (SET) slots in.
class ContactLauncher {
  const ContactLauncher({Future<bool> Function(Uri uri)? open})
    : _opener = open;

  final Future<bool> Function(Uri uri)? _opener;

  Future<bool> call(String e164) => _open(Uri(scheme: 'tel', path: e164));

  /// Click-to-chat; [text] pre-fills the message (MSG tickets).
  Future<bool> whatsApp(String e164, {String? text}) =>
      _open(waUri(e164, text: text));

  /// `https://wa.me/<digits>?text=…` (ARCH §8). No trailing `?` when there
  /// is no text.
  static Uri waUri(String e164, {String? text}) => Uri.https(
    'wa.me',
    '/${e164.replaceAll(RegExp(r'\D'), '')}',
    text == null ? null : {'text': text},
  );

  Future<bool> openUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
      return Future.value(false);
    }
    return _open(uri);
  }

  Future<bool> _open(Uri uri) =>
      (_opener ?? (u) => launchUrl(u, mode: LaunchMode.externalApplication))(
        uri,
      );
}

final contactLauncherProvider = Provider<ContactLauncher>(
  (ref) => const ContactLauncher(),
);
