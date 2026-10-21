import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/messaging_repositories.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/messages/application/template_admin.dart';
import 'package:parchi/features/messages/domain/default_templates.dart';

import '../../helpers/sample_models.dart';

void main() {
  late AppDatabase db;
  late MessageTemplateRepository repo;
  late TemplateAdmin admin;

  setUp(() {
    db = inMemoryDatabase();
    repo = MessageTemplateRepository(db, businessId: bizId);
    admin = TemplateAdmin(repo);
  });
  tearDown(() => db.close());

  test('restore re-creates all defaults on an empty phone', () async {
    await admin.restoreDefaults();
    final all = await repo.getAll();
    expect(all, hasLength(defaultTemplates.length));
    expect(all.every((t) => t.isDefault), isTrue);
  });

  test('restore resets edited defaults and keeps custom ones', () async {
    await admin.restoreDefaults();
    final confirm = (await repo.getAll()).firstWhere(
      (t) => t.kind == TemplateKind.confirmation && t.language == 'en',
    );
    await admin.save(confirm.copyWith(body: 'edited'));
    await admin.save(admin.blank('en').copyWith(title: 'Eid', body: 'Eid!'));

    await admin.restoreDefaults();
    final all = await repo.getAll();
    expect(all, hasLength(defaultTemplates.length + 1));
    expect(
      all.firstWhere((t) => t.id == confirm.id).body,
      defaultTemplates.first.body,
    );
    expect(all.where((t) => t.kind == TemplateKind.custom), hasLength(1));
  });

  test('default copy matches the server seed', () {
    final sql = File(
      '../supabase/migrations/20261021000100_template_items_copy.sql',
    ).readAsStringSync();
    for (final d in defaultTemplates) {
      String quoted(String s) =>
          "E'${s.replaceAll("'", "''").replaceAll('\n', r'\n')}'";
      expect(sql, contains(quoted(d.title)));
      expect(sql, contains(quoted(d.body)));
      expect(d.body, isNot(contains('{order_number}')));
    }
  });
}
