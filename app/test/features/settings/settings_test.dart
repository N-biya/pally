import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/mappers/business_mappers.dart';
import 'package:parchi/core/db/outbox_dao.dart';
import 'package:parchi/core/l10n/locale_controller.dart';
import 'package:parchi/core/models/business.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/features/settings/application/language.dart';
import 'package:parchi/features/settings/presentation/language_screen.dart';
import 'package:parchi/features/settings/presentation/settings_screen.dart';
import 'package:parchi/features/settings/presentation/widgets/time_windows_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';

void main() {
  group('BusinessRepository.update', () {
    late AppDatabase db;
    setUp(() => db = inMemoryDatabase());
    tearDown(() => db.close());

    test('writes the row and an outbox entry; settings merge', () async {
      final b = fullBusiness().copyWith(deletedAt: null);
      await db.into(db.businesses).insert(b.toRow());
      final repo = BusinessRepository(db);
      await repo.updateSettings(b, {'locale': 'en'});
      final saved = (await repo.local())!;
      expect(saved.settings['locale'], 'en');
      expect(saved.settings['prepIncludesNew'], true);
      final out = await OutboxDao(db).pending();
      expect(out.single.targetTable, 'businesses');
    });
  });

  test('WindowDraft saves HH:MM and drops an empty name', () {
    final w = WindowDraft(9 * 60, 12 * 60 + 30, null);
    expect(w.toSetting(), {'start': '09:00', 'end': '12:30'});
    w.label.text = ' Morning ';
    expect(w.toSetting()['label'], 'Morning');
    expect(WindowDraft(600, 540, null).valid, isFalse);
  });

  group('language', () {
    Future<ProviderContainer> container(
      Map<String, Object> prefs,
      Business business,
    ) async {
      SharedPreferences.setMockInitialValues(prefs);
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(
            await SharedPreferences.getInstance(),
          ),
          currentBusinessProvider.overrideWith(
            (ref) => Stream.value(business),
          ),
        ],
      );
      addTearDown(c.dispose);
      c.listen(languageAdoptionProvider, (_, _) {});
      await c.read(currentBusinessProvider.future);
      await Future<void>.delayed(Duration.zero);
      return c;
    }

    final urduBusiness = fullBusiness(); // settings.locale = 'ur'

    test('a fresh device adopts the synced business language', () async {
      final c = await container({}, urduBusiness);
      expect(c.read(localeControllerProvider), AppLanguage.urdu);
    });

    test('a choice made on this device wins', () async {
      final c = await container({
        LocaleController.key: 'english',
      }, urduBusiness);
      expect(c.read(localeControllerProvider), AppLanguage.english);
    });
  });

  testWidgets('settings hub opens language; choosing Urdu switches to RTL', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await pumpRouted(
      tester,
      const SettingsScreen(),
      stubs: [Routes.settingsBusiness],
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        currentBusinessProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );
    expect(find.text('Business profile'), findsOneWidget);
    expect(find.text('Phone language'), findsOneWidget);

    // Language screen on its own, under the same app-level locale.
    await pumpRouted(
      tester,
      Consumer(
        builder: (context, ref, _) => Localizations.override(
          context: context,
          locale: ref.watch(localeControllerProvider).locale,
          child: const LanguageScreen(),
        ),
      ),
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        currentBusinessProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );
    await tester.tap(find.text('اردو'));
    await tester.pumpAndSettle();
    expect(prefs.getString(LocaleController.key), 'urdu');
    expect(
      Directionality.of(
        tester.element(find.byType(RadioListTile<AppLanguage>).first),
      ),
      TextDirection.rtl,
    );
  });
}
