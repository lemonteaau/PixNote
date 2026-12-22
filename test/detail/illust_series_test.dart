import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/detail/illust_series.dart';

import '../search/fake_source.dart';

class _Series extends FakeSource {
  final asked = <String?>[];
  bool fail = false;

  @override
  Future<IllustSeriesPage> illustSeries(int seriesId, {String? next}) async {
    asked.add(next);
    if (fail) throw Exception('offline');
    final from = next == null ? 14 : 2;
    return IllustSeriesPage(
      series: const IllustSeries(id: 5, title: '长篇漫画', total: 14),
      items: [
        for (var n = from; n > from - 12 && n > 0; n--)
          testIllust(n, type: WorkType.manga),
      ],
      next: next == null ? '2' : null,
    );
  }
}

void main() {
  testWidgets('the list counts down, loads on and marks the open episode', (
    t,
  ) async {
    final src = _Series()..fail = true;
    await t.pumpWidget(
      MaterialApp(
        home: IllustSeriesView(
          seriesId: 5,
          title: '长篇漫画',
          currentId: 13,
          src: src,
        ),
      ),
    );
    await t.pump();
    src.fail = false;
    await t.tap(find.text('重试'));
    await t.pump();
    await t.pump();
    expect(find.text('共 14 话'), findsNothing);
    expect(find.textContaining('共 14 话'), findsOneWidget);
    expect(find.text('第 14 话'), findsOneWidget);
    expect(find.text('第 13 话 · 在读'), findsOneWidget);

    await t.scrollUntilVisible(
      find.text('第 1 话'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(src.asked, [null, null, '2']);
    await t.scrollUntilVisible(
      find.text('从第 1 话看起'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
  });

  testWidgets('previous and next on the card; the ends say so', (t) async {
    final opened = <int>[];
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SeriesCard(
            illust: testIllust(3).copyWith(seriesId: 5, seriesTitle: '长篇漫画'),
            neighbours: SeriesNeighbours(order: 14, prev: testIllust(2)),
            onOpen: (i) => opened.add(i.id),
          ),
        ),
      ),
    );
    expect(find.text('第 14 话'), findsOneWidget);
    expect(find.text('已经是最新一话'), findsOneWidget);
    await t.tap(find.text('下一话'));
    await t.pump();
    expect(opened, isEmpty);
    await t.tap(find.text('上一话'));
    await t.pump();
    expect(opened, [2]);
  });
}
