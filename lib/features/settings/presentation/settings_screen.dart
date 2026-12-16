import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/features/rsvp/presentation/span_calibration_screen.dart';
import 'package:unpaged/features/settings/domain/experimental_settings.dart';
import 'package:unpaged/features/settings/presentation/experimental_settings_controller.dart';
import 'package:unpaged/features/settings/presentation/reader_appearance_settings.dart';
import 'package:unpaged/l10n/gen/app_localizations.dart';

/// Opens the [SettingsScreen]; sits in the app bar of the start screen.
class SettingsButton extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: AppLocalizations.of(context).settings,
    icon: const Icon(Icons.settings_outlined),
    onPressed: () => SettingsScreen.show(context),
  );
}

/// All settings in one place: the reading view and speed reading with
/// its speed, focus breaks, pauses at punctuation and word groups.
class SettingsScreen extends ConsumerWidget {
  const new({super.key});

  static Future<void> show(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final s =
        ref.watch(experimentalSettingsProvider).value ??
        ExperimentalSettings.defaults;
    void change(ExperimentalSettings Function(ExperimentalSettings) f) =>
        unawaited(ref.read(experimentalSettingsProvider.notifier).change(f));

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading(l10n.readingView),
              const ReaderAppearanceSettings(),
              const Divider(height: 32),
              heading(l10n.speedReadingSection),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.speedReading),
                subtitle: Text(l10n.speedReadingHint),
                value: s.speedReading,
                onChanged: (on) => change((x) => x.copyWith(speedReading: on)),
              ),
              if (s.speedReading) ...[
                SettingsStepper(
                  label: l10n.readingSpeed,
                  subtitle: l10n.msPerWord((60000 / s.wordsPerMinute).round()),
                  value: l10n.wordsPerMinute(s.wordsPerMinute),
                  valueWidth: 96,
                  lessTooltip: l10n.slower,
                  moreTooltip: l10n.faster,
                  onLess: () => change((x) => x.slower()),
                  onMore: () => change((x) => x.faster()),
                ),
                const SizedBox(height: 8),
                Text(l10n.punctuationPause),
                Text(
                  l10n.punctuationPauseHint,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                SegmentedButton<PunctuationPause>(
                  segments: [
                    ButtonSegment(
                      value: PunctuationPause.short,
                      label: Text(l10n.pauseShort),
                    ),
                    ButtonSegment(
                      value: PunctuationPause.normal,
                      label: Text(l10n.pauseNormal),
                    ),
                    ButtonSegment(
                      value: PunctuationPause.long,
                      label: Text(l10n.pauseLong),
                    ),
                  ],
                  selected: {s.punctuationPause},
                  onSelectionChanged: (p) =>
                      change((x) => x.copyWith(punctuationPause: p.first)),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.cinemaMode),
                  subtitle: Text(l10n.cinemaModeHint),
                  value: s.cinemaMode,
                  onChanged: (on) => change((x) => x.copyWith(cinemaMode: on)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.focusBreaks),
                  subtitle: Text(l10n.focusBreaksHint),
                  value: s.focusBreaks,
                  onChanged: (on) => change((x) => x.copyWith(focusBreaks: on)),
                ),
                if (s.focusBreaks) ...[
                  SettingsStepper(
                    label: l10n.focusBreakEvery,
                    value: _minutes(l10n, s.focusBreakEvery),
                    valueWidth: 96,
                    lessTooltip: l10n.breaksMoreOften,
                    moreTooltip: l10n.breaksLessOften,
                    onLess: () => change((x) => x.breaksMoreOften()),
                    onMore: () => change((x) => x.breaksLessOften()),
                  ),
                  SettingsStepper(
                    label: l10n.focusBreakLength,
                    value: l10n.durationSeconds(
                      s.focusBreakLength.inMilliseconds / 1000,
                    ),
                    valueWidth: 96,
                    lessTooltip: l10n.shorterBreaks,
                    moreTooltip: l10n.longerBreaks,
                    onLess: () => change((x) => x.shorterBreaks()),
                    onMore: () => change((x) => x.longerBreaks()),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.breakVibration),
                    subtitle: Text(l10n.breakVibrationHint),
                    value: s.breakVibration,
                    onChanged: (on) =>
                        change((x) => x.copyWith(breakVibration: on)),
                  ),
                ],
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.wordGroups),
                  subtitle: Text(l10n.wordGroupsHint),
                  value: s.useWordGroups,
                  onChanged: (on) {
                    // Word groups need a measured visual span first.
                    if (on && s.visualSpan == null) {
                      unawaited(SpanCalibrationScreen.show(context));
                      return;
                    }
                    change((x) => x.copyWith(wordGroups: on));
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.center_focus_weak),
                  title: Text(
                    s.visualSpan == null
                        ? l10n.measureVisualSpan
                        : l10n.measureVisualSpanAgain,
                  ),
                  subtitle: Text(
                    s.visualSpan == null
                        ? l10n.visualSpanUnmeasured
                        : l10n.visualSpanValue(s.visualSpan!),
                  ),
                  onTap: () => SpanCalibrationScreen.show(context),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// "30 s", "1 min" or "1 min 30 s".
  static String _minutes(AppLocalizations l10n, Duration d) {
    final m = d.inMinutes;
    final sec = d.inSeconds % 60;
    if (m == 0) return l10n.durationSeconds(sec.toDouble());
    if (sec == 0) return l10n.durationMinutes(m);
    return l10n.durationMinutesSeconds(m, sec);
  }
}
