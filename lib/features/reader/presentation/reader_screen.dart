import 'dart:async';
import 'dart:io';
import 'dart:math' show max, min;

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show FutureProviderFamily, StreamProviderFamily;
import 'package:material_ui/material_ui.dart';
import 'package:reflow_engine/reflow_engine.dart';
import 'package:unpaged/core/database/app_database.dart';
import 'package:unpaged/core/files/book_file_store.dart';
import 'package:unpaged/core/widgets/app_bar_actions.dart';
import 'package:unpaged/core/widgets/fast_scroll_thumb.dart';
import 'package:unpaged/core/widgets/image_zoom_screen.dart';
import 'package:unpaged/features/annotations/data/annotation_repository.dart';
import 'package:unpaged/features/annotations/domain/annotation.dart';
import 'package:unpaged/features/annotations/domain/reanchor.dart';
import 'package:unpaged/features/annotations/presentation/annotation_sheets.dart';
import 'package:unpaged/features/markdown/domain/markdown_document.dart';
import 'package:unpaged/features/markdown/presentation/markdown_view.dart';
import 'package:unpaged/features/progress/data/reading_position_repository.dart';
import 'package:unpaged/features/progress/domain/reading_position.dart';
import 'package:unpaged/features/reflow/data/reflow_store.dart';
import 'package:unpaged/features/reflow/domain/reflow_scheduler.dart';
import 'package:unpaged/features/rsvp/domain/rsvp.dart';
import 'package:unpaged/features/rsvp/presentation/speed_read_entries.dart';
import 'package:unpaged/features/search/domain/text_search.dart';
import 'package:unpaged/features/search/presentation/search_hit_bar.dart';
import 'package:unpaged/features/search/presentation/search_screen.dart';
import 'package:unpaged/features/search/presentation/search_session.dart';
import 'package:unpaged/features/settings/domain/reader_settings.dart';
import 'package:unpaged/features/settings/presentation/reader_settings_controller.dart';
import 'package:unpaged/features/settings/presentation/reader_settings_sheet.dart';
import 'package:unpaged/features/share/presentation/share_menu.dart';
import 'package:unpaged/features/viewer/presentation/viewer_screen.dart';
import 'package:unpaged/l10n/gen/app_localizations.dart';

/// The stored reflow document of a book; `null` if missing or damaged.
final FutureProviderFamily<ReflowDocument?, String> reflowDocumentProvider =
    FutureProvider.autoDispose.family<ReflowDocument?, String>(
      (ref, bookId) => ref.watch(reflowStoreProvider).readDocument(bookId),
    );

/// eBook highlights of a book.
final StreamProviderFamily<List<Annotation>, String> _ebookHighlightsProvider =
    StreamProvider.autoDispose.family<List<Annotation>, String>(
      (ref, bookId) => ref
          .watch(annotationRepositoryProvider)
          .watch(bookId, ReadingView.ebook),
    );

/// The saved eBook position of a book, if any.
final FutureProviderFamily<ReadingPosition?, String> _savedEbookPosition =
    FutureProvider.autoDispose.family<ReadingPosition?, String>(
      (ref, bookId) => ref
          .watch(readingPositionRepositoryProvider)
          .load(bookId, ReadingView.ebook),
    );

/// eBook mode: the reflowed text with zoomable crops for non-text regions.
class ReaderScreen extends ConsumerWidget {
  const new({
    required this.bookId,
    required this.title,
    this.initialPage,
    this.initialBlockId,
    super.key,
  });

  final String bookId;
  final String title;

  /// Start at this block (from the highlights list); wins over the page.
  final String? initialBlockId;

  /// Start at the first block of this page (switching from the original);
  /// `null` resumes at the saved position.
  final int? initialPage;

  Future<void> _prepareAgain(WidgetRef ref) async {
    final db = ref.read(databaseProvider);
    await (db.update(db.books)..where((b) => b.id.equals(bookId))).write(
      const BooksCompanion(
        reflowStatus: Value(ReflowStatus.pending),
        reflowProgress: Value(0),
      ),
    );
    ref.read(reflowSchedulerProvider).enqueue(bookId);
  }

  /// The texts of the blocks from [from] on; regions have none.
  static List<RsvpPassage> _texts(ReflowDocument? doc, int from) => [
    for (final (i, b) in (doc?.blocks ?? const <ReflowBlock>[]).indexed)
      if (i >= from && !b.type.isRegion) (block: i, text: b.text),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final doc = ref.watch(reflowDocumentProvider(bookId));
    final saved = initialPage == null && initialBlockId == null
        ? ref.watch(_savedEbookPosition(bookId))
        : const AsyncData<ReadingPosition?>(null);
    final current = _CurrentBlock();
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: appBarActions([
          MenuEntry(
            icon: Icons.search,
            label: l10n.search,
            onSelected: () => current.search?.call(),
          ),
          MenuEntry(
            icon: Icons.bookmarks_outlined,
            label: l10n.highlights,
            onSelected: () async {
              final list = await ref
                  .read(annotationRepositoryProvider)
                  .list(bookId, ReadingView.ebook);
              if (!context.mounted) return;
              await showAnnotationList(
                context,
                list,
                onOpen: (a) {
                  if (a.orphaned) {
                    unawaited(showAnnotationSheet(context, ref, a));
                    return;
                  }
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(
                      builder: (_) => ReaderScreen(
                        bookId: bookId,
                        title: title,
                        initialBlockId: a.blockId,
                      ),
                    ),
                  );
                },
              );
            },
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
            fromHere: () => _texts(doc.value, current.index),
            fromStart: () => _texts(doc.value, 0),
            onStop: (block) => current.jumpTo?.call(block),
            onMark: (block, start, end) =>
                current.mark?.call(block, start, end),
          ),
          MenuEntry(
            icon: Icons.picture_as_pdf_outlined,
            label: l10n.switchToOriginal,
            onSelected: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => ViewerScreen(
                  path: ref.read(bookFileStoreProvider).fileFor(bookId).path,
                  title: title,
                  bookId: bookId,
                  initialPage: current.page ?? initialPage ?? 1,
                ),
              ),
            ),
          ),
          ...pdfShareEntries(
            context,
            ref,
            path: ref.read(bookFileStoreProvider).fileFor(bookId).path,
            title: title,
          ),
        ]),
      ),
      body: switch ((doc, saved)) {
        (AsyncData(value: final doc?), AsyncData(value: final position)) =>
          _BlockList(
            bookId: bookId,
            title: title,
            doc: doc,
            current: current,
            initialIndex: initialBlockId != null
                ? resolveBlockIndex(
                    doc,
                    blockId: initialBlockId,
                    page: initialPage ?? 1,
                  )
                : initialPage != null
                ? blockIndexForPage(doc, initialPage!)
                : position == null
                ? 0
                : resolveBlockIndex(
                    doc,
                    blockId: position.blockId,
                    page: position.page,
                  ),
          ),
        (AsyncData(value: null), _) ||
        (AsyncError(), _) => _Unavailable(onPrepare: () => _prepareAgain(ref)),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

/// Shared between the app bar and the block list: the page at the top of
/// the reader (for switching to the original view) and the search, which
/// the block list provides once the document is shown.
class _CurrentBlock {
  int? page;

  /// Index of the block at the top, for speed reading from there.
  int index = 0;
  VoidCallback? search;

  /// Shows a block at the top, for example where speed reading stopped.
  ValueChanged<int>? jumpTo;

  /// Highlights a range of a block's text (from speed reading).
  void Function(int block, int start, int end)? mark;
}

class _Unavailable extends StatelessWidget {
  const new({required this.onPrepare});

  final VoidCallback onPrepare;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.readerUnavailable, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onPrepare, child: Text(l10n.prepareAgain)),
          ],
        ),
      ),
    );
  }
}

class _BlockList extends ConsumerStatefulWidget {
  const new({
    required this.bookId,
    required this.title,
    required this.doc,
    required this.current,
    required this.initialIndex,
  });

  final String bookId;
  final String title;
  final ReflowDocument doc;
  final _CurrentBlock current;
  final int initialIndex;

  @override
  ConsumerState<_BlockList> createState() => _BlockListState();
}

class _BlockListState extends ConsumerState<_BlockList> {
  final _centerKey = UniqueKey();
  final GlobalKey<State<StatefulWidget>> _viewportKey = GlobalKey();
  final _itemKeys = <int, GlobalKey>{};
  final _scroll = ScrollController();

  /// Block at the scroll origin; jumps (fast scrolling, search) move it.
  late int _start = widget.initialIndex.clamp(0, _blocks.length);

  /// Block last saved as the reading position; handed to every new
  /// [_CurrentBlock], since the screen makes one on each build.
  late int _here = _start;

  /// Block at the top of the viewport, for the fast-scroll thumb.
  late int _top = _start;

  /// The search hit marked in its block.
  SearchHit? _found;

  /// The last search with its hits, for stepping from match to match.
  late final _session = SearchSession(
    (query) => Stream.fromIterable(searchBlocks(widget.doc, query)),
  );

  List<ReflowBlock> get _blocks => widget.doc.blocks;

  @override
  void initState() {
    super.initState();
    widget.current
      ..page = pageOfBlock(widget.doc, widget.initialIndex)
      ..index = _start;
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
    final i = index.clamp(0, _blocks.length - 1);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _start = i;
      _top = i;
    });
    _save(i);
  }

  Future<void> _search() async {
    final hit = await SearchScreen.show(
      context,
      initialQuery: _session.query,
      search: _session.run,
    );
    if (hit == null || !mounted) return;
    _session.select(hit);
    _show(hit);
  }

  /// Marks [hit] in its block and jumps there.
  void _show(SearchHit? hit) {
    if (hit == null) return;
    setState(() => _found = hit);
    _jumpTo(_blocks.indexWhere((b) => b.id == hit.blockId));
  }

  void _closeSearch() => setState(() {
    _session.close();
    _found = null;
  });

  double get _fraction => _blocks.length < 2 ? 0 : _top / (_blocks.length - 1);

  int _indexAt(double fraction) => (fraction * (_blocks.length - 1)).round();

  /// Moves eBook highlights made with another engine version to where
  /// their quote is now; unknown quotes are kept as orphaned.
  Future<void> _reanchorHighlights() async {
    final repository = ref.read(annotationRepositoryProvider);
    final doc = widget.doc;
    for (final a in await repository.list(widget.bookId, ReadingView.ebook)) {
      if (a.engineVersion == doc.engineVersion && !a.orphaned) continue;
      final found = reanchor(
        doc,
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
        engineVersion: doc.engineVersion,
        orphaned: found == null,
        blockId: found?.blockId,
        page: found == null
            ? null
            : doc.blocks.firstWhere((b) => b.id == found.blockId).page,
        start: found?.start,
        end: found?.end,
      );
    }
  }

  /// After the next layout, saves the block at the top of the viewport.
  bool _onScrollEnd(ScrollEndNotification _) {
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
      final bottom = y + box.size.height;
      if (bottom <= top) continue;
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
    final block = _blocks[index];
    widget.current
      ..page = block.page
      ..index = index;
    unawaited(
      ref
          .read(readingPositionRepositoryProvider)
          .save(
            widget.bookId,
            ReadingPosition(
              view: ReadingView.ebook,
              page: block.page,
              blockId: block.id,
              progress: ebookProgress(index: index, count: _blocks.length),
            ),
          ),
    );
  }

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
    for (final MapEntry(key: index, value: (start, end)) in ranges.entries) {
      final block = _blocks[index];
      final from = start.clamp(0, block.text.length);
      final to = end.clamp(from, block.text.length);
      if (block.text.substring(from, to).trim().isEmpty) continue;
      await _saveHighlight(
        ref,
        bookId: widget.bookId,
        block: block,
        engineVersion: widget.doc.engineVersion,
        start: from,
        end: to,
        note: text,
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
        passages: ReaderScreen._texts(widget.doc, block),
        offset: ranges[block]!.$1,
        onStop: _jumpTo,
        onMark: widget.current.mark,
      ),
    );
  }

  /// The toolbar of a selection: highlight, note, speed reading, then the
  /// standard entries (Android hides trailing items behind ⋮).
  Widget _toolbar(BuildContext context, SelectableRegionState state) {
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
          enabled: watchSpeedReading(ref),
          title: widget.title,
          selected: _selected,
          hideToolbar: state.hideToolbar,
          fromHere: ranges.isEmpty ? null : () => _speedReadFrom(ranges),
        ),
        ...state.contextMenuButtonItems,
      ],
    );
  }

  Widget _item(int index) {
    final block = _blocks[index];
    final key = _itemKeys.putIfAbsent(index, GlobalKey.new);
    final store = ref.read(reflowStoreProvider);
    return Padding(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: block.type.isRegion
          ? _Crop(
              key: ValueKey('crop-${block.id}'),
              file: store.cropFile(widget.bookId, block.id),
            )
          : _TextBlock(
              block: block,
              bookId: widget.bookId,
              found: _found?.blockId == block.id ? _found?.match : null,
              selection: _selections.putIfAbsent(
                index,
                SelectionListenerNotifier.new,
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    widget.current
      ..page = pageOfBlock(widget.doc, _here)
      ..index = _here
      ..search = _search
      ..jumpTo = _jumpTo
      ..mark = (block, start, end) => unawaited(
        _saveHighlight(
          ref,
          bookId: widget.bookId,
          block: _blocks[block],
          engineVersion: widget.doc.engineVersion,
          start: start,
          end: end,
        ),
      );
    final l10n = AppLocalizations.of(context);
    final start = _start;
    // Two slivers around a centre: the list starts at [start] without
    // measuring the (variable) heights of the blocks before it.
    final list = SelectionArea(
      onSelectionChanged: (content) => _selected = content?.plainText ?? '',
      contextMenuBuilder: _toolbar,
      child: NotificationListener<ScrollEndNotification>(
        onNotification: _onScrollEnd,
        child: CustomScrollView(
          key: _viewportKey,
          controller: _scroll,
          center: _centerKey,
          slivers: [
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) => _item(start - 1 - i),
                childCount: start,
              ),
            ),
            SliverPadding(
              key: _centerKey,
              padding: const EdgeInsets.only(top: 16, bottom: 32),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) => _item(start + i),
                  childCount: _blocks.length - start,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    int pageAt(double f) => _blocks[_indexAt(f)].page;
    final view = _blocks.length < 2
        ? list
        : FastScrollThumb(
            fraction: _fraction,
            label: (f) => '${pageAt(f)}',
            dragLabel: (f) => l10n.pageLabel(pageAt(f)),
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

/// A text block of the eBook view. It is selected through the
/// `SelectionArea` around the list, so a selection can run over several
/// blocks; [selection] reports the part inside this block.
class _TextBlock extends ConsumerWidget {
  const new({
    required this.block,
    required this.bookId,
    this.found,
    this.selection,
  });

  final ReflowBlock block;
  final String bookId;

  /// A search hit in this block, marked until the next search.
  final TextMatch? found;

  /// Reports the selection inside the block text.
  final SelectionListenerNotifier? selection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(readerSettingsProvider).value ?? ReaderSettings.defaults;
    final body = Theme.of(context).textTheme.bodyLarge!.copyWith(
      fontFamily: settings.font.family,
      fontSize: settings.fontSize,
      height: settings.lineHeight,
    );
    final size = settings.fontSize;
    final (style, padding) = switch (block.type) {
      BlockType.heading => (
        body.copyWith(
          fontSize: switch (block.level ?? 2) {
            1 => size * 1.45,
            2 => size * 1.25,
            _ => size * 1.1,
          },
          fontWeight: FontWeight.w700,
          height: 1.25,
        ),
        EdgeInsets.only(top: size, bottom: size * 0.4),
      ),
      BlockType.listItem => (
        body,
        EdgeInsets.only(left: size, bottom: size * 0.35),
      ),
      BlockType.caption => (
        body.copyWith(fontSize: size * 0.85, fontStyle: FontStyle.italic),
        EdgeInsets.only(bottom: size * 0.9),
      ),
      _ => (body, EdgeInsets.only(bottom: size * 0.7)),
    };
    final all =
        ref.watch(_ebookHighlightsProvider(bookId)).value ??
        const <Annotation>[];
    return Padding(
      padding: padding,
      child: MarkdownText(
        [MdInline(block.text)],
        style: MarkdownStyle.of(context, settings),
        onLink: (_) {},
        base: style,
        marks: [
          for (final a in all)
            if (a.blockId == block.id && !a.orphaned)
              (
                start: a.start,
                end: a.end,
                color: Color(a.color.argb).withValues(alpha: 0.55),
                onTap: () => unawaited(showAnnotationSheet(context, ref, a)),
              ),
          if (found case final f?)
            (
              start: f.start,
              end: f.end,
              color: Theme.of(context).colorScheme.tertiary
                  .withValues(alpha: 0.4),
              onTap: null,
            ),
        ],
        selection: selection,
      ),
    );
  }
}

class _Crop extends StatelessWidget {
  const new({required this.file, super.key});

  final File file;

  @override
  Widget build(BuildContext context) {
    final image = Image.file(
      file,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const SizedBox(
        height: 80,
        child: Center(child: Icon(Icons.broken_image_outlined)),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ImageZoomScreen(image: FileImage(file)),
          ),
        ),
        child: image,
      ),
    );
  }
}

/// Stores a highlight of [start] to [end] of [block]'s text.
Future<void> _saveHighlight(
  WidgetRef ref, {
  required String bookId,
  required ReflowBlock block,
  required int engineVersion,
  required int start,
  required int end,
  String? note,
}) {
  final anchor = anchorFromSelection(
    blockId: block.id,
    text: block.text,
    start: start,
    end: end,
  );
  return ref
      .read(annotationRepositoryProvider)
      .add(
        bookId,
        AnnotationDraft(
          view: ReadingView.ebook,
          page: block.page,
          blockId: block.id,
          start: anchor.start,
          end: anchor.end,
          quote: anchor.quote,
          prefix: anchor.prefix,
          suffix: anchor.suffix,
          engineVersion: engineVersion,
          note: note == null || note.trim().isEmpty ? null : note.trim(),
        ),
      );
}
