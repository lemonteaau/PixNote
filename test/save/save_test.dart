import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/save/save.dart';
import 'package:pixnote/save/save_sheet.dart';
import 'package:pixnote/widgets/toast.dart';

import '../search/fake_source.dart';

class _Sink implements PictureSink {
  final got = <String>[];
  Object? failOn;

  @override
  Future<void> put(String name, String ext, Uint8List bytes) async {
    if (failOn case final e? when got.length == 1) throw e;
    got.add('$name.$ext');
  }
}

final _png = Uint8List.fromList([
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 0, //
]);

Illust _pages(int n) {
  final i = testIllust(77);
  return Illust(
    id: i.id,
    title: i.title,
    type: i.type,
    pages: [
      for (var p = 0; p < n; p++)
        ImageUrls(thumb: '', regular: 'r$p', original: 'o$p'),
    ],
    author: i.author,
    createDate: i.createDate,
    pageCount: n,
    width: 100,
    height: 100,
  );
}

void main() {
  late _Sink sink;
  late List<String> asked;
  final realSink = openPictureSink;
  final realFetch = fetchPicture;

  setUp(() {
    sink = _Sink();
    asked = [];
    openPictureSink = (_) async => sink;
    fetchPicture = (url) async {
      asked.add(url);
      if (url == 'bad') throw Exception('404');
      return _png;
    };
  });
  tearDown(() {
    openPictureSink = realSink;
    fetchPicture = realFetch;
  });

  Future<void> host(WidgetTester t, [Widget child = const SizedBox()]) =>
      t.pumpWidget(
        MaterialApp(
          navigatorKey: appNavigatorKey,
          home: Scaffold(body: child),
        ),
      );

  testWidgets('originals are saved in page order, named after the work', (
    t,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await host(t);
    await t.runAsync(() => savePages(_pages(4)));
    await t.pump();
    expect(asked, ['o0', 'o1', 'o2', 'o3']);
    expect(sink.got, ['77_p0.png', '77_p1.png', '77_p2.png', '77_p3.png']);
    expect(find.text('已保存 4 张到相册'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('no room left stops the rest and says so', (t) async {
    await host(t);
    sink.failOn = const SaveStopped('存储空间不足');
    await t.runAsync(() => savePages(_pages(4)));
    await t.pump();
    expect(sink.got, hasLength(1));
    expect(find.text('存储空间不足'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
  });

  testWidgets('the picker saves only the picked pages', (t) async {
    await host(t, SavePicker(illust: _pages(3)));
    await t.pump();
    expect(find.text('保存全部 3 张'), findsOneWidget);
    await t.tap(find.text('全不选'));
    await t.pump();
    expect(find.text('全选'), findsOneWidget);
    expect(find.textContaining('保存全部'), findsNothing);
  });
}
