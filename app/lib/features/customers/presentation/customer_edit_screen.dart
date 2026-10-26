import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/utils/contact_picker.dart';
import 'package:parchi/core/utils/phone.dart';
import 'package:parchi/core/widgets/confirm_destructive_sheet.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/features/customers/application/customer_detail.dart';
import 'package:parchi/features/requests/data/order_requests.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:uuid/uuid.dart';

/// `/customers/:id/edit` (CUS-04); `new` creates a customer. A phone that
/// belongs to someone else offers to open that customer instead.
class CustomerEditScreen extends ConsumerWidget {
  const CustomerEditScreen({required this.customerId, super.key});

  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (customerId == Routes.newId) return const _Form(existing: null);
    return switch (ref.watch(customerProvider(customerId))) {
      AsyncData(:final value) => _Form(existing: value),
      AsyncError() => Scaffold(
        body: Center(child: Text(context.l10n.authErrUnknown)),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.existing});
  final Customer? existing;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _phone = TextEditingController(
    text: widget.existing?.phone == null
        ? ''
        : Phone.localDigits(widget.existing!.phone!),
  );
  late final _notes = TextEditingController(text: widget.existing?.notes);
  String? _nameError;
  String? _phoneError;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final rawPhone = _phone.text.trim();
    final phone = rawPhone.isEmpty ? null : Phone.normalize(rawPhone);
    setState(() {
      _nameError = _name.text.trim().isEmpty ? l10n.errNameRequired : null;
      _phoneError = rawPhone.isNotEmpty && phone == null
          ? l10n.onbPhoneInvalid
          : null;
    });
    if (_nameError != null || _phoneError != null) return;

    setState(() => _saving = true);
    try {
      final repo = ref.read(customerRepositoryProvider);
      final now = DateTime.now().toUtc();
      final base =
          widget.existing ??
          Customer(
            id: const Uuid().v7(),
            businessId: repo.businessId,
            name: '',
            createdAt: now,
            updatedAt: now,
          );
      final saved = await repo.upsert(
        base.copyWith(
          name: _name.text,
          phone: phone,
          notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        ),
      );
      if (!mounted) return;
      if (widget.existing == null) {
        context.pushReplacement(Routes.customer(saved.id));
      } else {
        context.pop();
      }
    } on PhoneTakenException catch (e) {
      if (!mounted) return;
      // Stop the spinner before asking; the save didn't happen.
      setState(() => _saving = false);
      await _offerExisting(e.existing);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _offerExisting(Customer other) async {
    final l10n = context.l10n;
    final open = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.phoneTakenTitle(other.name)),
        content: Text(l10n.phoneTakenBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(l10n.openExisting(other.name)),
          ),
        ],
      ),
    );
    if ((open ?? false) && mounted) {
      context.pushReplacement(Routes.customer(other.id));
    }
  }

  Future<void> _pickContact() async {
    final picked = await ref.read(contactPickerProvider)();
    if (picked == null || !mounted) return;
    setState(() {
      if (picked.name.isNotEmpty) _name.text = picked.name;
      if (picked.phone != null) {
        _phone.text = Phone.localDigits(picked.phone!);
        _phoneError = null;
      } else {
        _phoneError = context.l10n.contactNoNumber;
      }
    });
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final ok = await ConfirmDestructiveSheet.show(
      context,
      title: l10n.customerDeleteTitle,
      message: l10n.customerDeleteBody,
    );
    if (!ok) return;
    final phone = widget.existing!.phone;
    await ref.read(customerRepositoryProvider).softDelete(widget.existing!.id);
    // WEB-08: their order-page requests go too (best effort when offline).
    if (phone != null) {
      unawaited(
        ref
            .read(orderRequestsApiProvider)
            .deleteForPhone(phone)
            .catchError((_) {}),
      );
    }
    if (mounted) context.go(Routes.customers);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isNew = widget.existing == null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isNew ? l10n.customerNew : l10n.customerEdit),
        actions: [
          if (!isNew)
            IconButton(
              tooltip: l10n.customerDelete,
              icon: const Icon(PhosphorIconsRegular.trash),
              onPressed: () => unawaited(_delete()),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpace.screen),
          child: ParchiButton(
            label: l10n.save,
            expand: true,
            loading: _saving,
            onPressed: () => unawaited(_save()),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ParchiButton(
              label: l10n.pickFromContacts,
              variant: ParchiButtonVariant.secondary,
              icon: const Icon(PhosphorIconsRegular.addressBook),
              onPressed: () => unawaited(_pickContact()),
            ),
          ),
          const SizedBox(height: AppSpace.s16),
          ParchiInput(
            label: l10n.customerName,
            controller: _name,
            error: _nameError,
          ),
          const SizedBox(height: AppSpace.s16),
          ParchiInput(
            label: l10n.customerPhone,
            controller: _phone,
            error: _phoneError,
            prefixText: '+92',
            forceLtr: true,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: AppSpace.s16),
          ParchiInput(
            label: l10n.customerNotes,
            hint: l10n.customerNotesHint,
            controller: _notes,
            maxLines: 3,
          ),
        ],
      ),
    );
  }
}
