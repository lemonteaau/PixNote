import 'dart:async';

import 'package:flutter/foundation.dart';

import '../api/models.dart';
import '../api/source.dart';

/// Tag suggestions while typing (§15): waits [delay] after the last key,
/// keeps showing the previous list meanwhile, and drops answers that come
/// back after the text has changed again.
class SuggestionController extends ChangeNotifier {
  SuggestionController(
    this._fetch, {
    this.delay = const Duration(milliseconds: 200),
  });

  final Future<List<TagSuggestion>> Function(String word) _fetch;
  final Duration delay;

  String _query = '';
  String get query => _query;

  /// The latest list that arrived, and the text it was for.
  List<TagSuggestion> items = const [];
  String itemsFor = '';

  /// Waiting for (or fetching) the list for [query].
  bool loading = false;

  int _seq = 0;
  Timer? _timer;
  bool _disposed = false;
  final _cache = <String, List<TagSuggestion>>{};

  void update(String text) {
    final q = text.trim();
    if (q == _query) return;
    _query = q;
    _timer?.cancel();
    final seq = ++_seq;
    if (q.isEmpty) {
      items = const [];
      itemsFor = '';
      loading = false;
      notifyListeners();
      return;
    }
    final cached = _cache[q];
    if (cached != null) {
      items = cached;
      itemsFor = q;
      loading = false;
      notifyListeners();
      return;
    }
    if (!loading) {
      loading = true;
      notifyListeners();
    }
    _timer = Timer(delay, () => _run(q, seq));
  }

  Future<void> _run(String q, int seq) async {
    var result = const <TagSuggestion>[];
    try {
      result = await _fetch(q);
      if (_cache.length >= 50) _cache.remove(_cache.keys.first);
      _cache[q] = result;
    } catch (_) {
      // No suggestions this time; the search row still works.
    }
    if (_disposed || seq != _seq) return;
    items = result;
    itemsFor = q;
    loading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}

/// 热门标签, fetched once per source and kept for a while.
abstract final class TrendingTags {
  static Future<List<TagSuggestion>>? _future;
  static PixivSource? _for;
  static DateTime _at = DateTime(0);
  static const _keep = Duration(minutes: 30);

  static Future<List<TagSuggestion>> of(PixivSource src, {bool retry = false}) {
    final f = _future;
    if (f != null &&
        !retry &&
        identical(_for, src) &&
        DateTime.now().difference(_at) < _keep) {
      return f;
    }
    _for = src;
    _at = DateTime.now();
    final next = src.trendingTags();
    _future = next;
    // A failure is not kept: the next visit asks again.
    next.then(
      (_) {},
      onError: (Object _) {
        if (identical(_future, next)) _future = null;
      },
    );
    return next;
  }

  @visibleForTesting
  static void reset() => _future = null;
}
