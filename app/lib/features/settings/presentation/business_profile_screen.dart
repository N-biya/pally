import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/business.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/utils/money_input.dart';
import 'package:parchi/core/utils/phone.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';
import 'package:parchi/features/settings/presentation/widgets/time_windows_editor.dart';

/// `/settings/business` (SET-01, PRD SET-4): name, owner, WhatsApp number,
/// default delivery charge and delivery time-slot presets.
class BusinessProfileScreen extends ConsumerWidget {
  const BusinessProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = ref.watch(currentBusinessProvider).value;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.settingsProfile)),
      body: business == null
          ? const SizedBox.shrink()
          : _ProfileForm(business: business),
    );
  }
}

class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({required this.business});

  final Business business;

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  late final Business _b = widget.business;
  late final _name = TextEditingController(text: _b.name);
  late final _owner = TextEditingController(text: _b.ownerName);
  late final _phone = TextEditingController(
    text: _b.whatsappPhone == null ? '' : Phone.localDigits(_b.whatsappPhone!),
  );
  late final _charge = TextEditingController(
    text: moneyInputText(_b.defaultDeliveryChargePaisa),
  );
  late final List<WindowDraft> _windows = [
    for (final w in timeWindowPresets(_b)) WindowDraft(w.start, w.end, w.label),
  ];
  String? _nameError;
  String? _phoneError;
  String? _chargeError;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _owner, _phone, _charge]) {
      c.dispose();
    }
    for (final w in _windows) {
      w.label.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final phone = _phone.text.trim().isEmpty
        ? null
        : Phone.normalize(_phone.text);
    final charge = _charge.text.trim().isEmpty
        ? 0
        : parseMoneyInput(_charge.text);
    setState(() {
      _nameError = _name.text.trim().isEmpty ? l10n.onbNameRequired : null;
      _phoneError = _phone.text.trim().isNotEmpty && phone == null
          ? l10n.onbPhoneInvalid
          : null;
      _chargeError = charge == null ? l10n.moneyInvalid : null;
    });
    if (_nameError != null ||
        _phoneError != null ||
        _chargeError != null ||
        _windows.any((w) => !w.valid)) {
      return;
    }
    setState(() => _busy = true);
    final owner = _owner.text.trim();
    // Re-read so a language change made meanwhile isn't overwritten.
    final latest =
        await ref.read(businessRepositoryProvider).local() ?? widget.business;
    await ref
        .read(businessRepositoryProvider)
        .update(
          latest.copyWith(
            name: _name.text.trim(),
            ownerName: owner.isEmpty ? null : owner,
            whatsappPhone: phone,
            defaultDeliveryChargePaisa: charge!,
            settings: {
              ...latest.settings,
              'timeWindows': [for (final w in _windows) w.toSetting()],
            },
          ),
        );
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.settingsSaved)));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.all(AppSpace.screen),
      children: [
        ParchiInput(
          label: l10n.onbBusinessName,
          controller: _name,
          error: _nameError,
        ),
        const SizedBox(height: AppSpace.s16),
        ParchiInput(label: l10n.onbOwnerName, controller: _owner),
        const SizedBox(height: AppSpace.s16),
        ParchiInput(
          label: l10n.onbWhatsApp,
          prefixText: '+92',
          controller: _phone,
          error: _phoneError,
          keyboardType: TextInputType.phone,
          forceLtr: true,
        ),
        const SizedBox(height: AppSpace.s16),
        ParchiInput(
          label: l10n.settingsDeliveryCharge,
          prefixText: 'Rs',
          controller: _charge,
          error: _chargeError,
          keyboardType: TextInputType.number,
          forceLtr: true,
        ),
        const SizedBox(height: AppSpace.s24),
        SectionHeader(l10n.settingsTimeWindows),
        const SizedBox(height: AppSpace.s8),
        TimeWindowsEditor(
          windows: _windows,
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: AppSpace.s24),
        ParchiButton(
          label: l10n.save,
          loading: _busy,
          expand: true,
          onPressed: _busy ? null : _save,
        ),
      ],
    );
  }
}
