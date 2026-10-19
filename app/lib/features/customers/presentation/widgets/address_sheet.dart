import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:uuid/uuid.dart';

/// Add/edit an address (CUS-04). [existing] null = new address.
class AddressSheet extends ConsumerStatefulWidget {
  const AddressSheet({required this.customerId, super.key, this.existing});

  final String customerId;
  final CustomerAddress? existing;

  static Future<void> show(
    BuildContext context, {
    required String customerId,
    CustomerAddress? existing,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => AddressSheet(customerId: customerId, existing: existing),
  );

  @override
  ConsumerState<AddressSheet> createState() => _AddressSheetState();
}

class _AddressSheetState extends ConsumerState<AddressSheet> {
  late final _label = TextEditingController(text: widget.existing?.label);
  late final _text = TextEditingController(text: widget.existing?.addressText);
  late final _area = TextEditingController(text: widget.existing?.area);
  late final _maps = TextEditingController(text: widget.existing?.mapsUrl);
  late bool _default = widget.existing?.isDefault ?? false;
  String? _textError;

  @override
  void dispose() {
    for (final c in [_label, _text, _area, _maps]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _opt(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (_text.text.trim().isEmpty) {
      setState(() => _textError = context.l10n.addressRequired);
      return;
    }
    final repo = ref.read(customerAddressRepositoryProvider);
    final now = DateTime.now().toUtc();
    final base =
        widget.existing ??
        CustomerAddress(
          id: const Uuid().v7(),
          businessId: repo.businessId,
          customerId: widget.customerId,
          addressText: '',
          createdAt: now,
          updatedAt: now,
        );
    await repo.upsert(
      base.copyWith(
        label: _opt(_label),
        addressText: _text.text.trim(),
        area: _opt(_area),
        mapsUrl: _opt(_maps),
        isDefault: _default,
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    await ref
        .read(customerAddressRepositoryProvider)
        .softDelete(widget.existing!.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const gap = SizedBox(height: AppSpace.s12);
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: AppSpace.screen,
        end: AppSpace.screen,
        top: AppSpace.s24,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpace.s16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing == null ? l10n.addAddress : l10n.editAddress,
              style: context.type.titleM,
            ),
            gap,
            ParchiInput(
              label: l10n.addressLabel,
              hint: l10n.addressLabelHint,
              controller: _label,
            ),
            gap,
            ParchiInput(
              label: l10n.addressText,
              controller: _text,
              error: _textError,
              maxLines: 3,
            ),
            gap,
            ParchiInput(
              label: l10n.addressArea,
              hint: l10n.addressAreaHint,
              controller: _area,
            ),
            gap,
            ParchiInput(
              label: l10n.addressMapsUrl,
              controller: _maps,
              keyboardType: TextInputType.url,
              forceLtr: true,
            ),
            SwitchListTile(
              contentPadding: EdgeInsetsDirectional.zero,
              title: Text(l10n.addressDefault),
              value: _default,
              onChanged: (v) => setState(() => _default = v),
            ),
            ParchiButton(
              label: l10n.save,
              expand: true,
              onPressed: () => unawaited(_save()),
            ),
            if (widget.existing != null)
              ParchiButton(
                label: l10n.deleteAddress,
                variant: ParchiButtonVariant.text,
                expand: true,
                onPressed: () => unawaited(_delete()),
              ),
          ],
        ),
      ),
    );
  }
}
