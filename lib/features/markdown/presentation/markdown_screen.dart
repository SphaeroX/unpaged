import 'dart:async';
import 'dart:math' show min;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show FutureProviderFamily, StreamProviderFamily;
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/core/files/book_file_store.dart';
import 'package:unpaged/core/files/book_format.dart';
import 'package:unpaged/core/platform/external_link_channel.dart';
import 'package:unpaged/core/widgets/app_bar_actions.dart';
import 'package:unpaged/features/annotations/data/annotation_repository.dart';
import 'package:unpaged/features/annotations/domain/annotation.dart';
import 'package:unpaged/features/annotations/domain/reanchor.dart';
import 'package:unpaged/features/annotations/presentation/annotation_sheets.dart';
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

/// Highlights of a Markdown file.
final StreamProviderFamily<List<Annotation>, String> _highlightsProvider =
    StreamProvider.autoDispose.family<List<Annotation>, String>(
      (ref, bookId) => ref
          .watch(annotationRepositoryProvider)
          .watch(bookId, ReadingView.ebook),
    );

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

  Future<void> _showHighlights(
    BuildContext context,
    WidgetRef ref,
    MarkdownDocument? doc,
    _Actions actions,
  ) async {
    final list = await ref
        .read(annotationRepositoryProvider)
        .list(bookId, ReadingView.ebook);
    if (!context.mounted) return;
    await showAnnotationList(
      context,
      list,
      location: (a) => doc == null
          ? title
          : sectionTitle(doc, markdownBlockIndex(doc, a.blockId)) ?? title,
      onOpen: (a) {
        if (a.orphaned || doc == null) {
          unawaited(showAnnotationSheet(context, ref, a));
          return;
        }
        actions.jumpTo?.call(markdownBlockIndex(doc, a.blockId));
      },
    );
  }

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
            icon: Icons.bookmarks_outlined,
            label: l10n.highlights,
            onSelected: () => _showHighlights(context, ref, doc.value, actions),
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
            onMark: (block, start, end) =>
                actions.mark?.call(block, start, end),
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

  /// Highlights a range of a block's text (from speed reading).
  void Function(int block, int start, int end)? mark;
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

  /// Block last saved as the reading position; handed to every new
  /// [_Actions], since the screen makes one on each build.
  late int _here = _start;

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

  /// Per block, the selection notifiers of its texts by their offset in
  /// the block text; they tell where a selection lies for highlighting.
  final _selections = <int, Map<int, SelectionListenerNotifier>>{};

  @override
  void dispose() {
    for (final texts in _selections.values) {
      for (final n in texts.values) {
        n.dispose();
      }
    }
    _scroll.dispose();
    super.dispose();
  }

  /// The selected range of each block that has a selection, with offsets
  /// in its block text.
  /// Speed reads from the start of the selection [ranges] to the end.
  void _speedReadFrom(Map<int, (int, int)> ranges) {
    final block = ranges.keys.reduce(min);
    unawaited(
      speedReadPassages(
        context,
        title: widget.title,
        passages: MarkdownScreen._texts(widget.doc, block),
        offset: ranges[block]!.$1,
        onStop: _jumpTo,
        onMark: widget.actions.mark,
      ),
    );
  }

  Map<int, (int, int)> _selectedRanges() {
    final ranges = <int, (int, int)>{};
    for (final MapEntry(key: block, value: texts) in _selections.entries) {
      for (final MapEntry(key: offset, value: n) in texts.entries) {
        if (!n.registered) continue;
        final range = n.selection.range;
        if (range == null || range.startOffset == range.endOffset) continue;
        final s = range.startOffset;
        final e = range.endOffset;
        final a = offset + (s < e ? s : e);
        final b = offset + (s < e ? e : s);
        final (start, end) = ranges[block] ?? (a, b);
        ranges[block] = (start < a ? start : a, end > b ? end : b);
      }
    }
    return ranges;
  }

  Future<void> _highlight(
    Map<int, (int, int)> ranges, {
    bool note = false,
  }) async {
    if (ranges.isEmpty) return;
    String? text;
    if (note) {
      text = await askForNote(context);
      if (text == null) return;
    }
    final repository = ref.read(annotationRepositoryProvider);
    for (final MapEntry(key: index, value: (start, end)) in ranges.entries) {
      final id = markdownBlockId(index);
      final blockString = blockText(_blocks[index]);
      final anchor = anchorFromSelection(
        blockId: id,
        text: blockString,
        start: start.clamp(0, blockString.length),
        end: end.clamp(0, blockString.length),
      );
      if (anchor.quote.trim().isEmpty) continue;
      await repository.add(
        widget.bookId,
        AnnotationDraft(
          view: ReadingView.ebook,
          page: 1,
          blockId: id,
          start: anchor.start,
          end: anchor.end,
          quote: anchor.quote,
          prefix: anchor.prefix,
          suffix: anchor.suffix,
          note: text == null || text.trim().isEmpty ? null : text.trim(),
        ),
      );
    }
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
    _here = index;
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

  Widget _item(int index, MarkdownStyle style, List<Annotation> highlights) {
    final id = markdownBlockId(index);
    return Padding(
      key: _itemKeys.putIfAbsent(index, GlobalKey.new),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: MarkdownBlockView(
        block: _blocks[index],
        style: style,
        onLink: _openLink,
        marks: MdBlockMarks(
          marks: [
            for (final a in highlights)
              if (a.blockId == id && !a.orphaned)
                (
                  start: a.start,
                  end: a.end,
                  color: Color(a.color.argb).withValues(alpha: 0.55),
                  onTap: () => unawaited(showAnnotationSheet(context, ref, a)),
                ),
          ],
          selectionAt: (offset) => _selections
              .putIfAbsent(index, () => {})
              .putIfAbsent(offset, SelectionListenerNotifier.new),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    widget.actions
      ..top = _here
      ..search = _search
      ..jumpTo = _jumpTo
      ..mark = (block, start, end) =>
          unawaited(_highlight({block: (start, end)}));
    final settings =
        ref.watch(readerSettingsProvider).value ?? ReaderSettings.defaults;
    final style = MarkdownStyle.of(context, settings);
    final start = _start;
    final speedReading = watchSpeedReading(ref);
    final highlights =
        ref.watch(_highlightsProvider(widget.bookId)).value ??
        const <Annotation>[];
    final l10n = AppLocalizations.of(context);
    // Two slivers around a centre: the list starts at [start] without
    // measuring the (variable) heights of the blocks before it.
    return SelectionArea(
      onSelectionChanged: (content) => _selected = content?.plainText ?? '',
      contextMenuBuilder: (context, state) {
        final ranges = _selectedRanges();
        return AdaptiveTextSelectionToolbar.buttonItems(
          anchors: state.contextMenuAnchors,
          // App actions first: Android hides trailing items behind ⋮.
          buttonItems: [
            if (ranges.isNotEmpty) ...[
              ContextMenuButtonItem(
                label: l10n.highlight,
                onPressed: () {
                  state.hideToolbar();
                  unawaited(_highlight(ranges));
                },
              ),
              ContextMenuButtonItem(
                label: l10n.addNote,
                onPressed: () {
                  state.hideToolbar();
                  unawaited(_highlight(ranges, note: true));
                },
              ),
            ],
            ...speedReadSelectionItems(
              context,
              enabled: speedReading,
              title: widget.title,
              selected: _selected,
              hideToolbar: state.hideToolbar,
              fromHere: ranges.isEmpty ? null : () => _speedReadFrom(ranges),
            ),
            ...state.contextMenuButtonItems,
          ],
        );
      },
      child: NotificationListener<ScrollEndNotification>(
        onNotification: _onScrollEnd,
        child: CustomScrollView(
          key: _viewportKey,
          controller: _scroll,
          center: _centerKey,
          slivers: [
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) => _item(start - 1 - i, style, highlights),
                childCount: start,
              ),
            ),
            SliverPadding(
              key: _centerKey,
              padding: const EdgeInsets.only(top: 16, bottom: 32),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) => _item(start + i, style, highlights),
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
