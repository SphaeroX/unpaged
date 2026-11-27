import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/features/search/domain/text_search.dart';
import 'package:unpaged/features/search/presentation/search_session.dart';

SearchHit _hit(int page) => SearchHit(
  page: page,
  match: const TextMatch(0, 3),
  snippet: snippetAround('cat', const TextMatch(0, 3)),
);

void main() {
  test('keeps collecting hits after the list stops listening', () async {
    final source = StreamController<SearchHit>();
    final session = SearchSession((_) => source.stream);

    final shown = <SearchHit>[];
    final sub = session.run('cat').listen(shown.add);
    source.add(_hit(1));
    await pumpEventQueue();
    await sub.cancel();
    source
      ..add(_hit(2))
      ..add(_hit(3));
    await source.close();
    await pumpEventQueue();

    expect(session.query, 'cat');
    expect(shown.map((h) => h.page), [1]);
    expect(session.hits.map((h) => h.page), [1, 2, 3]);
  });

  test('a new query replaces the hits and the selection', () async {
    final session = SearchSession(
      (q) => Stream.fromIterable(q == 'a' ? [_hit(1), _hit(2)] : [_hit(9)]),
    );
    await session.run('a').drain<void>();
    session.select(session.hits.last);
    expect(session.index, 1);

    await session.run('b').drain<void>();

    expect(session.hits.map((h) => h.page), [9]);
    expect(session.index, isNull);
    expect(session.current, isNull);
  });

  test('next and previous step through the hits and wrap around', () async {
    final session = SearchSession(
      (_) => Stream.fromIterable([_hit(1), _hit(2), _hit(3)]),
    );
    await session.run('cat').drain<void>();
    expect(session.next(), isNull, reason: 'nothing selected yet');

    session.select(session.hits[1]);
    expect(session.current?.page, 2);
    expect(session.next()?.page, 3);
    expect(session.next()?.page, 1);
    expect(session.previous()?.page, 3);
    expect(session.previous()?.page, 2);
    expect(session.index, 1);
  });

  test('close ends the stepping but keeps the query', () async {
    final session = SearchSession((_) => Stream.fromIterable([_hit(1)]));
    await session.run('cat').drain<void>();
    session
      ..select(session.hits.first)
      ..close();

    expect(session.current, isNull);
    expect(session.query, 'cat');
  });
}
