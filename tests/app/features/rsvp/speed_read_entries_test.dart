import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reflow_engine/reflow_engine.dart';
import 'package:unpaged/core/database/app_database.dart';
import 'package:unpaged/core/files/book_format.dart';
import 'package:unpaged/features/annotations/data/annotation_repository.dart';
import 'package:unpaged/features/ebook/domain/ebook_parser.dart';
import 'package:unpaged/features/ebook/presentation/ebook_screen.dart';
import 'package:unpaged/features/markdown/presentation/markdown_screen.dart';
import 'package:unpaged/features/progress/data/reading_position_repository.dart';
import 'package:unpaged/features/progress/domain/reading_position.dart';
import 'package:unpaged/features/reader/presentation/reader_screen.dart';
import 'package:unpaged/features/rsvp/presentation/rsvp_screen.dart';
import 'package:unpaged/features/settings/data/experimental_settings_repository.dart';
import 'package:unpaged/features/settings/domain/experimental_settings.dart';
import 'package:unpaged/features/settings/presentation/experimental_settings_controller.dart';

import '../../helpers/ebook_files.dart';
import '../../helpers/menu.dart';
import '../../helpers/selection.dart';
import '../../helpers/test_app.dart';
import '../../helpers/test_env.dart';

const _reflow = ReflowDocument(
  engineVersion: ReflowEngine.version,
  blocks: [
    ReflowBlock(
      id: 'p1b0',
      type: BlockType.heading,
      text: 'Intro',
      page: 1,
      box: BBox(0, 0, 1, 1),
      level: 1,
    ),
    ReflowBlock(
      id: 'p1b1',
      type: BlockType.figure,
      text: '',
      page: 1,
      box: BBox(0, 0, 1, 1),
    ),
    ReflowBlock(
      id: 'p1b2',
      type: BlockType.paragraph,
      text: 'The quick brown fox jumps.',
      page: 1,
      box: BBox(0, 0, 1, 1),
    ),
  ],
);

void main() {
  late TestEnv env;

  setUp(() => env = TestEnv());
  tearDown(() => env.dispose());

  Future<void> enableSpeedReading(WidgetTester tester) => tester.runAsync(
    () =>
        ExperimentalSettingsRepository(env.db)
            .save(ExperimentalSettings.defaults.copyWith(speedReading: true)),
  );

  Future<void> addBook(BookFormat format, {List<int>? bytes}) async {
    await env.db
        .into(env.db.books)
        .insert(
          BooksCompanion.insert(
            id: 'abc',
            title: 'Book',
            pageCount: format == BookFormat.pdf ? 1 : 0,
            importedAt: DateTime.utc(2026),
            format: Value(format),
            reflowStatus: const Value(ReflowStatus.done),
          ),
        );
    if (bytes != null) {
      await env.store.write('abc', Uint8List.fromList(bytes), format);
    }
  }

  Future<void> pump(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(
      buildTestApp(
        overrides: [
          ...env.overrides,
          ebookParserProvider.overrideWithValue(
            (bytes, format) async => parseEbook(bytes, format),
          ),
        ],
        home: home,
      ),
    );
    await settleIo(tester);
  }

  /// Steps [steps] words ahead in speed reading, then goes back.
  Future<void> readAndLeave(WidgetTester tester, int steps) async {
    for (var i = 0; i < steps; i++) {
      await tester.tap(find.byTooltip('Next word'));
    }
    await tester.pump();
    await tester.pageBack();
    await settleIo(tester);
  }

  Future<String?> savedBlock(WidgetTester tester) async {
    final position = await tester.runAsync(
      () => ReadingPositionRepository(env.db).load('abc', ReadingView.ebook),
    );
    return position?.blockId;
  }

  /// Steps [steps] words ahead, highlights the sentence there and goes
  /// back; gives the stored highlights as (block, start, end, quote).
  Future<List<(String?, int, int, String)>> markSentence(
    WidgetTester tester,
    int steps,
  ) async {
    for (var i = 0; i < steps; i++) {
      await tester.tap(find.byTooltip('Next word'));
    }
    await tester.pump();
    await tester.tap(find.byTooltip('Highlight sentence'));
    await settleIo(tester);
    await tester.pageBack();
    await settleIo(tester);
    final list = await tester.runAsync(
      () => AnnotationRepository(env.db).list('abc', ReadingView.ebook),
    );
    return [for (final a in list!) (a.blockId, a.start, a.end, a.quote)];
  }

  /// Reads from the beginning, steps [steps] words ahead and leaves; the
  /// app bar is then built anew (a setting changes), and speed reading
  /// starts again "From here".
  Future<void> leaveRebuildAndReadFromHere(
    WidgetTester tester,
    Type screen,
    int steps,
  ) async {
    await chooseFromMenu(tester, 'Speed read');
    await tester.pumpAndSettle();
    await tester.tap(find.text('From the beginning'));
    await settleIo(tester);
    await readAndLeave(tester, steps);
    await tester.runAsync(
      () =>
          ProviderScope.containerOf(tester.element(find.byType(screen)))
              .read(experimentalSettingsProvider.notifier)
              .change((s) => s.faster()),
    );
    await settleIo(tester);
    await chooseFromMenu(tester, 'Speed read');
    await tester.pumpAndSettle();
    await tester.tap(find.text('From here'));
    await settleIo(tester);
  }

  List<String> shownWords(WidgetTester tester) =>
      tester.widget<RsvpScreen>(find.byType(RsvpScreen)).words;

  /// Selects from character [start] to [end] of [text] (word by word).
  Future<void> selectInField(
    WidgetTester tester,
    String text,
    int start,
    int end,
  ) => selectWords(tester, text, start, toText: text, toIndex: end - 1);

  group('reflowed PDF', () {
    Future<void> open(WidgetTester tester) async {
      await tester.runAsync(() async {
        await addBook(BookFormat.pdf);
        await env.reflow.writeDocument('abc', _reflow);
      });
      await pump(tester, const ReaderScreen(bookId: 'abc', title: 'Book'));
    }

    testWidgets('speed reading is not offered while it is switched off', (
      tester,
    ) async {
      await open(tester);

      await tester.tap(find.byTooltip('More options'));
      await tester.pumpAndSettle();
      expect(find.text('Speed read'), findsNothing);

      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
      await selectInField(tester, 'The quick brown fox jumps.', 4, 9);
      expect(find.text('Speed read'), findsNothing);
      await env.unmount(tester);
    });

    testWidgets('from the beginning reads all text, skipping figures', (
      tester,
    ) async {
      await enableSpeedReading(tester);
      await open(tester);

      await chooseFromMenu(tester, 'Speed read');
      await tester.pumpAndSettle();
      await tester.tap(find.text('From the beginning'));
      await settleIo(tester);

      expect(shownWords(tester), [
        'Intro',
        'The',
        'quick',
        'brown',
        'fox',
        'jumps.',
      ]);
      await env.unmount(tester);
    });

    testWidgets('going back shows the block of the word reached', (
      tester,
    ) async {
      await enableSpeedReading(tester);
      await open(tester);
      await chooseFromMenu(tester, 'Speed read');
      await tester.pumpAndSettle();
      await tester.tap(find.text('From the beginning'));
      await settleIo(tester);

      await readAndLeave(tester, 2);

      expect(find.byType(RsvpScreen), findsNothing);
      expect(await savedBlock(tester), 'p1b2');
      await env.unmount(tester);
    });

    testWidgets('from here starts where speed reading stopped', (tester) async {
      await enableSpeedReading(tester);
      await open(tester);

      await leaveRebuildAndReadFromHere(tester, ReaderScreen, 2);

      expect(shownWords(tester).first, 'The');
      await env.unmount(tester);
    });

    testWidgets('the sentence being read can be highlighted', (tester) async {
      await enableSpeedReading(tester);
      await open(tester);
      await chooseFromMenu(tester, 'Speed read');
      await tester.pumpAndSettle();
      await tester.tap(find.text('From the beginning'));
      await settleIo(tester);

      expect(await markSentence(tester, 3), [
        ('p1b2', 0, 26, 'The quick brown fox jumps.'),
      ]);
      await env.unmount(tester);
    });

    testWidgets('a selection is read on its own', (tester) async {
      await enableSpeedReading(tester);
      await open(tester);

      await selectInField(tester, 'The quick brown fox jumps.', 4, 15);
      await tester.tap(find.text('Speed read'));
      await settleIo(tester);

      expect(shownWords(tester), ['quick', 'brown']);
      await env.unmount(tester);
    });

    testWidgets('a single selected word reads on from there', (tester) async {
      await enableSpeedReading(tester);
      await open(tester);

      await selectInField(tester, 'The quick brown fox jumps.', 4, 9);
      expect(find.text('Speed read'), findsNothing);
      await tester.tap(find.text('Speed read from here'));
      await settleIo(tester);

      expect(shownWords(tester), ['quick', 'brown', 'fox', 'jumps.']);
      await readAndLeave(tester, 1);
      expect(await savedBlock(tester), 'p1b2');
      await env.unmount(tester);
    });
  });

  group('EPUB', () {
    final epub = simpleEpub([
      '<h1>Kapitel</h1><p>Eins zwei drei.</p><p>Vier fünf.</p>',
    ]);

    testWidgets('from here starts at the top of the screen', (tester) async {
      await enableSpeedReading(tester);
      await tester.runAsync(() => addBook(BookFormat.epub, bytes: epub));
      await pump(
        tester,
        const EbookScreen(
          bookId: 'abc',
          title: 'Book',
          format: BookFormat.epub,
          initialBlockId: 'e1',
        ),
      );

      await chooseFromMenu(tester, 'Speed read');
      await tester.pumpAndSettle();
      await tester.tap(find.text('From here'));
      await settleIo(tester);

      expect(shownWords(tester), ['Eins', 'zwei', 'drei.', 'Vier', 'fünf.']);
      expect(tester.widget<RsvpScreen>(find.byType(RsvpScreen)).blocks, [
        1,
        1,
        1,
        2,
        2,
      ]);

      await readAndLeave(tester, 3);
      expect(await savedBlock(tester), 'e2');
      await env.unmount(tester);
    });

    testWidgets('from here starts where speed reading stopped', (tester) async {
      await enableSpeedReading(tester);
      await tester.runAsync(() => addBook(BookFormat.epub, bytes: epub));
      await pump(
        tester,
        const EbookScreen(
          bookId: 'abc',
          title: 'Book',
          format: BookFormat.epub,
        ),
      );

      await leaveRebuildAndReadFromHere(tester, EbookScreen, 4);

      expect(shownWords(tester), ['Vier', 'fünf.']);
      await env.unmount(tester);
    });

    testWidgets('the sentence being read can be highlighted', (tester) async {
      await enableSpeedReading(tester);
      await tester.runAsync(() => addBook(BookFormat.epub, bytes: epub));
      await pump(
        tester,
        const EbookScreen(
          bookId: 'abc',
          title: 'Book',
          format: BookFormat.epub,
          initialBlockId: 'e1',
        ),
      );
      await chooseFromMenu(tester, 'Speed read');
      await tester.pumpAndSettle();
      await tester.tap(find.text('From here'));
      await settleIo(tester);

      expect(await markSentence(tester, 4), [('e2', 0, 10, 'Vier fünf.')]);
      await env.unmount(tester);
    });

    testWidgets('a selection is read on its own', (tester) async {
      await enableSpeedReading(tester);
      await tester.runAsync(() => addBook(BookFormat.epub, bytes: epub));
      await pump(
        tester,
        const EbookScreen(
          bookId: 'abc',
          title: 'Book',
          format: BookFormat.epub,
        ),
      );

      await selectInField(tester, 'Eins zwei drei.', 5, 15);
      await tester.tap(find.text('Speed read'));
      await settleIo(tester);

      expect(shownWords(tester), ['zwei', 'drei.']);
      await env.unmount(tester);
    });

    testWidgets('a single selected word reads on from there', (tester) async {
      await enableSpeedReading(tester);
      await tester.runAsync(() => addBook(BookFormat.epub, bytes: epub));
      await pump(
        tester,
        const EbookScreen(
          bookId: 'abc',
          title: 'Book',
          format: BookFormat.epub,
        ),
      );

      await selectInField(tester, 'Eins zwei drei.', 5, 9);
      await tester.tap(find.text('Speed read from here'));
      await settleIo(tester);

      expect(shownWords(tester), ['zwei', 'drei.', 'Vier', 'fünf.']);
      await readAndLeave(tester, 2);
      expect(await savedBlock(tester), 'e2');
      await env.unmount(tester);
    });
  });

  group('Markdown', () {
    const source = '# Titel\n\nErster Absatz hier.\n\n- Punkt eins\n';

    Future<void> open(WidgetTester tester) async {
      await tester.runAsync(
        () => addBook(BookFormat.markdown, bytes: utf8.encode(source)),
      );
      await pump(tester, const MarkdownScreen(bookId: 'abc', title: 'Book'));
    }

    testWidgets('from the beginning reads the whole document', (tester) async {
      await enableSpeedReading(tester);
      await open(tester);

      await chooseFromMenu(tester, 'Speed read');
      await tester.pumpAndSettle();
      await tester.tap(find.text('From the beginning'));
      await settleIo(tester);

      expect(shownWords(tester), [
        'Titel',
        'Erster',
        'Absatz',
        'hier.',
        'Punkt',
        'eins',
      ]);

      await readAndLeave(tester, 4);
      expect(await savedBlock(tester), 'm2');
      await env.unmount(tester);
    });

    testWidgets('from here starts where speed reading stopped', (tester) async {
      await enableSpeedReading(tester);
      await open(tester);

      await leaveRebuildAndReadFromHere(tester, MarkdownScreen, 4);

      expect(shownWords(tester), ['Punkt', 'eins']);
      await env.unmount(tester);
    });

    testWidgets('the sentence being read can be highlighted', (tester) async {
      await enableSpeedReading(tester);
      await open(tester);
      await chooseFromMenu(tester, 'Speed read');
      await tester.pumpAndSettle();
      await tester.tap(find.text('From the beginning'));
      await settleIo(tester);

      expect(await markSentence(tester, 2), [
        ('m1', 0, 19, 'Erster Absatz hier.'),
      ]);
      await env.unmount(tester);
    });

    testWidgets('a single selected word reads on from there', (tester) async {
      await enableSpeedReading(tester);
      await open(tester);

      // The text fills the line; press on its first word.
      await tester.longPressAt(
        tester.getTopLeft(find.text('Erster Absatz hier.')) +
            const Offset(8, 8),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Speed read from here'));
      await settleIo(tester);

      expect(shownWords(tester), [
        'Erster',
        'Absatz',
        'hier.',
        'Punkt',
        'eins',
      ]);
      await env.unmount(tester);
    });
  });
}
