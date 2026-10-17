import 'package:flutter/material.dart';
import 'package:parchi/core/theme/app_theme.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/custom_theme.dart';
import 'package:parchi/core/theme/presets.dart';
import 'package:parchi/core/widgets/paper_background.dart';
import 'package:parchi/dev/gallery_sections.dart';

/// Which theme the gallery previews: a preset or a sample custom theme.
sealed class GalleryTheme {
  const GalleryTheme();
  String get name;
  AppTokens tokens(Brightness b);
}

class PresetTheme extends GalleryTheme {
  const PresetTheme(this.preset);
  final ThemePreset preset;
  @override
  String get name => preset.name;
  @override
  AppTokens tokens(Brightness b) => preset.tokens(b);
}

/// Exercises the custom-colour engine with a pair no preset uses:
/// Pistachio's green as brand and Saffron's gold as stamp.
class SampleCustomTheme extends GalleryTheme {
  SampleCustomTheme()
    : _theme = generateCustomTheme(
        brand: ThemePreset.pistachioKulfi.tokens(Brightness.light).brand,
        stamp: ThemePreset.saffronBiryani.tokens(Brightness.light).stamp,
      );

  final CustomTheme _theme;
  @override
  String get name => 'custom (pistachio + saffron)';
  @override
  AppTokens tokens(Brightness b) => _theme.tokens(b);
}

/// `/dev/gallery` (DS-10, FE §10): every component in every state, with
/// preview-only toggles for theme mode, preset, locale and text scale.
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  static final _themes = <GalleryTheme>[
    for (final p in ThemePreset.values) PresetTheme(p),
    SampleCustomTheme(),
  ];

  Brightness _brightness = Brightness.light;
  GalleryTheme _theme = _themes.first;
  Locale _locale = const Locale('en');
  double _textScale = 1;

  @override
  Widget build(BuildContext context) {
    final previewTheme = buildAppTheme(
      _theme.tokens(_brightness),
      _brightness,
      languageCode: _locale.languageCode,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Component gallery')),
      body: Column(
        children: [
          _Controls(
            brightness: _brightness,
            theme: _theme,
            themes: _themes,
            locale: _locale,
            textScale: _textScale,
            onBrightness: (b) => setState(() => _brightness = b),
            onTheme: (t) => setState(() => _theme = t),
            onLocale: (l) => setState(() => _locale = l),
            onTextScale: (s) => setState(() => _textScale = s),
          ),
          const Divider(),
          Expanded(
            child: Localizations.override(
              context: context,
              locale: _locale,
              child: Theme(
                data: previewTheme,
                child: MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(_textScale)),
                  child: PaperBackground(
                    child: GallerySections(urdu: _locale.languageCode == 'ur'),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.brightness,
    required this.theme,
    required this.themes,
    required this.locale,
    required this.textScale,
    required this.onBrightness,
    required this.onTheme,
    required this.onLocale,
    required this.onTextScale,
  });

  final Brightness brightness;
  final GalleryTheme theme;
  final List<GalleryTheme> themes;
  final Locale locale;
  final double textScale;
  final ValueChanged<Brightness> onBrightness;
  final ValueChanged<GalleryTheme> onTheme;
  final ValueChanged<Locale> onLocale;
  final ValueChanged<double> onTextScale;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.all(AppSpace.s8),
      child: Wrap(
        spacing: AppSpace.s8,
        runSpacing: AppSpace.s8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SegmentedButton<Brightness>(
            segments: const [
              ButtonSegment(value: Brightness.light, label: Text('Light')),
              ButtonSegment(value: Brightness.dark, label: Text('Dark')),
            ],
            selected: {brightness},
            onSelectionChanged: (s) => onBrightness(s.single),
          ),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'en', label: Text('EN')),
              ButtonSegment(value: 'ur', label: Text('UR')),
            ],
            selected: {locale.languageCode},
            onSelectionChanged: (s) => onLocale(Locale(s.single)),
          ),
          SegmentedButton<double>(
            segments: const [
              ButtonSegment(value: 1, label: Text('1×')),
              ButtonSegment(value: 1.5, label: Text('1.5×')),
              ButtonSegment(value: 2, label: Text('2×')),
            ],
            selected: {textScale},
            onSelectionChanged: (s) => onTextScale(s.single),
          ),
          SizedBox(
            width: 240,
            child: DropdownButton<GalleryTheme>(
              value: theme,
              isExpanded: true,
              items: [
                for (final t in themes)
                  DropdownMenuItem(
                    value: t,
                    child: Text(t.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (t) => onTheme(t!),
            ),
          ),
        ],
      ),
    );
  }
}
