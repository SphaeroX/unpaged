import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/features/settings/domain/reader_settings.dart';
import 'package:unpaged/features/settings/presentation/reader_settings_controller.dart';
import 'package:unpaged/l10n/gen/app_localizations.dart';

/// A setting with − and + buttons around its value.
class SettingsStepper extends StatelessWidget {
  const new({
    required this.label,
    required this.value,
    required this.lessTooltip,
    required this.moreTooltip,
    required this.onLess,
    required this.onMore,
    this.subtitle,
    this.valueWidth = 48,
    super.key,
  });

  final String label;
  final String? subtitle;
  final String value;
  final String lessTooltip;
  final String moreTooltip;
  final VoidCallback onLess;
  final VoidCallback onMore;
  final double valueWidth;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: subtitle == null
            ? Text(label)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label),
                  Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
      ),
      IconButton(
        tooltip: lessTooltip,
        icon: const Icon(Icons.remove),
        onPressed: onLess,
      ),
      SizedBox(
        width: valueWidth,
        child: Text(value, textAlign: TextAlign.center),
      ),
      IconButton(
        tooltip: moreTooltip,
        icon: const Icon(Icons.add),
        onPressed: onMore,
      ),
    ],
  );
}

/// Font, text size, line spacing and theme of the reader; changes are
/// applied and saved at once.
class ReaderAppearanceSettings extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings =
        ref.watch(readerSettingsProvider).value ?? ReaderSettings.defaults;
    void update(ReaderSettings Function(ReaderSettings) change) =>
        ref.read(readerSettingsProvider.notifier).change(change);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.font),
        const SizedBox(height: 8),
        SegmentedButton<ReaderFont>(
          segments: [
            ButtonSegment(
              value: ReaderFont.literata,
              label: Text(l10n.fontSerif),
            ),
            ButtonSegment(
              value: ReaderFont.atkinson,
              label: Text(l10n.fontSans),
            ),
            ButtonSegment(
              value: ReaderFont.system,
              label: Text(l10n.fontSystem),
            ),
          ],
          selected: {settings.font},
          onSelectionChanged: (s) => update((x) => x.copyWith(font: s.first)),
        ),
        const SizedBox(height: 8),
        SettingsStepper(
          label: l10n.textSize,
          value: settings.fontSize.round().toString(),
          lessTooltip: l10n.smallerText,
          moreTooltip: l10n.largerText,
          onLess: () => update((x) => x.smallerFont()),
          onMore: () => update((x) => x.biggerFont()),
        ),
        SettingsStepper(
          label: l10n.lineSpacing,
          value: settings.lineHeight.toStringAsFixed(1),
          lessTooltip: l10n.tighterLines,
          moreTooltip: l10n.widerLines,
          onLess: () => update((x) => x.tighterLines()),
          onMore: () => update((x) => x.widerLines()),
        ),
        const SizedBox(height: 8),
        Text(l10n.theme),
        const SizedBox(height: 8),
        SegmentedButton<ReaderTheme>(
          segments: [
            ButtonSegment(
              value: ReaderTheme.light,
              label: Text(l10n.themeLight),
            ),
            ButtonSegment(value: ReaderTheme.dark, label: Text(l10n.themeDark)),
            ButtonSegment(
              value: ReaderTheme.sepia,
              label: Text(l10n.themeSepia),
            ),
          ],
          selected: {settings.theme},
          onSelectionChanged: (s) => update((x) => x.copyWith(theme: s.first)),
        ),
      ],
    );
  }
}
