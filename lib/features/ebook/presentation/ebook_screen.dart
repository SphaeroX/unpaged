import 'dart:async';
import 'dart:math' show max, min;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show FutureProviderFamily, StreamProviderFamily;
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/core/files/book_file_store.dart';
import 'package:unpaged/core/files/book_format.dart';
import 'package:unpaged/core/platform/external_link_channel.dart';
import 'package:unpaged/core/widgets/app_bar_actions.dart';
import 'package:unpaged/core/widgets/fast_scroll_thumb.dart';
import 'package:unpaged/features/annotations/data/annotation_repository.dart';
import 'package:unpaged/features/annotations/domain/annotation.dart';
import 'package:unpaged/features/annotations/domain/reanchor.dart';
import 'package:unpaged/features/annotations/presentation/annotation_sheets.dart';
import 'package:unpaged/features/ebook/domain/ebook_document.dart';
import 'package:unpaged/features/ebook/domain/ebook_parser.dart';
import 'package:unpaged/features/ebook/domain/ebook_search.dart';
import 'package:unpaged/features/ebook/presentation/ebook_block_view.dart';
import 'package:unpaged/features/markdown/presentation/markdown_view.dart';
import 'package:unpaged/features/progress/data/reading_position_repository.dart';
import 'package:unpaged/features/progress/domain/reading_position.dart';
import 'package:unpaged/features/rsvp/domain/rsvp.dart';
import 'package:unpaged/features/rsvp/presentation/speed_read_entries.dart';
import 'package:unpaged/features/search/domain/text_search.dart';
import 'package:unpaged/features/search/presentation/search_hit_bar.dart';
import 'package:unpaged/features/search/presentation/search_screen.dart';
import 'package:unpaged/features/search/presentation/search_session.dart';
import 'package:unpaged/features/settings/domain/reader_settings.dart';
import 'package:unpaged/features/settings/presentation/reader_settings_controller.dart';
import 'package:unpaged/features/settings/presentation/reader_settings_sheet.dart';
import 'package:unpaged/l10n/gen/app_localizations.dart';

/// The parsed eBook of a book; `null` if its copy is missing.
final FutureProviderFamily<EbookDocument?, (String, BookFormat)>
ebookDocumentProvider = FutureProvider.autoDispose
    .family<EbookDocument?, (String, BookFormat)>((ref, key) async {
      final (bookId, format) = key;
      final file = ref.watch(bookFileStoreProvider).fileFor(bookId, format);
      if (!file.existsSync()) return null;
      final parse = ref.watch(ebookParserProvider);
      return await parse(await file.readAsBytes(), format);
    });

/// Where reading stopped in an eBook, if it was opened before.
final FutureProviderFamily<ReadingPosition?, String> _savedPosition =
    FutureProvider.autoDispose.family<ReadingPosition?, String>(
      (ref, bookId) => ref
          .watch(readingPositionRepositoryProvider)
          .load(bookId, ReadingView.ebook),
    );

/// Highlights of an eBook.
final StreamProviderFamily<List<Annotation>, String> _highlightsProvider =
    StreamProvider.autoDispose.family<List<Annotation>, String>(
      (ref, bookId) => ref
          .watch(annotationRepositoryProvider)
          .watch(bookId, ReadingView.ebook),
    );

/// An EPUB or MOBI book: its text in the reader's font and theme, with
/// pictures, links, contents, search and highlights.
class EbookScreen extends ConsumerWidget {
  const new({
    required this.bookId,
    required this.title,
    required this.format,
    this.initialBlockId,
    super.key,
  });

  final String bookId;
  final String title;
  final BookFormat format;

  /// Start at this block (from the highlights list) instead of the saved
  /// position.
  final String? initialBlockId;

  Future<void> _showHighlights(
    BuildContext context,
    WidgetRef ref,
    EbookDocument? doc,
  ) async {
    final list = await ref
        .read(annotationRepositoryProvider)
        .list(bookId, ReadingView.ebook);
    if (!context.mounted) return;
    await showAnnotationList(
      context,
      list,
      location: (a) =>
          doc?.sectionTitle(ebookBlockIndex(doc, a.blockId)) ?? title,
      onOpen: (a) {
        if (a.orphaned) {
          unawaited(showAnnotationSheet(context, ref, a));
          return;
        }
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => EbookScreen(
              bookId: bookId,
              title: title,
              format: format,
              initialBlockId: a.blockId,
            ),
          ),
        );
      },
    );
  }

  /// The texts of the blocks from [from] on; pictures, tables and rules
  /// have none.
  static List<RsvpPassage> _texts(EbookDocument? doc, int from) => [
    for (final (i, b) in (doc?.blocks ?? const <EbookBlock>[]).indexed)
      if (i >= from && b.hasText) (block: i, text: b.text),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final doc = ref.watch(ebookDocumentProvider((bookId, format)));
    final saved = initialBlockId == null
        ? ref.watch(_savedPosition(bookId))
        : const AsyncData<ReadingPosition?>(null);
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
            icon: Icons.toc,
            label: l10n.tableOfContents,
            onSelected: () => actions.contents?.call(),
          ),
          MenuEntry(
            icon: Icons.bookmarks_outlined,
            label: l10n.highlights,
            onSelected: () => _showHighlights(context, ref, doc.value),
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
            initialIndex: ebookBlockIndex(
              doc,
              initialBlockId ?? position?.blockId,
            ),
          ),
        (AsyncData(value: null), _) || (AsyncError(), _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(l10n.ebookUnavailable, textAlign: TextAlign.center),
          ),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

/// What the app bar needs from the block list once the book is shown.
class _Actions {
  VoidCallback? search;
  VoidCallback? contents;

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
  final EbookDocument doc;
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

  /// Block at the scroll origin; jumps (links, contents, search) move it.
  late int _start = widget.initialIndex.clamp(0, _blocks.length);

  /// Block at the top of the viewport, for the fast-scroll thumb.
  late int _top = _start;

  /// Block last saved as the reading position; handed to every new
  /// [_Actions], since the screen makes one on each build.
  late int _here = _start;

  /// The search hit marked in its block.
  SearchHit? _found;

  /// The last search with its hits, for stepping from match to match.
  late final _session = SearchSession(
    (query) => Stream.fromIterable(searchEbook(widget.doc, query)),
  );

  List<EbookBlock> get _blocks => widget.doc.blocks;

  @override
  void initState() {
    super.initState();
    widget.actions.top = _start;
    unawaited(_reanchorHighlights());
  }

  @override
  void dispose() {
    for (final n in _selections.values) {
      n.dispose();
    }
    _session.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Shows block [index] at the top and remembers it as the position.
  void _jumpTo(int index) {
    if (_blocks.isEmpty) return;
    final i = index.clamp(0, _blocks.length - 1);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _start = i;
      _top = i;
    });
    _save(i);
  }

  String _sectionOf(int index) =>
      widget.doc.sectionTitle(index) ?? widget.title;

  Future<void> _search() async {
    final doc = widget.doc;
    final hit = await SearchScreen.show(
      context,
      initialQuery: _session.query,
      search: _session.run,
      // An eBook has no pages; hits are named after their chapter.
      hitLabel: (hit) => _sectionOf(ebookBlockIndex(doc, hit.blockId)),
    );
    if (hit == null || !mounted) return;
    _session.select(hit);
    _show(hit);
  }

  /// Marks [hit] in its block and jumps there.
  void _show(SearchHit? hit) {
    if (hit == null) return;
    setState(() => _found = hit);
    _jumpTo(ebookBlockIndex(widget.doc, hit.blockId));
  }

  void _closeSearch() => setState(() {
    _session.close();
    _found = null;
  });

  Future<void> _contents() async {
    final l10n = AppLocalizations.of(context);
    final toc = widget.doc.toc;
    final index = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        if (toc.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Text(l10n.noTableOfContents),
          );
        }
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.95,
          builder: (context, controller) => ListView(
            controller: controller,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  l10n.tableOfContents,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              for (final entry in toc)
                ListTile(
                  contentPadding: EdgeInsetsDirectional.only(
                    start: 16 + 16.0 * entry.depth.clamp(0, 4),
                    end: 16,
                  ),
                  title: Text(entry.title),
                  onTap: () => Navigator.of(context).pop(entry.blockIndex),
                ),
            ],
          ),
        );
      },
    );
    if (index == null || !mounted) return;
    _jumpTo(index);
  }

  /// Links inside the book jump to their target; web links open in the
  /// browser (the app itself loads nothing).
  Future<void> _openLink(String link) async {
    if (link.startsWith('#')) {
      final index = widget.doc.indexOfLink(link);
      if (index != null) {
        _jumpTo(index);
        return;
      }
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

  /// Moves highlights made with another parser version to where their
  /// quote is now; unknown quotes are kept as orphaned.
  Future<void> _reanchorHighlights() async {
    final repository = ref.read(annotationRepositoryProvider);
    final blocks = [
      for (var i = 0; i < _blocks.length; i++)
        if (_blocks[i].hasText) (id: ebookBlockId(i), text: _blocks[i].text),
    ];
    for (final a in await repository.list(widget.bookId, ReadingView.ebook)) {
      if (a.engineVersion == ebookParserVersion && !a.orphaned) continue;
      final found = reanchorInBlocks(
        blocks,
        Anchor(
          blockId: a.blockId ?? '',
          start: a.start,
          end: a.end,
          quote: a.quote,
          prefix: a.prefix,
          suffix: a.suffix,
        ),
      );
      await repository.updateAnchor(
        a.id,
        engineVersion: ebookParserVersion,
        orphaned: found == null,
        blockId: found?.blockId,
        page: found == null ? null : 1,
        start: found?.start,
        end: found?.end,
      );
    }
  }

  void _mark(int block, int start, int end) =>
      unawaited(_highlight({block: (start, end)}));

  /// Per block, the notifier that reports the selection inside its text.
  final _selections = <int, SelectionListenerNotifier>{};

  /// The selected text, for speed reading it.
  String _selected = '';

  /// The selected range of each block that has a selection, with offsets
  /// in its block text.
  Map<int, (int, int)> _selectedRanges() => {
    for (final MapEntry(key: block, value: n) in _selections.entries)
      if (n.registered)
        if (n.selection.range case final range?
            when range.startOffset != range.endOffset)
          block: (
            min(range.startOffset, range.endOffset),
            max(range.startOffset, range.endOffset),
          ),
  };

  /// Saves one highlight per block in [ranges], all with the same note.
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
      final id = ebookBlockId(index);
      final blockText = _blocks[index].text;
      final anchor = anchorFromSelection(
        blockId: id,
        text: blockText,
        start: start.clamp(0, blockText.length),
        end: end.clamp(0, blockText.length),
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
          engineVersion: ebookParserVersion,
          note: text == null || text.trim().isEmpty ? null : text.trim(),
        ),
      );
    }
  }

  /// Speed reads from the start of the selection [ranges] to the end.
  void _speedReadFrom(Map<int, (int, int)> ranges) {
    final block = ranges.keys.reduce(min);
    unawaited(
      speedReadPassages(
        context,
        title: widget.title,
        passages: EbookScreen._texts(widget.doc, block),
        offset: ranges[block]!.$1,
        onStop: _jumpTo,
        onMark: _mark,
      ),
    );
  }

  /// The toolbar of a selection: highlight, note, speed reading, then the
  /// standard entries (Android hides trailing items behind ⋮).
  Widget _toolbar(
    BuildContext context,
    SelectableRegionState state, {
    required bool speedReading,
  }) {
    final l10n = AppLocalizations.of(context);
    final ranges = _selectedRanges();
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: state.contextMenuAnchors,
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
    if (best != null) {
      _save(best);
      if (best != _top) setState(() => _top = best!);
    }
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
              blockId: ebookBlockId(index),
              progress: ebookProgress(index: index, count: _blocks.length),
            ),
          ),
    );
  }

  Widget _item(
    int index,
    MarkdownStyle style,
    List<Annotation> highlights,
    Color foundColor,
  ) {
    final block = _blocks[index];
    final id = ebookBlockId(index);
    final found = _found?.blockId == id ? _found?.match : null;
    return Padding(
      key: _itemKeys.putIfAbsent(index, GlobalKey.new),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: EbookBlockView(
        block: block,
        style: style,
        onLink: _openLink,
        image: block.image == null ? null : widget.doc.images[block.image],
        marks: [
          for (final a in highlights)
            if (a.blockId == id && !a.orphaned)
              (
                start: a.start,
                end: a.end,
                color: Color(a.color.argb).withValues(alpha: 0.55),
                onTap: () => unawaited(showAnnotationSheet(context, ref, a)),
              ),
          if (found != null)
            (
              start: found.start,
              end: found.end,
              color: foundColor,
              onTap: null,
            ),
        ],
        selection: block.hasText
            ? _selections.putIfAbsent(index, SelectionListenerNotifier.new)
            : null,
      ),
    );
  }

  double get _fraction => _blocks.length < 2 ? 0 : _top / (_blocks.length - 1);

  int _indexAt(double fraction) => (fraction * (_blocks.length - 1)).round();

  @override
  Widget build(BuildContext context) {
    widget.actions
      ..top = _here
      ..search = _search
      ..jumpTo = _jumpTo
      ..contents = _contents
      ..mark = _mark;
    final settings =
        ref.watch(readerSettingsProvider).value ?? ReaderSettings.defaults;
    final style = MarkdownStyle.of(context, settings);
    final highlights =
        ref.watch(_highlightsProvider(widget.bookId)).value ??
        const <Annotation>[];
    final foundColor = Theme.of(context).colorScheme.tertiary
        .withValues(alpha: 0.4);
    final speedReading = watchSpeedReading(ref);
    final start = _start;
    // Two slivers around a centre: the list starts at [start] without
    // measuring the (variable) heights of the blocks before it.
    final list = SelectionArea(
      onSelectionChanged: (content) => _selected = content?.plainText ?? '',
      contextMenuBuilder: (context, state) =>
          _toolbar(context, state, speedReading: speedReading),
      child: NotificationListener<ScrollEndNotification>(
        onNotification: _onScrollEnd,
        child: CustomScrollView(
          key: _viewportKey,
          controller: _scroll,
          center: _centerKey,
          slivers: [
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) =>
                    _item(start - 1 - i, style, highlights, foundColor),
                childCount: start,
              ),
            ),
            SliverPadding(
              key: _centerKey,
              padding: const EdgeInsets.only(top: 16, bottom: 32),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) =>
                      _item(start + i, style, highlights, foundColor),
                  childCount: _blocks.length - start,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    String percent(double f) => '${(f * 100).round()} %';
    final view = _blocks.length < 2
        ? list
        : FastScrollThumb(
            fraction: _fraction,
            label: percent,
            dragLabel: (f) => '${percent(f)} · ${_sectionOf(_indexAt(f))}',
            onDrag: (f) {
              final i = _indexAt(f);
              if (i != _start) _jumpTo(i);
            },
            child: list,
          );
    final index = _session.index;
    if (index == null) return view;
    return Column(
      children: [
        Expanded(child: view),
        SearchHitBar(
          index: index,
          count: _session.hits.length,
          onPrevious: () => _show(_session.previous()),
          onNext: () => _show(_session.next()),
          onOpenList: _search,
          onClose: _closeSearch,
        ),
      ],
    );
  }
}
