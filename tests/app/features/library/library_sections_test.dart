import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/core/database/app_database.dart';
import 'package:unpaged/core/files/book_format.dart';
import 'package:unpaged/features/library/domain/library_sections.dart';

Book _book(String id, DateTime imported, {String? author}) => Book(
  id: id,
  title: 'Title $id',
  pageCount: 1,
  importedAt: imported,
  reflowStatus: ReflowStatus.done,
  reflowProgress: 1,
  format: BookFormat.pdf,
  author: author,
);

void main() {
  final now = DateTime(2026, 12, 14, 12);

  test('books are sorted by when they were last read or imported', () {
    final books = [
      _book('old', DateTime(2026, 3)),
      _book('new', DateTime(2026, 12, 13)),
      _book('read', DateTime(2026)),
    ];
    final sections = librarySections(
      books,
      lastRead: {'read': DateTime(2026, 12, 14, 9)},
      now: now,
    );

    expect(sections.first.kind, LibrarySectionKind.thisWeek);
    expect([for (final b in sections.first.books) b.id], ['read', 'new']);
    expect(sections.last.month, DateTime(2026, 3));
    expect([for (final b in sections.last.books) b.id], ['old']);
  });

  test('older books are grouped by month, newest month first', () {
    final books = [
      _book('a', DateTime(2026, 11, 2)),
      _book('b', DateTime(2026, 11, 20)),
      _book('c', DateTime(2025, 12, 31)),
      _book('d', DateTime(2026, 12)),
    ];
    final sections = librarySections(books, lastRead: const {}, now: now);

    expect(
      [for (final s in sections) s.month],
      [DateTime(2026, 12), DateTime(2026, 11), DateTime(2025, 12)],
    );
    expect([for (final b in sections[1].books) b.id], ['b', 'a']);
    expect(sections.every((s) => s.kind == LibrarySectionKind.month), isTrue);
  });

  test('the last seven days count as this week', () {
    final sections = librarySections(
      [
        _book('a', DateTime(2026, 12, 7, 13)),
        _book('b', DateTime(2026, 12, 7)),
      ],
      lastRead: const {},
      now: now,
    );

    expect(sections.first.kind, LibrarySectionKind.thisWeek);
    expect([for (final b in sections.first.books) b.id], ['a']);
    expect(sections.last.month, DateTime(2026, 12));
  });

  test('a small library shows every section open', () {
    final books = [
      for (var m = 1; m <= 5; m++) _book('$m', DateTime(2026, m, 3)),
    ];
    final sections = librarySections(books, lastRead: const {}, now: now);

    expect(sections.every((s) => s.expanded), isTrue);
  });

  test('a long list folds older months away', () {
    final books = [
      for (var i = 0; i < 6; i++) _book('dec$i', DateTime(2026, 12, 1, i)),
      for (var i = 0; i < 6; i++) _book('nov$i', DateTime(2026, 11, 1, i)),
      for (var i = 0; i < 3; i++) _book('oct$i', DateTime(2026, 10, 1, i)),
      _book('sep', DateTime(2026, 9)),
    ];
    final sections = librarySections(books, lastRead: const {}, now: now);

    // Sections open until at least ten books are shown.
    expect([for (final s in sections) s.expanded], [true, true, false, false]);
  });

  test('a search finds title or author in every section, all open', () {
    final books = [
      for (var i = 0; i < 12; i++) _book('x$i', DateTime(2026, 12, 1, i)),
      _book('physics', DateTime(2025), author: 'Rovelli, Carlo'),
    ];
    final byAuthor = librarySections(
      books,
      lastRead: const {},
      now: now,
      query: 'rovelli',
    );
    expect(
      [for (final s in byAuthor) ...s.books.map((b) => b.id)],
      ['physics'],
    );
    expect(byAuthor.single.expanded, isTrue);

    final byTitle = librarySections(
      books,
      lastRead: const {},
      now: now,
      query: ' TITLE X1',
    );
    expect(
      [for (final s in byTitle) ...s.books.map((b) => b.id)],
      ['x11', 'x10', 'x1'],
    );
  });
}
