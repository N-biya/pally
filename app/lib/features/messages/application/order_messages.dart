import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show StreamProviderFamily;
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/data/messaging_repositories.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/domain/pricing.dart';
import 'package:parchi/core/l10n/locale_controller.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/messaging.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/features/messages/application/message_sender.dart';
import 'package:parchi/features/messages/domain/template_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Template languages, in picker order.
const templateLanguages = ['en', 'ur_roman', 'ur'];

/// The language messages are written in, remembered on this phone; by
/// default the app's language (Urdu app → Urdu, else English).
class MessageLanguage extends Notifier<String> {
  static const key = 'messages.language';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  String build() {
    final saved = _prefs.getString(key);
    if (saved != null && templateLanguages.contains(saved)) return saved;
    return ref.watch(localeControllerProvider) == AppLanguage.urdu
        ? 'ur'
        : 'en';
  }

  Future<void> set(String language) async {
    state = language;
    await _prefs.setString(key, language);
  }
}

final messageLanguageProvider = NotifierProvider<MessageLanguage, String>(
  MessageLanguage.new,
);

/// All live templates (seeded by the server, synced down).
final templatesProvider = StreamProvider<List<MessageTemplate>>(
  (ref) => ref.watch(messageTemplateRepositoryProvider).watchAllSorted(),
);

/// An order's "sent" log, newest first (PRD MSG-5).
final StreamProviderFamily<List<MessageLogEntry>, String>
orderMessageLogProvider = StreamProvider.family(
  (ref, orderId) =>
      ref.watch(messageLogRepositoryProvider).watchForOrder(orderId),
);

/// The message an order's status calls for (PRD MSG-6): confirmation for
/// new and confirmed orders, the ready / on-the-way notes, and once
/// delivered a payment reminder if money is owed, else a thank-you.
TemplateKind? suggestedKind(Order o, {required int paidPaisa}) =>
    switch (o.status) {
      OrderStatus.newOrder ||
      OrderStatus.confirmed ||
      OrderStatus.preparing => TemplateKind.confirmation,
      OrderStatus.ready => TemplateKind.ready,
      OrderStatus.outForDelivery => TemplateKind.outForDelivery,
      OrderStatus.delivered =>
        balance(totalPaisa: o.totalPaisa, paidPaisa: paidPaisa) > 0
            ? TemplateKind.paymentReminder
            : TemplateKind.thankYou,
      OrderStatus.cancelled => null,
    };

/// The template of [kind] in [language], else English, else any.
MessageTemplate? pickTemplate(
  List<MessageTemplate> all,
  TemplateKind kind,
  String language,
) {
  final ofKind = [
    for (final t in all)
      if (t.kind == kind) t,
  ];
  return ofKind.where((t) => t.language == language).firstOrNull ??
      ofKind.where((t) => t.language == 'en').firstOrNull ??
      ofKind.firstOrNull;
}

/// Loads what an order message needs and sends [template] (or the
/// [kind] template in the chosen language). Returns false if there is no
/// such template yet (e.g. before the first sync).
Future<bool> sendOrderMessage(
  WidgetRef ref, {
  required String orderId,
  TemplateKind? kind,
  MessageTemplate? template,
}) async {
  final order = await ref.read(orderRepositoryProvider).getById(orderId);
  if (order == null) return false;
  final t =
      template ??
      pickTemplate(
        await ref
            .read(messageTemplateRepositoryProvider)
            .watchAllSorted()
            .first,
        kind!,
        ref.read(messageLanguageProvider),
      );
  if (t == null) return false;
  final items = await ref.read(orderItemRepositoryProvider).forOrder(orderId);
  final payments = await ref
      .read(paymentRepositoryProvider)
      .watchForOrder(orderId)
      .first;
  final customer = order.customerId == null
      ? null
      : await ref.read(customerRepositoryProvider).getById(order.customerId!);
  final business = await ref.read(businessRepositoryProvider).local();
  final text = renderTemplate(
    t.body,
    factsFor(
      order: order,
      items: items,
      paidPaisa: paidAmount(payments),
      customerName: customer?.name,
      businessName: business?.name,
    ),
    language: t.language,
  );
  await ref
      .read(messageSenderProvider)
      .send(
        phone: customer?.phone,
        text: text,
        orderId: order.id,
        customerId: customer?.id,
        kind: t.kind,
      );
  return true;
}

/// "Ask customer" before there is an order (review screen, MSG-03).
Future<bool> askCustomerForDetails(
  WidgetRef ref, {
  required String? phone,
  String? customerName,
  String? customerId,
}) async {
  final t = pickTemplate(
    await ref.read(messageTemplateRepositoryProvider).watchAllSorted().first,
    TemplateKind.askMissingInfo,
    ref.read(messageLanguageProvider),
  );
  if (t == null) return false;
  final business = await ref.read(businessRepositoryProvider).local();
  await ref
      .read(messageSenderProvider)
      .send(
        phone: phone,
        text: renderTemplate(
          t.body,
          customerFacts(
            customerName: customerName,
            businessName: business?.name,
          ),
          language: t.language,
        ),
        customerId: customerId,
        kind: t.kind,
      );
  return true;
}
