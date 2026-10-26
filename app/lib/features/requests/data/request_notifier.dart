import 'package:parchi/core/notifications/notifications.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Notifies about order requests newer than the last one seen (WEB-06):
/// "New order request #12 · 3 items" (no names or phones, SEC §11.8).
/// Runs in the background sync task; quiet when offline.
Future<void> notifyNewRequests(
  SupabaseClient client,
  SharedPreferences prefs, {
  AppNotifications? notifications,
}) async {
  const key = 'requests.lastNotified';
  final last = prefs.getInt(key) ?? 0;
  final List<dynamic> rows;
  try {
    rows = await client
        .from('order_requests')
        .select('request_number, priced')
        .eq('status', 'new')
        .gt('request_number', last)
        .order('request_number');
  } on Exception {
    return;
  }
  if (rows.isEmpty) return;
  final newest = rows.last as Map<String, dynamic>;
  final number = newest['request_number'] as int;
  final items =
      ((newest['priced'] as Map<String, dynamic>)['lines'] as List).length;
  final l10n = l10nFromPrefs(prefs);
  await (notifications ?? AppNotifications()).show(
    id: NotifyIds.requestBase + number,
    channel: NotifyChannel.orderReminders,
    l10n: l10n,
    title: rows.length == 1
        ? l10n.notifyRequestTitle(number)
        : l10n.notifyRequestsTitle(rows.length),
    body: l10n.notifyRequestBody(items),
    route: Routes.requests,
  );
  await prefs.setInt(key, number);
}
