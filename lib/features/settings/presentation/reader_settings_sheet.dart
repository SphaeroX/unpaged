import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/features/rsvp/presentation/span_calibration_screen.dart';
import 'package:unpaged/features/settings/domain/experimental_settings.dart';
import 'package:unpaged/features/settings/presentation/experimental_settings_controller.dart';
import 'package:unpaged/features/settings/presentation/reader_appearance_settings.dart';
import 'package:unpaged/l10n/gen/app_localizations.dart';

/// Bottom sheet with font, size, line spacing and theme, plus the
/// experimental features; changes show immediately in the reader behind
/// it.
class ReaderSettingsSheet extends ConsumerWidget {
  const new({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => const ReaderSettingsSheet(),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final experimental =
        ref.watch(experimentalSettingsProvider).value ??
        ExperimentalSettings.defaults;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ReaderAppearanceSettings(),
            const SizedBox(height: 16),
            Text(l10n.experimental),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.speedReading),
              subtitle: Text(l10n.speedReadingHint),
              value: experimental.speedReading,
              onChanged: (on) => ref
                  .read(experimentalSettingsProvider.notifier)
                  .change((x) => x.copyWith(speedReading: on)),
            ),
            if (experimental.speedReading)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.center_focus_weak),
                title: Text(l10n.measureVisualSpan),
                subtitle: Text(
                  experimental.visualSpan == null
                      ? l10n.visualSpanUnmeasured
                      : l10n.visualSpanValue(experimental.visualSpan!),
                ),
                onTap: () => SpanCalibrationScreen.show(context),
              ),
          ],
        ),
      ),
    );
  }
}
