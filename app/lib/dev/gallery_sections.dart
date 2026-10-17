import 'dart:async';

import 'package:flutter/material.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/app_illustration.dart';
import 'package:parchi/core/widgets/confirm_destructive_sheet.dart';
import 'package:parchi/core/widgets/directional_icon.dart';
import 'package:parchi/core/widgets/empty_state.dart';
import 'package:parchi/core/widgets/offline_banner.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/core/widgets/quantity_stepper.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/core/widgets/sync_dot.dart';
import 'package:parchi/core/widgets/whatsapp_button.dart';
import 'package:parchi/dev/gallery_order_sections.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Every core component in every state (debug only).
class GallerySections extends StatelessWidget {
  const GallerySections({required this.urdu, super.key});

  final bool urdu;

  static const ValueKey<String> listKey = ValueKey('gallery-list');

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: listKey,
      padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s56),
      children: [
        const GallerySection('Colour tokens', [_Swatches()]),
        const GallerySection('Typography', [_TypeScale()]),
        const GallerySection('Buttons', [_Buttons()]),
        const GallerySection('Inputs', [_Inputs()]),
        GallerySection('Headers, banners, sync', [
          SectionHeader('Due today', trailing: _seeAll()),
          const OfflineBanner(),
          const Wrap(
            children: [
              SyncDot(Synced()),
              SyncDot(Syncing()),
              SyncDot(SyncPending(3)),
              SyncDot(SyncFailed()),
            ],
          ),
          const DirectionalIcon(PhosphorIconsRegular.arrowRight),
        ]),
        const GallerySection('Quantity stepper', [_Steppers()]),
        ...orderSections(urdu: urdu),
        GallerySection('Empty state + illustrations', [
          EmptyState(
            illustration: const AppIllustration(Illustration.emptyOrders),
            headline: 'No orders yet',
            message: 'Share a WhatsApp order to Parchi to start.',
            action: ParchiButton(label: 'Paste order', onPressed: () {}),
          ),
          Wrap(
            spacing: AppSpace.s8,
            children: [
              for (final i in Illustration.values) AppIllustration(i, size: 72),
            ],
          ),
        ]),
        GallerySection('Destructive confirm', [
          Builder(
            builder: (context) => ParchiButton(
              label: 'Delete order…',
              variant: ParchiButtonVariant.secondary,
              onPressed: () => unawaited(
                ConfirmDestructiveSheet.show(
                  context,
                  title: 'Delete order #1024?',
                  message: 'This cannot be undone.',
                ),
              ),
            ),
          ),
        ]),
      ],
    );
  }

  Widget _seeAll() => ParchiButton(
    label: 'See all',
    variant: ParchiButtonVariant.text,
    onPressed: () {},
  );
}

/// A titled block of samples.
class GallerySection extends StatelessWidget {
  const GallerySection(this.title, this.children, {super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpace.screen,
        vertical: AppSpace.s12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: context.type.titleL),
          const SizedBox(height: AppSpace.s12),
          for (final c in children) ...[
            c,
            const SizedBox(height: AppSpace.s12),
          ],
        ],
      ),
    );
  }
}

class _Swatches extends StatelessWidget {
  const _Swatches();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Wrap(
      spacing: AppSpace.s8,
      runSpacing: AppSpace.s8,
      children: [
        for (final MapEntry(key: name, value: color) in t.colors.entries)
          SizedBox(
            width: 96,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 40,
                  decoration: BoxDecoration(
                    color: color,
                    border: Border.all(color: t.rule),
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                  ),
                ),
                Text(name, style: context.type.caption),
              ],
            ),
          ),
      ],
    );
  }
}

class _TypeScale extends StatelessWidget {
  const _TypeScale();

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final styles = {
      'displayL': type.displayL,
      'titleL': type.titleL,
      'titleM': type.titleM,
      'bodyL': type.bodyL,
      'bodyM': type.bodyM,
      'label': type.label,
      'caption': type.caption,
      'numL': type.numL,
      'numM': type.numM,
      'numS': type.numS,
      'stamp': type.stamp,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final MapEntry(key: name, value: style) in styles.entries)
          Text(
            name.startsWith('num') ? '$name 1,234.50' : '$name آرڈر Order',
            style: style,
          ),
      ],
    );
  }
}

class _Buttons extends StatelessWidget {
  const _Buttons();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final v in ParchiButtonVariant.values)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s8),
            child: Wrap(
              spacing: AppSpace.s8,
              runSpacing: AppSpace.s8,
              children: [
                ParchiButton(label: v.name, variant: v, onPressed: () {}),
                ParchiButton(
                  label: v.name,
                  variant: v,
                  loading: true,
                  onPressed: () {},
                ),
                ParchiButton(
                  label: '${v.name} off',
                  variant: v,
                  onPressed: null,
                ),
              ],
            ),
          ),
        WhatsAppButton(onPressed: () {}),
      ],
    );
  }
}

class _Inputs extends StatelessWidget {
  const _Inputs();

  @override
  Widget build(BuildContext context) => const Column(
    children: [
      ParchiInput(label: 'Customer name', hint: 'e.g. Ayesha'),
      SizedBox(height: AppSpace.s12),
      ParchiInput(label: 'Address', helper: 'Area is enough for the slip'),
      SizedBox(height: AppSpace.s12),
      ParchiInput(
        label: 'WhatsApp number',
        prefixText: '+92',
        forceLtr: true,
        error: 'Enter 10 digits',
      ),
      SizedBox(height: AppSpace.s12),
      ParchiInput(label: 'Disabled', enabled: false),
    ],
  );
}

class _Steppers extends StatefulWidget {
  const _Steppers();

  @override
  State<_Steppers> createState() => _SteppersState();
}

class _SteppersState extends State<_Steppers> {
  double _count = 2;
  double _kg = 1.5;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpace.s16,
    runSpacing: AppSpace.s8,
    children: [
      QuantityStepper(
        value: _count,
        onChanged: (v) => setState(() => _count = v),
      ),
      QuantityStepper(
        value: _kg,
        step: 0.5,
        decimals: 1,
        unit: 'kg',
        onChanged: (v) => setState(() => _kg = v),
      ),
    ],
  );
}
