import 'dart:async';

import 'package:unpaged/features/search/domain/text_search.dart';

/// The last search of a view: its query, all its hits and the hit shown,
/// so the reader can step from match to match without the list.
class SearchSession {
  new(this._search);

  final Stream<SearchHit> Function(String query) _search;
  StreamSubscription<SearchHit>? _running;

  /// The last query, shown again when the search is reopened.
  String query = '';

  /// Hits of [query] found so far.
  List<SearchHit> get hits => List.unmodifiable(_hits);
  List<SearchHit> _hits = [];

  /// Position of the hit shown in [hits]; `null` while stepping is off.
  int? get index => _index;
  int? _index;

  SearchHit? get current => _index == null ? null : _hits[_index!];

  /// Starts [query] and returns its hits for the result list.
  ///
  /// The search keeps running when the list stops listening (a hit was
  /// tapped early), so stepping reaches every hit.
  Stream<SearchHit> run(String query) {
    unawaited(_running?.cancel());
    this.query = query;
    _hits = [];
    _index = null;
    final out = StreamController<SearchHit>();
    final hits = _hits;
    _running = _search(query).listen(
      (hit) {
        hits.add(hit);
        if (out.hasListener) out.add(hit);
      },
      onError: (Object e, StackTrace s) {
        if (out.hasListener) out.addError(e, s);
      },
      onDone: () => unawaited(out.close()),
    );
    return out.stream;
  }

  /// Shows [hit] (one of [hits]).
  void select(SearchHit hit) {
    final i = _hits.indexOf(hit);
    _index = i < 0 ? null : i;
  }

  /// The hit after the current one, wrapping to the first.
  SearchHit? next() => _step(1);

  /// The hit before the current one, wrapping to the last.
  SearchHit? previous() => _step(-1);

  SearchHit? _step(int by) {
    final i = _index;
    if (i == null || _hits.isEmpty) return null;
    _index = (i + by) % _hits.length;
    return current;
  }

  /// Stops stepping; the query stays for the next search.
  void close() => _index = null;

  void dispose() => unawaited(_running?.cancel());
}
