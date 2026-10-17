import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The signed-in seller's business id; null until auth + onboarding
/// (AUTH-04 / ONB tickets set it). Repositories are scoped to it.
class CurrentBusiness extends Notifier<String?> {
  @override
  String? build() => null;

  // ignore: use_setters_to_change_properties — mirrors the auth API.
  void set(String? businessId) => state = businessId;
}

final currentBusinessIdProvider = NotifierProvider<CurrentBusiness, String?>(
  CurrentBusiness.new,
);

/// Like [currentBusinessIdProvider] but throws when no business is active:
/// for providers that only exist inside the signed-in app.
String requireBusinessId(Ref ref) =>
    ref.watch(currentBusinessIdProvider) ??
    (throw StateError('No active business'));
