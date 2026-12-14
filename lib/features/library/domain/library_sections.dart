import 'package:unpaged/core/database/app_database.dart';

enum LibrarySectionKind { thisWeek, month }

/// A group of books on the start screen: those read in the last seven
/// days, or those last read in one calendar month.
class LibrarySection {
  const new({
    required this.kind,
    required this.books,
    required this.expanded,
    this.month,
  });

  final LibrarySectionKind kind;

  /// First day of the month for [LibrarySectionKind.month].
  final DateTime? month;

  /// Most recently read first.
  final List<Book> books;

  /// Whether the section starts open; older months start folded away.
  final bool expanded;
}

/// Sections are opened until at least this many books show.
const librarySectionsOpenBooks = 10;

/// Groups [books] by when they were last read ([lastRead], by book id) or
/// else imported, most recent first: the last seven days before [now],
/// then one section per month. Only books whose title or author contains
/// [query] are kept (case ignored); while searching, every section is
/// open. Otherwise sections are open until [librarySectionsOpenBooks]
/// books show, and older ones start folded away.
List<LibrarySection> librarySections(
  List<Book> books, {
  required Map<String, DateTime> lastRead,
  required DateTime now,
  String query = '',
}) {
  DateTime activity(Book b) {
    final read = lastRead[b.id];
    final imported = b.importedAt.toLocal();
    if (read == null) return imported;
    final local = read.toLocal();
    return local.isAfter(imported) ? local : imported;
  }

  final needle = query.trim().toLowerCase();
  final searching = needle.isNotEmpty;
  bool matches(Book b) =>
      b.title.toLowerCase().contains(needle) ||
      (b.author?.toLowerCase().contains(needle) ?? false);

  final sorted = [
    for (final b in books)
      if (!searching || matches(b)) (book: b, at: activity(b)),
  ]..sort((a, b) => b.at.compareTo(a.at));

  final weekStart = now.subtract(const Duration(days: 7));
  final week = <Book>[];
  final months = <DateTime, List<Book>>{};
  for (final (:book, :at) in sorted) {
    if (!at.isBefore(weekStart)) {
      week.add(book);
    } else {
      months.putIfAbsent(DateTime(at.year, at.month), () => []).add(book);
    }
  }

  final sections = <LibrarySection>[];
  var shown = 0;
  bool open(int count) {
    final expanded = searching || shown < librarySectionsOpenBooks;
    if (expanded) shown += count;
    return expanded;
  }

  if (week.isNotEmpty) {
    sections.add(
      LibrarySection(
        kind: LibrarySectionKind.thisWeek,
        books: week,
        expanded: open(week.length),
      ),
    );
  }
  for (final MapEntry(key: month, value: list) in months.entries) {
    sections.add(
      LibrarySection(
        kind: LibrarySectionKind.month,
        month: month,
        books: list,
        expanded: open(list.length),
      ),
    );
  }
  return sections;
}
