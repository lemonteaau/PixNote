import 'package:flutter/foundation.dart';

import '../api/source.dart';
import 'session.dart';
import '../l10n/l10n.dart';

/// Optimistic bookmark and follow state shared by every card and page that
/// shows the same work or author (the idea of Pixes' OptimisticToggle).
///
/// The UI flips at once; the request runs behind; on failure the state goes
/// back and [onError] is told.
class Toggles {
  Toggles._();
  static final instance = Toggles._();

  final _illust = <int, ValueNotifier<bool>>{};
  final _novel = <int, ValueNotifier<bool>>{};
  final _follow = <int, ValueNotifier<bool>>{};

  /// Set by the app shell to show a toast.
  void Function(String message)? onError;

  ValueNotifier<bool> illust(int id, bool initial) =>
      _illust.putIfAbsent(id, () => ValueNotifier(initial));

  ValueNotifier<bool> novel(int id, bool initial) =>
      _novel.putIfAbsent(id, () => ValueNotifier(initial));

  ValueNotifier<bool> follow(int userId, bool initial) =>
      _follow.putIfAbsent(userId, () => ValueNotifier(initial));

  Future<bool> toggleIllust(int id, bool initial, {bool public = true}) =>
      _toggle(illust(id, initial),
          (on) => source.setIllustBookmark(id, on, public: public));

  Future<bool> toggleNovel(int id, bool initial, {bool public = true}) =>
      _toggle(novel(id, initial),
          (on) => source.setNovelBookmark(id, on, public: public));

  Future<bool> toggleFollow(int userId, bool initial) =>
      _toggle(follow(userId, initial), (on) => source.setFollow(userId, on));

  Future<bool> _toggle(
      ValueNotifier<bool> state, Future<void> Function(bool on) send) async {
    final target = !state.value;
    if (source.isPreview) {
      onError?.call(l10n.loginToBookmark);
      return false;
    }
    state.value = target;
    try {
      await send(target);
      return true;
    } on NeedLogin {
      state.value = !target;
      onError?.call(l10n.loginToBookmark);
    } catch (e) {
      state.value = !target;
      onError?.call(l10n.failedReason('$e'));
    }
    return false;
  }

  void clear() {
    _illust.clear();
    _novel.clear();
    _follow.clear();
  }
}
