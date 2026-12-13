import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/core/database/app_database.dart';
import 'package:unpaged/core/files/book_format.dart';
import 'package:unpaged/features/markdown/presentation/markdown_screen.dart';
import 'package:unpaged/features/settings/data/experimental_settings_repository.dart';
import 'package:unpaged/features/settings/domain/experimental_settings.dart';

import '../../helpers/menu.dart';
import '../../helpers/test_app.dart';
import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() => env = TestEnv());
  tearDown(() => env.dispose());

  Future<void> openSettings(
    WidgetTester tester,
    ExperimentalSettings settings,
  ) async {
    await tester.runAsync(() async {
      await ExperimentalSettingsRepository(env.db).save(settings);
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
  }

  const on = ExperimentalSettings(speedReading: true, wordsPerMinute: 300);

  testWidgets('the visual span can be measured from the reading settings', (
    tester,
  ) async {
    await openSettings(tester, on);
    await tester.ensureVisible(find.text('Measure visual span'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Not measured yet'), findsOneWidget);

    await tester.tap(find.text('Measure visual span'));
    await tester.pumpAndSettle();

    expect(find.text('Start'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('the measured visual span is shown', (tester) async {
    await openSettings(tester, on.copyWith(visualSpan: 17));
    await tester.ensureVisible(find.text('Measure visual span'));
    await tester.pumpAndSettle();

    expect(find.text('17 characters'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('without speed reading there is nothing to measure', (
    tester,
  ) async {
    await openSettings(tester, ExperimentalSettings.defaults);
    await tester.ensureVisible(find.text('Speed reading (RSVP)'));
    await tester.pumpAndSettle();

    expect(find.text('Measure visual span'), findsNothing);
    await env.unmount(tester);
  });
}
