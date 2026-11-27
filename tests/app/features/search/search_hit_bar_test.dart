import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/features/search/presentation/search_hit_bar.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('shows the position and forwards the buttons', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(
      buildTestApp(
        home: Scaffold(
          bottomNavigationBar: SearchHitBar(
            index: 1,
            count: 17,
            onPrevious: () => calls.add('previous'),
            onNext: () => calls.add('next'),
            onOpenList: () => calls.add('list'),
            onClose: () => calls.add('close'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 / 17'), findsOneWidget);
    await tester.tap(find.byTooltip('Previous match'));
    await tester.tap(find.byTooltip('Next match'));
    await tester.tap(find.text('2 / 17'));
    await tester.tap(find.byTooltip('Close search'));

    await tester.pumpAndSettle();

    expect(calls, ['previous', 'next', 'list', 'close']);
  });

  testWidgets('is translated (German)', (tester) async {
    await tester.pumpWidget(
      buildTestApp(
        locale: const Locale('de'),
        home: Scaffold(
          bottomNavigationBar: SearchHitBar(
            index: 0,
            count: 3,
            onPrevious: () {},
            onNext: () {},
            onOpenList: () {},
            onClose: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Vorheriger Treffer'), findsOneWidget);
    expect(find.byTooltip('Nächster Treffer'), findsOneWidget);
    expect(find.byTooltip('Suche schließen'), findsOneWidget);
  });
}
