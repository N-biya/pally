import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/catalog.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/utils/money_input.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/features/catalog/data/product_repository.dart';
import 'package:parchi/features/onboarding/data/starter_products.dart';
import 'package:parchi/features/onboarding/presentation/widgets/onboarding_scaffold.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:uuid/uuid.dart';

/// Business type of the current business (defaults to "other").
final _businessTypeProvider = FutureProvider<BusinessType>((ref) async {
  final id = ref.watch(currentBusinessIdProvider);
  final business = id == null
      ? null
      : await ref.watch(businessRepositoryProvider).local();
  return business?.type ?? BusinessType.other;
});

/// Onboarding step 2 (ONB-02): type-specific chips; tapping one asks for a
/// price (pre-filled) and adds the product. Skippable.
class StarterProductsScreen extends ConsumerStatefulWidget {
  const StarterProductsScreen({super.key});

  @override
  ConsumerState<StarterProductsScreen> createState() =>
      _StarterProductsScreenState();
}

class _StarterProductsScreenState extends ConsumerState<StarterProductsScreen> {
  /// Suggestion name → added price (paisa).
  final _added = <String, int>{};

  Future<void> _add(StarterProduct s) async {
    final urdu = Localizations.localeOf(context).languageCode == 'ur';
    final price = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PriceSheet(
        name: urdu ? s.ur : s.en,
        initialPaisa: _added[s.en] ?? s.pricePaisa,
      ),
    );
    if (price == null || !mounted) return;
    final repo = ref.read(productRepositoryProvider);
    final now = DateTime.now().toUtc();
    await repo.upsert(
      Product(
        id: const Uuid().v7(),
        businessId: repo.businessId,
        name: s.en,
        nameUr: s.ur,
        unit: s.unit,
        unitLabel: s.unitLabel,
        basePricePaisa: price,
        sortOrder: await repo.nextSortOrder(),
        createdAt: now,
        updatedAt: now,
      ),
    );
    setState(() => _added[s.en] = price);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final urdu = Localizations.localeOf(context).languageCode == 'ur';
    final type = ref.watch(_businessTypeProvider).value ?? BusinessType.other;
    final suggestions = starterProducts[type]!;
    void next() => context.go(Routes.onboardingLook);

    return OnboardingScaffold(
      step: 2,
      title: l10n.onbProductsTitle,
      bottom: Row(
        children: [
          Expanded(
            child: ParchiButton(
              label: l10n.onbSkip,
              variant: ParchiButtonVariant.text,
              onPressed: next,
            ),
          ),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: ParchiButton(label: l10n.onbNext, onPressed: next),
          ),
        ],
      ),
      body: [
        Text(l10n.onbProductsBody, style: context.type.bodyL),
        const SizedBox(height: AppSpace.s16),
        Wrap(
          spacing: AppSpace.s8,
          runSpacing: AppSpace.s8,
          children: [
            for (final s in suggestions)
              _SuggestionChip(
                label: urdu ? s.ur : s.en,
                addedPrice: _added[s.en],
                onTap: () => unawaited(_add(s)),
              ),
          ],
        ),
      ],
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({
    required this.label,
    required this.addedPrice,
    required this.onTap,
  });

  final String label;
  final int? addedPrice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final added = addedPrice != null;
    return Semantics(
      button: true,
      selected: added,
      child: Material(
        color: added ? t.successSoft : t.paperRaised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.chip),
          side: BorderSide(color: added ? t.success : t.rule),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.chip),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpace.s12,
                vertical: AppSpace.s8,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    added
                        ? PhosphorIconsRegular.check
                        : PhosphorIconsRegular.plus,
                    size: 16,
                    color: added ? t.success : t.inkMuted,
                  ),
                  const SizedBox(width: AppSpace.s4),
                  Flexible(
                    child: Text(
                      label,
                      style: context.type.bodyM.copyWith(color: t.ink),
                    ),
                  ),
                  if (added) ...[
                    const SizedBox(width: AppSpace.s8),
                    Text(
                      formatMoney(addedPrice!),
                      textDirection: TextDirection.ltr,
                      style: context.type.numS.copyWith(color: t.success),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PriceSheet extends StatefulWidget {
  const _PriceSheet({required this.name, required this.initialPaisa});

  final String name;
  final int initialPaisa;

  @override
  State<_PriceSheet> createState() => _PriceSheetState();
}

class _PriceSheetState extends State<_PriceSheet> {
  late final _price = TextEditingController(
    text: moneyInputText(widget.initialPaisa),
  );
  String? _error;

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  void _save() {
    final paisa = parseMoneyInput(_price.text);
    if (paisa == null) {
      setState(() => _error = context.l10n.moneyInvalid);
      return;
    }
    Navigator.of(context).pop(paisa);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: AppSpace.screen,
        end: AppSpace.screen,
        top: AppSpace.s24,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpace.s16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.name, style: context.type.titleM),
          const SizedBox(height: AppSpace.s16),
          ParchiInput(
            label: l10n.onbPrice,
            prefixText: 'Rs',
            controller: _price,
            error: _error,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            forceLtr: true,
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: AppSpace.s16),
          ParchiButton(label: l10n.onbAdd, expand: true, onPressed: _save),
        ],
      ),
    );
  }
}
