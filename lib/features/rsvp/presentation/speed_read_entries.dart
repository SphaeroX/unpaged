import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/core/widgets/app_bar_actions.dart';
import 'package:unpaged/features/rsvp/domain/rsvp.dart';
import 'package:unpaged/features/rsvp/presentation/rsvp_screen.dart';
import 'package:unpaged/features/settings/presentation/experimental_settings_controller.dart';
import 'package:unpaged/l10n/gen/app_localizations.dart';

/// Whether the experimental speed reading is switched on.
bool watchSpeedReading(WidgetRef ref) =>
    ref.watch(experimentalSettingsProvider).value?.speedReading ?? false;

/// The ⋮ entry "Speed read" while speed reading is switched on: asks
/// whether to read from the top of the screen ([fromHere]) or the whole
/// text ([fromStart]); both give the texts of the blocks in order. When
/// reading pauses or is left, [onStop] gets the block reached;
/// [onMark] highlights a range (block, start, end) of a block's text.
List<MenuEntry> speedReadEntries(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  required List<RsvpPassage> Function() fromHere,
  required List<RsvpPassage> Function() fromStart,
  required ValueChanged<int> onStop,
  void Function(int block, int start, int end)? onMark,
}) => [
  if (watchSpeedReading(ref))
    MenuEntry(
      icon: Icons.speed,
      label: AppLocalizations.of(context).speedRead,
      onSelected: () async {
        final passages = await _choose(context, fromHere, fromStart);
        if (passages == null || !context.mounted) return;
        final read = rsvpPassageWords(passages);
        await RsvpScreen.show(
          context,
          title: title,
          words: read.words,
          blocks: read.blocks,
          onStop: (word) => onStop(read.blocks[word]),
          onMarkSentence: onMark == null
              ? null
              : (first, last) => onMark(
                  read.blocks[first],
                  read.starts[first],
                  read.starts[last] + read.words[last].length,
                ),
        );
      },
    ),
];

/// Opens speed reading for the words of [texts].
Future<void> openSpeedReading(
  BuildContext context, {
  required String title,
  required List<String> texts,
}) => RsvpScreen.show(context, title: title, words: rsvpWords(texts));

/// The text-selection action "Speed read" for [selected], or none while
/// speed reading is switched off.
List<ContextMenuButtonItem> speedReadSelectionItems(
  BuildContext context, {
  required bool enabled,
  required String title,
  required String selected,
  required VoidCallback hideToolbar,
}) => [
  if (enabled && selected.trim().isNotEmpty)
    ContextMenuButtonItem(
      label: AppLocalizations.of(context).speedRead,
      onPressed: () {
        hideToolbar();
        unawaited(openSpeedReading(context, title: title, texts: [selected]));
      },
    ),
];

Future<List<RsvpPassage>?> _choose(
  BuildContext context,
  List<RsvpPassage> Function() fromHere,
  List<RsvpPassage> Function() fromStart,
) => showModalBottomSheet<List<RsvpPassage>>(
  context: context,
  showDragHandle: true,
  builder: (context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              l10n.speedRead,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.arrow_downward),
            title: Text(l10n.speedReadFromHere),
            onTap: () => Navigator.of(context).pop(fromHere()),
          ),
          ListTile(
            leading: const Icon(Icons.first_page),
            title: Text(l10n.speedReadFromStart),
            onTap: () => Navigator.of(context).pop(fromStart()),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Text(
              l10n.speedReadSelectionHint,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  },
);
