import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/domain/pricing.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/catalog.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/utils/money_input.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/core/widgets/quantity_stepper.dart';
import 'package:parchi/features/catalog/application/catalog_list.dart';
import 'package:parchi/features/catalog/application/product_form.dart';
import 'package:parchi/features/orders/application/order_form.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Products that can be ordered: active, with only active variants.
final orderableCatalogProvider = Provider<List<CatalogEntry>>(
  (ref) => [
    for (final CatalogEntry e
        in ref.watch(catalogEntriesProvider).value ?? const [])
      if (e.product.isActive)
        (
          product: e.product,
          variants: [
            for (final v in e.variants)
              if (v.isActive) v,
          ],
          minPaisa: e.minPaisa,
          maxPaisa: e.maxPaisa,
        ),
  ],
);

/// Catalog sheet (ORD-02, FE §5.10): search → pick a product → variant,
/// quantity, note. Or a custom free-text item with its own price.
/// [initial] edits an existing line.
class ItemPickerSheet extends ConsumerStatefulWidget {
  const ItemPickerSheet({super.key, this.initial, this.prefill});

  /// The line being edited.
  final OrderLine? initial;

  /// Values to start a new line from (e.g. an AI item kept as custom).
  final OrderLine? prefill;

  static Future<OrderLine?> show(
    BuildContext context, {
    OrderLine? initial,
    OrderLine? prefill,
  }) => showModalBottomSheet<OrderLine>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => ItemPickerSheet(initial: initial, prefill: prefill),
  );

  @override
  ConsumerState<ItemPickerSheet> createState() => _ItemPickerSheetState();
}

class _ItemPickerSheetState extends ConsumerState<ItemPickerSheet> {
  OrderLine? get _start => widget.initial ?? widget.prefill;

  String _query = '';
  CatalogEntry? _entry;
  ProductVariant? _variant;
  late bool _custom = _start?.isCustom ?? false;
  late double _qty = _start?.quantity ?? 1;
  late final _note = TextEditingController(text: _start?.note);
  late final _name = TextEditingController(text: _start?.name);
  late final _price = TextEditingController(
    text: _start == null || _start!.unitPricePaisa == 0
        ? ''
        : moneyInputText(_start!.unitPricePaisa),
  );
  String? _nameError;
  String? _priceError;
  bool _resolvedInitial = false;

  @override
  void dispose() {
    _note.dispose();
    _name.dispose();
    _price.dispose();
    super.dispose();
  }

  void _resolveInitial(List<CatalogEntry> entries) {
    if (_resolvedInitial) return;
    _resolvedInitial = true;
    final i = _start;
    if (i == null || i.isCustom) return;
    _entry = entries.where((e) => e.product.id == i.productId).firstOrNull;
    _variant = _entry?.variants.where((v) => v.id == i.variantId).firstOrNull;
    // The product was removed from the menu: edit it as a custom line.
    if (_entry == null) _custom = true;
  }

  void _choose(CatalogEntry e) => setState(() {
    _entry = e;
    _variant = e.variants.firstOrNull;
    _qty = 1;
  });

  void _submit() {
    final note = _note.text.trim().isEmpty ? null : _note.text.trim();
    if (_custom) {
      final price = parseMoneyInput(_price.text);
      setState(() {
        _nameError = _name.text.trim().isEmpty
            ? context.l10n.errNameRequired
            : null;
        _priceError = price == null ? context.l10n.moneyInvalid : null;
      });
      if (_nameError != null || _priceError != null) return;
      Navigator.of(context).pop(
        OrderLine(
          id: widget.initial?.id,
          name: _name.text.trim(),
          quantity: _qty,
          unitPricePaisa: price!,
          note: note,
        ),
      );
      return;
    }
    final p = _entry!.product;
    Navigator.of(context).pop(
      OrderLine(
        id: widget.initial?.id,
        productId: p.id,
        variantId: _variant?.id,
        name: p.name,
        variantName: _variant?.name,
        quantity: _qty,
        unitPricePaisa: _variant?.pricePaisa ?? p.basePricePaisa,
        note: note,
        step: p.unit == ProductUnit.kg || p.unit == ProductUnit.lb ? 0.5 : 1,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(orderableCatalogProvider);
    _resolveInitial(entries);
    final l10n = context.l10n;
    final editing = _custom || _entry != null;
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: AppSpace.screen,
        end: AppSpace.screen,
        top: AppSpace.s16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpace.s16,
      ),
      child: editing
          ? SingleChildScrollView(child: _details(context))
          : SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.75,
              child: _search(context, entries, l10n),
            ),
    );
  }

  Widget _search(
    BuildContext context,
    List<CatalogEntry> entries,
    AppLocalizations l10n,
  ) {
    final matches = [
      for (final e in entries)
        if (matchesCatalogQuery(e.product, _query)) e,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ParchiInput(
          label: l10n.itemPickerSearch,
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: AppSpace.s8),
        Expanded(
          child: matches.isEmpty
              ? Center(child: Text(l10n.itemPickerEmpty))
              : ListView(
                  children: [
                    for (final e in matches)
                      ListTile(
                        contentPadding: EdgeInsetsDirectional.zero,
                        title: Text(e.product.name),
                        subtitle: e.product.nameUr == null
                            ? null
                            : Text(e.product.nameUr!),
                        trailing: MoneyText(e.minPaisa),
                        onTap: () => _choose(e),
                      ),
                  ],
                ),
        ),
        ParchiButton(
          label: l10n.itemCustom,
          variant: ParchiButtonVariant.secondary,
          icon: const Icon(PhosphorIconsRegular.pencilSimple),
          expand: true,
          onPressed: () => setState(() {
            _custom = true;
            _name.text = _query.trim();
          }),
        ),
      ],
    );
  }

  Widget _details(BuildContext context) {
    final l10n = context.l10n;
    final p = _entry?.product;
    final fractional = p?.unit == ProductUnit.kg || p?.unit == ProductUnit.lb;
    final unitPrice = _custom
        ? (parseMoneyInput(_price.text) ?? 0)
        : (_variant?.pricePaisa ?? p!.basePricePaisa);
    const gap = SizedBox(height: AppSpace.s16);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_custom) ...[
          ParchiInput(
            label: l10n.itemCustomName,
            controller: _name,
            error: _nameError,
          ),
          gap,
          ParchiInput(
            label: l10n.itemPrice,
            controller: _price,
            error: _priceError,
            prefixText: 'Rs',
            forceLtr: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
          ),
        ] else ...[
          Text(p!.name, style: context.type.titleM),
          if (_entry!.variants.isNotEmpty) ...[
            gap,
            Text(l10n.itemVariant, style: context.type.label),
            const SizedBox(height: AppSpace.s8),
            Wrap(
              spacing: AppSpace.s8,
              runSpacing: AppSpace.s8,
              children: [
                for (final v in _entry!.variants)
                  ChoiceChip(
                    label: Text('${v.name} · ${formatMoney(v.pricePaisa)}'),
                    selected: _variant?.id == v.id,
                    onSelected: (_) => setState(() => _variant = v),
                  ),
              ],
            ),
          ],
        ],
        gap,
        Row(
          children: [
            Expanded(child: Text(l10n.itemQuantity, style: context.type.label)),
            QuantityStepper(
              value: _qty,
              step: fractional ? 0.5 : 1,
              min: fractional ? 0.5 : 1,
              decimals: fractional ? 1 : 0,
              unit: p == null || p.unit == ProductUnit.piece
                  ? null
                  : (p.unitLabel ?? p.unit.label(l10n)),
              onChanged: (q) => setState(() => _qty = q),
            ),
          ],
        ),
        gap,
        ParchiInput(
          label: l10n.itemNote,
          hint: l10n.itemNoteHint,
          controller: _note,
        ),
        gap,
        ParchiButton(
          label:
              '${widget.initial == null ? l10n.itemAddToOrder : l10n.itemUpdate}'
              ' · ${formatMoney(lineTotal(quantity: _qty, unitPricePaisa: unitPrice))}',
          expand: true,
          onPressed: _submit,
        ),
      ],
    );
  }
}
