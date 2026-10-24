import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Base URL of the customer order page (WEB-03, Cloudflare Pages); set with
/// `--dart-define=ORDER_PAGE_URL=…` once the site is deployed.
const orderPageBaseUrl = String.fromEnvironment(
  'ORDER_PAGE_URL',
  defaultValue: 'https://pally-order.pages.dev',
);

String orderPageUrl(String slug) => '$orderPageBaseUrl/$slug';

/// Why [slug] can't be used, by format alone (the server also checks
/// reserved words and availability): `invalid` or null.
String? slugFormatProblem(String slug) =>
    RegExp(r'^[a-z0-9](?:[a-z0-9-]{1,30}[a-z0-9])$').hasMatch(slug) &&
        !slug.contains('--')
    ? null
    : 'invalid';

/// Turns a business name into a slug suggestion: "Bia's Bakes" → "bias-bakes".
String suggestSlug(String name) {
  final s = name
      .toLowerCase()
      .replaceAll(RegExp('[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return s.length > 32 ? s.substring(0, 32).replaceAll(RegExp(r'-+$'), '') : s;
}

/// The slug RPCs (WEB-01). Both return null when fine, else a problem code:
/// `invalid`, `reserved`, `taken` or `rate_limited`.
class OrderPageService {
  OrderPageService(this._client);

  final SupabaseClient _client;

  Future<String?> check(String slug) async =>
      await _client.rpc<String?>('check_public_slug', params: {'s': slug});

  Future<String?> save(String? slug) async =>
      await _client.rpc<String?>('set_public_slug', params: {'s': slug});
}

final orderPageServiceProvider = Provider<OrderPageService>(
  (ref) => OrderPageService(Supabase.instance.client),
);
