import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/feed/feed.dart';
import 'package:pixnote/novel/progress.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a feed closed mid-fetch drops the late answer quietly', () async {
    final answer = Completer<PageOf<int>>();
    final feed = Feed<int>((_) => answer.future);
    final load = feed.refresh();
    feed.dispose();
    answer.complete(const PageOf([1, 2, 3]));
    await load; // would throw "used after being disposed" before the fix
  });

  test('load more after dispose is dropped too', () async {
    var calls = 0;
    final second = Completer<PageOf<int>>();
    final feed = Feed<int>((next) {
      calls++;
      return next == null
          ? Future.value(const PageOf([1], 'p2'))
          : second.future;
    });
    await feed.refresh();
    final more = feed.loadMore();
    feed.dispose();
    second.complete(const PageOf([2]));
    await more;
    expect(calls, 2);
  });

  testWidgets('progress saved while the tree is torn down lands after the '
      'frame', (tester) async {
    final store = NovelProgressStore.instance;
    const id = 987654321;
    SchedulerPhase? phase;
    store
        .of(id)
        .addListener(() => phase = SchedulerBinding.instance.schedulerPhase);
    SchedulerBinding.instance.addPersistentFrameCallback((_) {
      if (store.of(id).value == null && phase == null) store.save(id, 10, 0.5);
    });
    tester.binding.scheduleFrame();
    await tester.pump();
    expect(store.of(id).value?.offset, 10);
    expect(phase, isNot(SchedulerPhase.persistentCallbacks));
    await tester.pump(const Duration(seconds: 3)); // let the disk flush run
  });
}
