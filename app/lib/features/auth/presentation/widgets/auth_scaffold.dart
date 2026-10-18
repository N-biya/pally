import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/paper_background.dart';

/// Shared layout for auth screens: paper background, scrollable column
/// that never clips at large text sizes, optional illustration + title.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    required this.children,
    super.key,
    this.title,
    this.illustration,
    this.actions = const [],
    this.showBack = true,
  });

  final String? title;
  final Widget? illustration;
  final List<Widget> children;
  final List<Widget> actions;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: showBack, actions: actions),
      body: PaperBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpace.screen,
              AppSpace.s8,
              AppSpace.screen,
              AppSpace.s32,
            ),
            children: [
              if (illustration != null) ...[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: illustration,
                ),
                const SizedBox(height: AppSpace.s16),
              ],
              if (title != null) ...[
                Text(title!, style: context.type.titleL),
                const SizedBox(height: AppSpace.s16),
              ],
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// Snackbar for errors not tied to a field (network etc.), with Retry.
void showAuthSnack(
  BuildContext context,
  String message, {
  VoidCallback? retry,
}) {
  if (message.isEmpty) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        action: retry == null
            ? null
            : SnackBarAction(label: context.l10n.retry, onPressed: retry),
      ),
    );
}
