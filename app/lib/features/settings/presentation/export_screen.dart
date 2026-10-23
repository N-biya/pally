import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/features/settings/data/csv_export.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/settings/export` (SET-06, PRD SET-7): what's in the export, and one
/// button that builds the zip and opens the share sheet.
class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key});

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  bool _busy = false;

  Future<void> _export() async {
    final businessId = ref.read(currentBusinessIdProvider);
    if (businessId == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.l10n.exportFailed;
    setState(() => _busy = true);
    try {
      final path = await ref.read(csvExporterProvider).writeZip(businessId);
      await ref.read(zipSharerProvider)(path);
    } on Object {
      // Never log details: the error may quote customer data or paths.
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    Widget file(String name, String about) => ListTile(
      contentPadding: EdgeInsetsDirectional.zero,
      leading: Icon(PhosphorIconsRegular.fileCsv, color: t.brand),
      title: Text(name, style: context.type.label),
      subtitle: Text(about),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsExport)),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        children: [
          Text(l10n.exportIntro, style: context.type.bodyL),
          const SizedBox(height: AppSpace.s16),
          file('orders.csv', l10n.exportOrders),
          file('order_items.csv', l10n.exportItems),
          file('customers.csv', l10n.exportCustomers),
          file('payments.csv', l10n.exportPayments),
          const SizedBox(height: AppSpace.s8),
          Text(
            l10n.exportPrivacyNote,
            style: context.type.bodyM.copyWith(color: t.inkMuted),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpace.screen),
          child: ParchiButton(
            label: l10n.exportShare,
            icon: const Icon(PhosphorIconsRegular.shareNetwork),
            loading: _busy,
            expand: true,
            onPressed: () => unawaited(_export()),
          ),
        ),
      ),
    );
  }
}
