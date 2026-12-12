import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Switch;
import 'package:unpaged/core/database/app_database.dart';
import 'package:unpaged/core/files/book_format.dart';
import 'package:unpaged/features/markdown/presentation/markdown_screen.dart';
import 'package:unpaged/features/settings/data/experimental_settings_repository.dart';

import '../../helpers/menu.dart';
import '../../helpers/test_app.dart';
import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() => env = TestEnv());
  tearDown(() => env.dispose());

  testWidgets('speed reading is switched on under Experimental', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await env.db
          .into(env.db.books)
          .insert(
            BooksCompanion.insert(
              id: 'abc',
              title: 'Notes',
              pageCount: 0,
              importedAt: DateTime.utc(2026),
              format: const Value(BookFormat.markdown),
              reflowStatus: const Value(ReflowStatus.done),
            ),
          );
      await env.store.write(
        'abc',
        Uint8List.fromList(utf8.encode('Some text.')),
        BookFormat.markdown,
      );
    });
    await tester.pumpWidget(
      buildTestApp(
        overrides: env.overrides,
        home: const MarkdownScreen(bookId: 'abc', title: 'Notes'),
      ),
    );
    await settleIo(tester);

    await chooseFromMenu(tester, 'Reading settings');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Speed reading (RSVP)'));
    await tester.pumpAndSettle();
    expect(find.text('Experimental'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);

    await tester.tap(find.text('Speed reading (RSVP)'));
    await settleIo(tester);

    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    final saved = await tester.runAsync(
      () => ExperimentalSettingsRepository(env.db).load(),
    );
    expect(saved?.speedReading, isTrue);

    // The sheet is closed; the menu now offers speed reading.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    expect(find.text('Speed read'), findsOneWidget);
    await env.unmount(tester);
  });
}
