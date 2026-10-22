import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/effects_controller.dart';

/// `paper` with an optional, very faint noise texture tiled on top
/// (FE §2.5). The texture is off in dark mode, when the system disables
/// animations, and when the in-app "reduce effects" setting is on.
class PaperBackground extends ConsumerWidget {
  const PaperBackground({required this.child, super.key});

  final Widget child;

  static const textureAsset = 'assets/textures/paper_noise.png';

  /// Texture strength (2%).
  static const double opacity = 0.02;

  static bool textureOn(BuildContext context, {required bool reduceEffects}) =>
      Theme.of(context).brightness == Brightness.light &&
      !MediaQuery.disableAnimationsOf(context) &&
      !reduceEffects;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = textureOn(
      context,
      reduceEffects:
          ref.watch(reduceEffectsProvider) || !ref.watch(paperTextureProvider),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.tokens.paper,
        image: on
            ? const DecorationImage(
                image: AssetImage(textureAsset),
                repeat: ImageRepeat.repeat,
                opacity: opacity,
                scale: 2,
              )
            : null,
      ),
      child: child,
    );
  }
}
