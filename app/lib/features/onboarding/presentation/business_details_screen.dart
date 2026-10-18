import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/utils/phone.dart';
import 'package:parchi/core/widgets/app_illustration.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/features/onboarding/application/onboarding.dart';
import 'package:parchi/features/onboarding/presentation/widgets/onboarding_scaffold.dart';

extension BusinessTypeLabel on BusinessType {
  String label(AppLocalizations l10n) => switch (this) {
    BusinessType.bakery => l10n.typeBakery,
    BusinessType.food => l10n.typeFood,
    BusinessType.clothing => l10n.typeClothing,
    BusinessType.crafts => l10n.typeCrafts,
    BusinessType.other => l10n.typeOther,
  };

  Illustration get illustration => switch (this) {
    BusinessType.bakery => Illustration.businessBakery,
    BusinessType.food => Illustration.businessCatering,
    BusinessType.clothing => Illustration.businessClothing,
    BusinessType.crafts => Illustration.businessCrafts,
    BusinessType.other => Illustration.businessOther,
  };
}

/// Onboarding step 1 (ONB-01, FE §5.3): name, type, owner, WhatsApp.
class BusinessDetailsScreen extends ConsumerStatefulWidget {
  const BusinessDetailsScreen({super.key});

  @override
  ConsumerState<BusinessDetailsScreen> createState() =>
      _BusinessDetailsScreenState();
}

class _BusinessDetailsScreenState extends ConsumerState<BusinessDetailsScreen> {
  final _name = TextEditingController();
  final _owner = TextEditingController();
  final _phone = TextEditingController();
  BusinessType? _type;
  String? _nameError;
  String? _typeError;
  String? _phoneError;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _owner.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    final l10n = context.l10n;
    final phone = _phone.text.trim().isEmpty
        ? null
        : Phone.normalize(_phone.text);
    setState(() {
      _nameError = _name.text.trim().isEmpty ? l10n.onbNameRequired : null;
      _typeError = _type == null ? l10n.onbTypeRequired : null;
      _phoneError = _phone.text.trim().isNotEmpty && phone == null
          ? l10n.onbPhoneInvalid
          : null;
    });
    if (_nameError != null || _typeError != null || _phoneError != null) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(onboardingServiceProvider)
          .createBusiness(
            name: _name.text,
            type: _type!,
            ownerName: _owner.text.trim().isEmpty ? null : _owner.text.trim(),
            whatsappPhone: phone,
          );
      if (mounted) context.go(Routes.onboardingProducts);
    } on OnboardingException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.failure == OnboardingFailure.offline
                ? l10n.onbOffline
                : l10n.authErrUnknown,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return OnboardingScaffold(
      step: 1,
      title: l10n.onbBusinessTitle,
      bottom: ParchiButton(
        label: l10n.onbNext,
        expand: true,
        loading: _busy,
        onPressed: () => unawaited(_next()),
      ),
      body: [
        ParchiInput(
          label: l10n.onbBusinessName,
          hint: l10n.onbBusinessNameHint,
          controller: _name,
          error: _nameError,
        ),
        const SizedBox(height: AppSpace.s24),
        Text(l10n.onbBusinessType, style: context.type.label),
        const SizedBox(height: AppSpace.s8),
        _TypeTiles(
          selected: _type,
          onSelected: (t) => setState(() {
            _type = t;
            _typeError = null;
          }),
        ),
        if (_typeError != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSpace.s4),
            child: Text(
              _typeError!,
              style: context.type.caption.copyWith(
                color: context.tokens.danger,
              ),
            ),
          ),
        const SizedBox(height: AppSpace.s24),
        ParchiInput(
          label: l10n.onbOwnerName,
          hint: l10n.onbOwnerNameHint,
          controller: _owner,
        ),
        const SizedBox(height: AppSpace.s16),
        ParchiInput(
          label: l10n.onbWhatsApp,
          helper: l10n.onbWhatsAppHelper,
          prefixText: '+92',
          controller: _phone,
          error: _phoneError,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          forceLtr: true,
          autofillHints: const [AutofillHints.telephoneNumberNational],
        ),
      ],
    );
  }
}

class _TypeTiles extends StatelessWidget {
  const _TypeTiles({required this.selected, required this.onSelected});

  final BusinessType? selected;
  final ValueChanged<BusinessType> onSelected;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Wrap(
      spacing: AppSpace.s8,
      runSpacing: AppSpace.s8,
      children: [
        for (final type in BusinessType.values)
          Semantics(
            selected: type == selected,
            button: true,
            child: Material(
              color: type == selected ? t.paperSunken : t.paperRaised,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.slip),
                side: BorderSide(
                  color: type == selected ? t.brand : t.rule,
                  width: type == selected ? 2 : 1,
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.slip),
                onTap: () => onSelected(type),
                child: SizedBox(
                  width: 104,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.all(AppSpace.s8),
                    child: Column(
                      children: [
                        AppIllustration(type.illustration, size: 64),
                        const SizedBox(height: AppSpace.s4),
                        Text(
                          type.label(context.l10n),
                          textAlign: TextAlign.center,
                          style: context.type.caption.copyWith(color: t.ink),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
