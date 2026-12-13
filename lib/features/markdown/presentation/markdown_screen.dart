import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/core/files/book_file_store.dart';
import 'package:unpaged/core/files/book_format.dart';
import 'package:unpaged/core/platform/external_link_channel.dart';
import 'package:unpaged/core/widgets/app_bar_actions.dart';
import 'package:unpaged/features/markdown/domain/markdown_document.dart';
import 'package:unpaged/features/markdown/domain/markdown_search.dart';
import 'package:unpaged/features/markdown/presentation/markdown_view.dart';
import 'package:unpaged/features/progress/data/reading_position_repository.dart';
import 'package:unpaged/features/progress/domain/reading_position.dart';
import 'package:unpaged/features/rsvp/domain/rsvp.dart';
import 'package:unpaged/features/rsvp/presentation/speed_read_entries.dart';
import 'package:unpaged/features/search/presentation/search_screen.dart';
import 'package:unpaged/features/settings/domain/reader_settings.dart';
import 'package:unpaged/features/settings/presentation/reader_settings_controller.dart';
import 'package:unpaged/features/settings/presentation/reader_settings_sheet.dart';
import 'package:unpaged/l10n/gen/app_localizations.dart';

/// The parsed Markdown file of a book; `null` if its copy is missing.
final FutureProviderFamily<MarkdownDocument?, String> markdownDocumentProvider =
    FutureProvider.autoDispose.family<MarkdownDocument?, String>((
      ref,
      bookId,
    ) async {
      final file = ref
          .watch(bookFileStoreProvider)
          .fileFor(bookId, BookFormat.markdown);
      if (!file.existsSync()) return null;
      return parseMarkdown(decodeMarkdown(await file.readAsBytes()));
    });

/// Where reading stopped in a Markdown file, if it was opened before.
final FutureProviderFamily<ReadingPosition?, String> _savedPosition =
    FutureProvider.autoDispose.family<ReadingPosition?, String>(
      (ref, bookId) => ref
          .watch(readingPositionRepositoryProvider)
          .load(bookId, ReadingView.ebook),
    );

/// A Markdown file, formatted: headings, emphasis, lists, quotes, code,
/// tables and links, set in the reader's font and theme.
class MarkdownScreen extends ConsumerWidget {
  const new({required this.bookId, required this.title, super.key});

  final String bookId;
  final String title;

  /// The texts of the blocks from [from] on.
  static List<RsvpPassage> _texts(MarkdownDocument? doc, int from) => [
    for (final (i, b) in (doc?.blocks ?? const <MdBlock>[]).indexed)
      if (i >= from) (block: i, text: blockText(b)),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final doc = ref.watch(markdownDocumentProvider(bookId));
    final saved = ref.watch(_savedPosition(bookId));
    final actions = _Actions();
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: appBarActions([
          MenuEntry(
            icon: Icons.search,
            label: l10n.search,
            onSelected: () => actions.search?.call(),
          ),
          MenuEntry(
            icon: Icons.text_fields,
            label: l10n.readingSettings,
            onSelected: () => ReaderSettingsSheet.show(context),
          ),
          ...speedReadEntries(
            context,
            ref,
            title: title,
            fromHere: () => _texts(doc.value, actions.top),
            fromStart: () => _texts(doc.value, 0),
            onStop: (block) => actions.jumpTo?.call(block),
          ),
        ]),
      ),
      body: switch ((doc, saved)) {
        (AsyncData(value: final doc?), AsyncData(value: final position)) =>
          _BlockList(
            bookId: bookId,
            title: title,
            doc: doc,
            actions: actions,
            initialIndex: markdownBlockIndex(doc, position?.blockId),
          ),
        (AsyncData(value: null), _) || (AsyncError(), _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(l10n.markdownUnavailable, textAlign: TextAlign.center),
          ),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

/// What the app bar needs from the block list once the document is shown.
class _Actions {
  VoidCallback? search;

  /// Index of the block at the top, for speed reading from there.
  int top = 0;

  /// Shows a block at the top, for example where speed reading stopped.
  ValueChanged<int>? jumpTo;
}

class _BlockList extends ConsumerStatefulWidget {
  const new({
    required this.bookId,
    required this.title,
    required this.doc,
    required this.actions,
    required this.initialIndex,
  });

  final String bookId;
  final String title;
  final MarkdownDocument doc;
  final _Actions actions;
  final int initialIndex;

  @override
  ConsumerState<_BlockList> createState() => _BlockListState();
}

class _BlockListState extends ConsumerState<_BlockList> {
  final _centerKey = UniqueKey();
  final GlobalKey<State<StatefulWidget>> _viewportKey = GlobalKey();
  final _itemKeys = <int, GlobalKey>{};
  final _scroll = ScrollController();

  /// Block at the scroll origin; jumps (links, search) move it.
  late int _start = widget.initialIndex.clamp(0, _blocks.length);

  /// The last search, shown again when the search is reopened.
  String _query = '';

  /// The selected text, for speed reading it.
  String _selected = '';

  List<MdBlock> get _blocks => widget.doc.blocks;

  @override
  void initState() {
    super.initState();
    widget.actions.top = _start;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Shows block [index] at the top and remembers it as the position.
  void _jumpTo(int index) {
    if (_blocks.isEmpty) return;
    final i = index.clamp(0, _blocks.length - 1);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _start = i);
    _save(i);
  }

  Future<void> _search() async {
    final doc = widget.doc;
    final hit = await SearchScreen.show(
      context,
      initialQuery: _query,
      search: (query) {
        _query = query;
        return Stream.fromIterable(searchMarkdown(doc, query));
      },
      // A Markdown file has no pages; hits are named after their section.
      hitLabel: (hit) =>
          sectionTitle(doc, markdownBlockIndex(doc, hit.blockId)) ??
          widget.title,
    );
    if (hit == null || !mounted) return;
    _jumpTo(markdownBlockIndex(doc, hit.blockId));
  }

  /// Links inside the document jump to their heading; web links open in
  /// the browser (the app itself loads nothing).
  Future<void> _openLink(String link) async {
    if (link.startsWith('#')) {
      final index = widget.doc.indexOfAnchor(link);
      if (index != null) _jumpTo(index);
      return;
    }
    final uri = Uri.tryParse(link);
    final isWeb =
        uri != null && (uri.isScheme('https') || uri.isScheme('http'));
    final ok = isWeb && await ref.read(externalLinkChannelProvider).open(link);
    if (ok || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).linkUnavailable)),
    );
  }

  /// After the next layout, saves the block at the top of the viewport.
  bool _onScrollEnd(ScrollEndNotification notification) {
    // Code blocks and tables scroll sideways inside the list.
    if (notification.metrics.axis != Axis.vertical) return false;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _saveTopBlock())
      ..scheduleFrame();
    return false;
  }

  void _saveTopBlock() {
    if (!mounted) return;
    final viewport = _viewportKey.currentContext?.findRenderObject();
    if (viewport is! RenderBox) return;
    final top = viewport.localToGlobal(Offset.zero).dy;
    int? best;
    var bestDistance = double.infinity;
    for (final MapEntry(key: index, value: key) in _itemKeys.entries) {
      final box = key.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      final y = box.localToGlobal(Offset.zero).dy;
      if (y + box.size.height <= top) continue;
      final distance = (y - top).abs();
      if (distance < bestDistance) {
        best = index;
        bestDistance = distance;
      }
    }
    if (best != null) _save(best);
  }

  void _save(int index) {
    widget.actions.top = index;
    unawaited(
      ref
          .read(readingPositionRepositoryProvider)
          .save(
            widget.bookId,
            ReadingPosition(
              view: ReadingView.ebook,
              page: 1,
              blockId: markdownBlockId(index),
              progress: ebookProgress(index: index, count: _blocks.length),
            ),
          ),
    );
  }

  Widget _item(int index, MarkdownStyle style) => Padding(
    key: _itemKeys.putIfAbsent(index, GlobalKey.new),
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: MarkdownBlockView(
      block: _blocks[index],
      style: style,
      onLink: _openLink,
    ),
  );

  @override
  Widget build(BuildContext context) {
    widget.actions
      ..search = _search
      ..jumpTo = _jumpTo;
    final settings =
        ref.watch(readerSettingsProvider).value ?? ReaderSettings.defaults;
    final style = MarkdownStyle.of(context, settings);
    final start = _start;
    final speedReading = watchSpeedReading(ref);
    // Two slivers around a centre: the list starts at [start] without
    // measuring the (variable) heights of the blocks before it.
    return SelectionArea(
      onSelectionChanged: (content) => _selected = content?.plainText ?? '',
      contextMenuBuilder: (context, state) =>
          AdaptiveTextSelectionToolbar.buttonItems(
            anchors: state.contextMenuAnchors,
            // App actions first: Android hides trailing items behind ⋮.
            buttonItems: [
              ...speedReadSelectionItems(
                context,
                enabled: speedReading,
                title: widget.title,
                selected: _selected,
                hideToolbar: state.hideToolbar,
              ),
              ...state.contextMenuButtonItems,
            ],
          ),
      child: NotificationListener<ScrollEndNotification>(
        onNotification: _onScrollEnd,
        child: CustomScrollView(
          key: _viewportKey,
          controller: _scroll,
          center: _centerKey,
          slivers: [
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) => _item(start - 1 - i, style),
                childCount: start,
              ),
            ),
            SliverPadding(
              key: _centerKey,
              padding: const EdgeInsets.only(top: 16, bottom: 32),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) => _item(start + i, style),
                  childCount: _blocks.length - start,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
