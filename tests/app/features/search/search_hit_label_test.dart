import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/features/search/domain/text_search.dart';
import 'package:unpaged/features/search/presentation/search_screen.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('hits can be titled by the caller instead of by page', (
    tester,
  ) async {
    const match = TextMatch(0, 3);
    final hit = SearchHit(
      page: 4,
      blockId: 'm3',
      match: match,
      snippet: snippetAround('cat nap', match),
    );
    await tester.pumpWidget(
      buildTestApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => SearchScreen.show(
              context,
              search: (_) => Stream.value(hit),
              hitLabel: (h) => 'Chapter ${h.blockId}',
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'cat');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text('Chapter m3'), findsOneWidget);
    expect(find.text('Page 4'), findsNothing);
  });
}
