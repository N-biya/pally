import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/messaging.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/confirm_destructive_sheet.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/messages/application/order_messages.dart';
import 'package:parchi/features/messages/application/template_admin.dart';
import 'package:parchi/features/messages/presentation/template_preview.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/templates/:id` (MSG-04, FE §5.17). `new?lang=` adds a custom one.
class TemplateEditorScreen extends ConsumerWidget {
  const TemplateEditorScreen({required this.id, this.language, super.key});

  final String id;
  final String? language;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (id == 'new') {
      return _Editor(
        template: ref
            .read(templateAdminProvider)
            .blank(language ?? ref.read(messageLanguageProvider)),
        isNew: true,
      );
    }
    final all = ref.watch(templatesProvider);
    final t = all.value?.where((t) => t.id == id).firstOrNull;
    if (t == null) {
      return Scaffold(
        appBar: AppBar(),
        body: all.isLoading
            ? const Center(child: CircularProgressIndicator())
            : Center(child: Text(context.l10n.msgNoTemplates)),
      );
    }
    return _Editor(template: t, isNew: false);
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({required this.template, required this.isNew});
  final MessageTemplate template;
  final bool isNew;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late final _title = TextEditingController(text: widget.template.title);
  late final _body = TextEditingController(text: widget.template.body);
  String? _titleError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _body.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  /// Puts `{name}` at the cursor (or the end).
  void _insert(String name) {
    final text = _body.text;
    final sel = _body.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final token = '{$name}';
    _body.value = TextEditingValue(
      text: text.replaceRange(start, end, token),
      selection: TextSelection.collapsed(offset: start + token.length),
    );
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    if (_title.text.trim().isEmpty) {
      setState(() => _titleError = l10n.tplTitleRequired);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(templateAdminProvider)
          .save(
            widget.template.copyWith(
              title: _title.text.trim(),
              body: _body.text.trim(),
            ),
          );
      if (mounted) context.pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final ok = await ConfirmDestructiveSheet.show(
      context,
      title: l10n.tplDeleteTitle,
      message: l10n.tplDeleteBody,
    );
    if (!ok) return;
    await ref.read(templateAdminProvider).delete(widget.template.id);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final canDelete =
        !widget.isNew && widget.template.kind == TemplateKind.custom;
    const gap = SizedBox(height: AppSpace.s16);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isNew ? l10n.tplNew : l10n.tplEdit),
        actions: [
          if (canDelete)
            IconButton(
              tooltip: l10n.tplDeleteTitle,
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
            onPressed: _body.text.trim().isEmpty
                ? null
                : () => unawaited(_save()),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        children: [
          ParchiInput(
            label: l10n.tplTitle,
            controller: _title,
            error: _titleError,
            onChanged: (_) {
              if (_titleError != null) setState(() => _titleError = null);
            },
          ),
          gap,
          ParchiInput(
            label: l10n.tplBody,
            controller: _body,
            maxLines: 8,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
          ),
          const SizedBox(height: AppSpace.s8),
          Text(l10n.tplInsert, style: context.type.caption),
          const SizedBox(height: AppSpace.s4),
          PlaceholderChips(onInsert: _insert),
          gap,
          SectionHeader(l10n.tplPreview),
          TemplatePreview(
            body: _body.text,
            language: widget.template.language,
          ),
        ],
      ),
    );
  }
}
