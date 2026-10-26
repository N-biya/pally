import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/db/mappers/business_mappers.dart';
import 'package:parchi/core/models/business.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/router/start_redirect.dart';
import 'package:parchi/features/tutorial/tutorial_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// True from business creation until the last onboarding step, so a token
/// refresh mid-flow doesn't treat the user as "ready" and skip steps 2–4.
class OnboardingInProgress extends Notifier<bool> {
  @override
  bool build() => false;

  void begin() => state = true;
  void end() => state = false;
}

final onboardingInProgressProvider =
    NotifierProvider<OnboardingInProgress, bool>(OnboardingInProgress.new);

enum OnboardingFailure { offline, invalid, unknown }

class OnboardingException implements Exception {
  const OnboardingException(this.failure);
  final OnboardingFailure failure;
}

/// Calls the `create_business` RPC (BE-04). Signature matches the SQL.
typedef CreateBusinessRpc =
    Future<Map<String, Object?>> Function(Map<String, Object?> params);

class OnboardingService {
  OnboardingService(this._ref, {CreateBusinessRpc? rpc})
    : _rpc =
          rpc ??
          ((params) async =>
              (await Supabase.instance.client.rpc<dynamic>(
                    'create_business',
                    params: params,
                  ))
                  as Map<String, Object?>);

  final Ref _ref;
  final CreateBusinessRpc _rpc;

  /// Step 1 (ONB-01). Online only: the server creates the business and its
  /// templates atomically. The result is cached locally and becomes the
  /// app-wide current business.
  Future<Business> createBusiness({
    required String name,
    required BusinessType type,
    String? ownerName,
    String? whatsappPhone,
  }) async {
    final Business business;
    try {
      final json = await _rpc({
        'p_id': const Uuid().v7(),
        'p_name': name.trim(),
        'p_type': type.dbValue,
        'p_owner_name': ownerName,
        'p_whatsapp_phone': whatsappPhone,
      });
      business = businessFromWire(json);
    } on PostgrestException catch (e) {
      // Already onboarded elsewhere (e.g. another phone): use that one.
      if (e.code == '23505') return _existing();
      throw OnboardingException(
        e.code == '22023'
            ? OnboardingFailure.invalid
            : OnboardingFailure.unknown,
      );
    } on SocketException {
      throw const OnboardingException(OnboardingFailure.offline);
    } on TimeoutException {
      throw const OnboardingException(OnboardingFailure.offline);
    } on AuthRetryableFetchException {
      throw const OnboardingException(OnboardingFailure.offline);
    }
    await _ref.read(businessRepositoryProvider).saveFromServer(business);
    _activate(business);
    return business;
  }

  Future<Business> _existing() async {
    final business = await _ref.read(businessRepositoryProvider).resolve();
    if (business == null) {
      throw const OnboardingException(OnboardingFailure.unknown);
    }
    _activate(business);
    return business;
  }

  void _activate(Business business) {
    _ref.read(onboardingInProgressProvider.notifier).begin();
    _ref.read(currentBusinessIdProvider.notifier).set(business.id);
  }

  /// Last step (ONB-03): leave onboarding for the app.
  void finish() {
    // The first-run tour opens on Today (tutorial_screen.dart).
    try {
      unawaited(
        _ref.read(sharedPreferencesProvider).setBool(tutorialPendingKey, true),
      );
    } on Object {
      // No prefs in some tests.
    }
    _ref.read(onboardingInProgressProvider.notifier).end();
    _ref.read(appStartProvider.notifier).set(AppStart.ready);
  }
}

final onboardingServiceProvider = Provider<OnboardingService>(
  OnboardingService.new,
);
