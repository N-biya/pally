import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/app_logo.dart';
import 'package:parchi/core/widgets/paper_background.dart';
import 'package:parchi/core/widgets/status_stamp.dart';

/// FE §5.1: logo, wordmark and a stamp that presses once while the start state
/// resolves; the router redirect leaves as soon as it is known.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return Scaffold(
      body: PaperBackground(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppLogo(size: 112),
              const SizedBox(height: AppSpace.s16),
              Text(
                context.l10n.appTitle,
                style: type.displayL.copyWith(color: context.tokens.brand),
              ),
              const SizedBox(height: AppSpace.s12),
              const StatusStamp(OrderStatus.newOrder, pressOnMount: true),
            ],
          ),
        ),
      ),
    );
  }
}
