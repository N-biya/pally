import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/l10n/locale_controller.dart';
import 'package:parchi/features/settings/application/language.dart';

/// `/settings/language` (SET-02): switches at once, including RTL.
class LanguageScreen extends ConsumerWidget {
  const LanguageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    // Keeps the business loaded for saving the choice.
    ref.watch(currentBusinessProvider);
    final current = ref.watch(localeControllerProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsLanguage)),
      body: RadioGroup<AppLanguage>(
        groupValue: current,
        onChanged: (l) {
          if (l != null) unawaited(chooseLanguage(ref, l));
        },
        child: ListView(
          children: [
            for (final (language, label) in [
              (AppLanguage.english, l10n.languageEnglish),
              (AppLanguage.urdu, l10n.languageUrdu),
              (AppLanguage.system, l10n.languageSystem),
            ])
              RadioListTile<AppLanguage>(value: language, title: Text(label)),
          ],
        ),
      ),
    );
  }
}
