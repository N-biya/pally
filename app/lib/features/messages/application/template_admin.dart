import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/messaging_repositories.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/messaging.dart';
import 'package:parchi/features/messages/domain/default_templates.dart';
import 'package:uuid/uuid.dart';

/// Template editing (MSG-04): save, delete custom, restore defaults.
class TemplateAdmin {
  TemplateAdmin(this._repo);

  final MessageTemplateRepository _repo;

  /// A blank custom template in [language].
  MessageTemplate blank(String language) {
    final now = DateTime.now().toUtc();
    return MessageTemplate(
      id: const Uuid().v7(),
      businessId: _repo.businessId,
      kind: TemplateKind.custom,
      language: language,
      title: '',
      body: '',
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> save(MessageTemplate t) => _repo.upsert(t);

  Future<void> delete(String id) => _repo.softDelete(id);

  /// Built-in templates go back to their original copy (re-created if
  /// deleted). Custom templates are left alone.
  Future<void> restoreDefaults() async {
    final live = await _repo.getAll();
    final now = DateTime.now().toUtc();
    for (final d in defaultTemplates) {
      final existing = live
          .where(
            (t) => t.isDefault && t.kind == d.kind && t.language == d.language,
          )
          .firstOrNull;
      if (existing != null &&
          existing.title == d.title &&
          existing.body == d.body) {
        continue;
      }
      await _repo.upsert(
        (existing ??
                MessageTemplate(
                  id: const Uuid().v7(),
                  businessId: _repo.businessId,
                  kind: d.kind,
                  language: d.language,
                  title: d.title,
                  body: d.body,
                  isDefault: true,
                  createdAt: now,
                  updatedAt: now,
                ))
            .copyWith(title: d.title, body: d.body),
      );
    }
  }
}

final templateAdminProvider = Provider<TemplateAdmin>(
  (ref) => TemplateAdmin(ref.watch(messageTemplateRepositoryProvider)),
);
