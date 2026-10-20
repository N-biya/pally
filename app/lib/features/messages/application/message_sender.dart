import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/messaging_repositories.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/settings/whatsapp_settings.dart';
import 'package:parchi/core/utils/contact_launcher.dart';
import 'package:parchi/core/utils/share.dart';
import 'package:uuid/uuid.dart';

/// WhatsApp Business's Android package.
const whatsAppBusinessPackage = 'com.whatsapp.w4b';

/// Opens [url] in the app [package]; false if not installed.
typedef OpenInApp = Future<bool> Function(String url, String package);

Future<bool> openInAppViaChannel(String url, String package) async {
  try {
    return await const MethodChannel(
          'parchi/intake',
        ).invokeMethod<bool>('openWhatsApp', {
          'url': url,
          'package': package,
        }) ??
        false;
  } on MissingPluginException {
    return false;
  }
}

/// Sends a customer message the seller then taps send on (MSG-02, ARCH §8,
/// PRD MSG-4/5): WhatsApp Business when chosen and installed, else the
/// default wa.me handler; no phone (or no WhatsApp) → the share sheet.
/// Every send is logged in `message_log` ("opened in WhatsApp").
class MessageSender {
  MessageSender({
    required ContactLauncher launcher,
    required Sharer share,
    required OpenInApp openInApp,
    required MessageLogRepository log,
    required WhatsAppApp app,
    DateTime Function()? clock,
  }) : _launcher = launcher,
       _share = share,
       _openInApp = openInApp,
       _log = log,
       _app = app,
       _clock = clock ?? DateTime.now;

  final ContactLauncher _launcher;
  final Sharer _share;
  final OpenInApp _openInApp;
  final MessageLogRepository _log;
  final WhatsAppApp _app;
  final DateTime Function() _clock;

  Future<void> send({
    required String? phone,
    required String text,
    String? orderId,
    String? customerId,
    TemplateKind? kind,
  }) async {
    var opened = false;
    if (phone != null) {
      if (_app == WhatsAppApp.business) {
        opened = await _openInApp(
          ContactLauncher.waUri(phone, text: text).toString(),
          whatsAppBusinessPackage,
        );
      }
      if (!opened) opened = await _launcher.whatsApp(phone, text: text);
    }
    if (!opened) await _share(text: text, files: const []);
    await _log.record(
      id: const Uuid().v7(),
      at: _clock().toUtc(),
      orderId: orderId,
      customerId: customerId,
      kind: kind,
    );
  }
}

final openInAppProvider = Provider<OpenInApp>((ref) => openInAppViaChannel);

final messageSenderProvider = Provider<MessageSender>(
  (ref) => MessageSender(
    launcher: ref.watch(contactLauncherProvider),
    share: ref.watch(sharerProvider),
    openInApp: ref.watch(openInAppProvider),
    log: ref.watch(messageLogRepositoryProvider),
    app: ref.watch(whatsAppAppProvider),
  ),
);
