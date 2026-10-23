import 'package:flutter/services.dart';

bool _loaded = false;

/// Loads the bundled app fonts and Phosphor icons so goldens show real
/// glyphs instead of the test font's boxes.
Future<void> loadAppFonts() async {
  if (_loaded) return;
  const fonts = {
    'Fraunces': ['assets/fonts/Fraunces.ttf'],
    'InstrumentSans': ['assets/fonts/InstrumentSans.ttf'],
    'IBMPlexMono': [
      'assets/fonts/IBMPlexMono-Regular.ttf',
      'assets/fonts/IBMPlexMono-Medium.ttf',
      'assets/fonts/IBMPlexMono-SemiBold.ttf',
    ],
    'NotoNastaliqUrdu': ['assets/fonts/NotoNastaliqUrdu.ttf'],
    // AppBar back arrows and other Material icons.
    'MaterialIcons': ['fonts/MaterialIcons-Regular.otf'],
    'packages/phosphor_flutter/PhosphorRegular': [
      'packages/phosphor_flutter/lib/fonts/Phosphor.ttf',
    ],
    'packages/phosphor_flutter/PhosphorFill': [
      'packages/phosphor_flutter/lib/fonts/Phosphor-Fill.ttf',
    ],
    'packages/phosphor_flutter/PhosphorBold': [
      'packages/phosphor_flutter/lib/fonts/Phosphor-Bold.ttf',
    ],
    'packages/phosphor_flutter/PhosphorDuotone': [
      'packages/phosphor_flutter/lib/fonts/Phosphor-Duotone.ttf',
    ],
  };
  for (final MapEntry(key: family, value: files) in fonts.entries) {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(rootBundle.load(f));
    }
    await loader.load();
  }
  _loaded = true;
}
