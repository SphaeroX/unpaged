import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/core/database/app_database.dart';
import 'package:unpaged/core/files/book_file_store.dart';
import 'package:unpaged/core/files/book_format.dart';
import 'package:unpaged/core/files/pdf_picker.dart';
import 'package:unpaged/core/files/pdf_source.dart';
import 'package:unpaged/core/platform/incoming_pdf_channel.dart';
import 'package:unpaged/core/widgets/app_bar_actions.dart';
import 'package:unpaged/features/ebook/presentation/ebook_screen.dart';
import 'package:unpaged/features/import/domain/import_service.dart';
import 'package:unpaged/features/library/domain/library_sections.dart';
import 'package:unpaged/features/markdown/presentation/markdown_screen.dart';
import 'package:unpaged/features/progress/data/reading_position_repository.dart';
import 'package:unpaged/features/progress/domain/reading_position.dart';
import 'package:unpaged/features/reader/presentation/reader_screen.dart';
import 'package:unpaged/features/reflow/domain/reflow_scheduler.dart';
import 'package:unpaged/features/settings/presentation/settings_screen.dart';
import 'package:unpaged/features/viewer/presentation/viewer_screen.dart';
import 'package:unpaged/l10n/gen/app_localizations.dart';

final booksProvider = StreamProvider<List<Book>>(
  (ref) => ref.watch(databaseProvider).watchBooks(),
);

/// Start screen: imported books (PDFs, Markdown files and eBooks) grouped
/// by when they were last read, with search, import button and delete.
class LibraryScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  StreamSubscription<PdfSource>? _incoming;
  final _search = TextEditingController();

  /// Text searched for in titles and authors.
  String _query = '';

  /// Sections opened or folded by hand, against how they start.
  final _toggled = <String>{};

  @override
  void initState() {
    super.initState();
    final channel = ref.read(incomingPdfChannelProvider);
    _incoming = channel.received.listen(_import);
    // Resume interrupted runs and recompute results of older engines.
    unawaited(ref.read(reflowSchedulerProvider).start());
    unawaited(channel.initial().then((s) => s == null ? null : _import(s)));
  }

  @override
  void dispose() {
    unawaited(_incoming?.cancel());
    _search.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final source = await ref.read(pdfPickerProvider).pickPdf();
    if (source != null) await _import(source);
  }

  Future<void> _import(PdfSource source) async {
    final result = await ref.read(importServiceProvider).importFile(source);
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    void say(String message) =>
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
    switch (result) {
      case ImportSuccess(:final book):
        // Only PDFs are prepared for the eBook view.
        if (book.format == BookFormat.pdf) {
          ref.read(reflowSchedulerProvider).enqueue(book.id);
        }
        await _open(book);
      case ImportDuplicate(:final book):
        say(
          book.format == BookFormat.pdf
              ? l10n.alreadyInLibrary
              : l10n.documentAlreadyInLibrary,
        );
        await _open(book);
      case ImportFailure(:final format, :final drm):
        say(switch (format) {
          BookFormat.pdf => l10n.pdfOpenError,
          BookFormat.markdown => l10n.markdownOpenError,
          BookFormat.epub ||
          BookFormat.mobi => drm ? l10n.ebookDrmError : l10n.ebookOpenError,
        });
    }
  }

  /// Continues where reading stopped, in the view used last.
  Future<void> _open(Book book) async {
    if (book.format == BookFormat.markdown) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MarkdownScreen(bookId: book.id, title: book.title),
        ),
      );
      return;
    }
    if (book.format.isEbook) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => EbookScreen(
            bookId: book.id,
            title: book.title,
            format: book.format,
          ),
        ),
      );
      return;
    }
    final path = ref.read(bookFileStoreProvider).fileFor(book.id).path;
    final last = await ref
        .read(readingPositionRepositoryProvider)
        .lastUsed(book.id);
    if (!mounted) return;
    final ebook =
        last?.view == ReadingView.ebook &&
        book.reflowStatus == ReflowStatus.done;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ebook
            ? ReaderScreen(bookId: book.id, title: book.title)
            : ViewerScreen(
                path: path,
                title: book.title,
                bookId: book.id,
                initialPage: last?.view == ReadingView.original
                    ? last!.page
                    : 1,
              ),
      ),
    );
  }

  Future<void> _confirmDelete(Book book) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteConfirmTitle(book.title)),
        content: Text(
          book.format == BookFormat.pdf
              ? l10n.deleteConfirmBody
              : l10n.deleteConfirmBodyFile,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.deleteBook),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      await ref.read(importServiceProvider).deleteBook(book.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final books = ref.watch(booksProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [const SettingsButton(), ...appBarActions([])],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _pick,
        icon: const Icon(Icons.file_open),
        label: Text(l10n.openFile),
      ),
      body: books.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (books) => books.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(l10n.libraryEmpty, textAlign: TextAlign.center),
                ),
              )
            : _sections(context, books),
      ),
    );
  }

  /// Search field and the books grouped by when they were last read.
  Widget _sections(BuildContext context, List<Book> books) {
    final l10n = AppLocalizations.of(context);
    final sections = librarySections(
      books,
      lastRead: ref.watch(lastReadProvider).value ?? const {},
      now: DateTime.now(),
      query: _query,
    );
    final progress = ref.watch(readingProgressProvider).value;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final items = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: TextField(
          controller: _search,
          onChanged: (text) => setState(() => _query = text),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: l10n.searchLibrary,
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: l10n.clearSearch,
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() {
                      _search.clear();
                      _query = '';
                    }),
                  ),
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        ),
      ),
      if (sections.isEmpty)
        Padding(
          padding: const EdgeInsets.all(24),
          child: Text(l10n.libraryNoMatches, textAlign: TextAlign.center),
        ),
      for (final section in sections)
        ...() {
          final key = section.month?.toIso8601String() ?? 'week';
          final open =
              _query.trim().isNotEmpty ||
              (_toggled.contains(key) ? !section.expanded : section.expanded);
          final name = switch (section.kind) {
            LibrarySectionKind.thisWeek => l10n.thisWeek,
            LibrarySectionKind.month => DateFormat.yMMMM(
              locale,
            ).format(section.month!),
          };
          return [
            _SectionHeader(
              name: name,
              count: section.books.length,
              open: open,
              onTap: () => setState(() {
                if (!_toggled.remove(key)) _toggled.add(key);
              }),
            ),
            if (open)
              for (final book in section.books)
                ListTile(
                  leading: Icon(switch (book.format) {
                    BookFormat.pdf => Icons.picture_as_pdf_outlined,
                    BookFormat.markdown => Icons.article_outlined,
                    BookFormat.epub ||
                    BookFormat.mobi => Icons.menu_book_outlined,
                  }),
                  title: Text(book.title),
                  subtitle: _BookStatus(
                    book: book,
                    progress: progress?[book.id],
                  ),
                  onTap: () => _open(book),
                  trailing: IconButton(
                    tooltip: l10n.deleteBook,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _confirmDelete(book),
                  ),
                ),
          ];
        }(),
    ];
    return ListView(
      padding: const EdgeInsets.only(bottom: 88),
      children: items,
    );
  }
}

/// Name of a group of books with their number; tapping folds it.
class _SectionHeader extends StatelessWidget {
  const new({
    required this.name,
    required this.count,
    required this.open,
    required this.onTap,
  });

  final String name;
  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                name,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            Text('$count', style: theme.textTheme.bodySmall),
            const SizedBox(width: 4),
            Icon(open ? Icons.expand_less : Icons.expand_more, size: 20),
          ],
        ),
      ),
    );
  }
}

/// Page count (or author and format) plus the state of the eBook
/// preparation.
class _BookStatus extends StatelessWidget {
  const new({required this.book, this.progress});

  final Book book;

  /// Reading progress 0..1, if the book was opened before.
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final read = progress;
    // Markdown files and eBooks have no pages and need no preparation.
    final markdown = book.format != BookFormat.pdf;
    final kind = switch (book.format) {
      BookFormat.pdf => l10n.pageCount(book.pageCount),
      BookFormat.markdown => l10n.markdownLabel,
      BookFormat.epub => [?book.author, l10n.epubLabel].join(' · '),
      BookFormat.mobi => [?book.author, l10n.mobiLabel].join(' · '),
    };
    final pages = read == null
        ? kind
        : '$kind · ${l10n.readProgress((read * 100).round())}';
    final status = markdown
        ? null
        : switch (book.reflowStatus) {
            ReflowStatus.running => l10n.reflowRunning(
              (book.reflowProgress * 100).round(),
            ),
            ReflowStatus.failed => l10n.reflowFailed,
            ReflowStatus.noText => l10n.reflowNoText,
            ReflowStatus.pending || ReflowStatus.done => null,
          };
    final running = !markdown && book.reflowStatus == ReflowStatus.running;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(status == null ? pages : '$pages · $status'),
        if (running)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: LinearProgressIndicator(value: book.reflowProgress),
          ),
      ],
    );
  }
}
