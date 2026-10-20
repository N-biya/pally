import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/messaging_repositories.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/settings/whatsapp_settings.dart';
import 'package:parchi/core/utils/contact_launcher.dart';
import 'package:parchi/features/messages/application/message_sender.dart';

import '../../helpers/sample_models.dart';

void main() {
  late AppDatabase db;
  late MessageLogRepository log;
  late List<String> events;

  setUp(() {
    db = inMemoryDatabase();
    log = MessageLogRepository(db, businessId: bizId);
    events = [];
  });
  tearDown(() => db.close());

  MessageSender sender({
    WhatsAppApp app = WhatsAppApp.whatsapp,
    bool businessInstalled = true,
    bool whatsAppOpens = true,
  }) => MessageSender(
    app: app,
    log: log,
    clock: () => t0,
    launcher: ContactLauncher(
      open: (u) async {
        events.add('default ${u.host}${u.path}?${u.queryParameters['text']}');
        return whatsAppOpens;
      },
    ),
    openInApp: (url, pkg) async {
      events.add('package $pkg');
      return businessInstalled;
    },
    share: ({text, files = const []}) async => events.add('share $text'),
  );

  test('default WhatsApp with the text; logged', () async {
    await sender().send(
      phone: '+923001234567',
      text: 'Hi Ayesha',
      orderId: 'o1',
      customerId: 'c1',
      kind: TemplateKind.confirmation,
    );
    expect(events, ['default wa.me/923001234567?Hi Ayesha']);
    final entry = (await log.watchForOrder('o1').first).single;
    expect(
      (entry.customerId, entry.templateKind, entry.openedAt),
      ('c1', TemplateKind.confirmation, t0),
    );
    // Synced like everything else.
    expect(await log.outbox.pending(), hasLength(1));
  });

  test('WhatsApp Business when chosen and installed', () async {
    await sender(
      app: WhatsAppApp.business,
    ).send(phone: '+923001234567', text: 'x');
    expect(events, ['package com.whatsapp.w4b']);
  });

  test('Business not installed → falls back to default', () async {
    await sender(
      app: WhatsAppApp.business,
      businessInstalled: false,
    ).send(phone: '+923001234567', text: 'x');
    expect(events, [
      'package com.whatsapp.w4b',
      'default wa.me/923001234567?x',
    ]);
  });

  test('no phone → share sheet; still logged', () async {
    await sender().send(phone: null, text: 'Hello', orderId: 'o1');
    expect(events, ['share Hello']);
    expect(await log.watchForOrder('o1').first, hasLength(1));
  });

  test('nothing opens WhatsApp → share sheet', () async {
    await sender(whatsAppOpens: false).send(phone: '+923001234567', text: 'y');
    expect(events.last, 'share y');
  });
}
