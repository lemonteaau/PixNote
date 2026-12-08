import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/api/source.dart';
import 'package:pixnote/app/theme.dart';
import 'package:pixnote/comments/comments_sheet.dart';
import 'package:pixnote/state/session.dart';

import '../search/fake_source.dart';

class _CommentSource extends FakeSource {
  List<Comment> roots = const [];
  final replyPages = <PageOf<Comment>>[];
  final replyCalls = <String?>[];
  int illustCommentCalls = 0;
  bool failNextReply = false;

  @override
  Future<PageOf<Comment>> illustComments(int id, {String? next}) async {
    illustCommentCalls++;
    return PageOf(roots);
  }

  @override
  Future<PageOf<Comment>> commentReplies(
    int commentId, {
    required bool novel,
    String? next,
  }) async {
    replyCalls.add(next);
    if (failNextReply) {
      failNextReply = false;
      throw Exception('offline');
    }
    return replyPages.removeAt(0);
  }
}

Comment _comment(
  int id,
  String text, {
  int userId = 20,
  bool replies = false,
}) => Comment(
  id: id,
  text: text,
  date: DateTime(2026, 11, 29),
  author: Author(id: userId, name: '读者$userId'),
  hasReplies: replies,
);

Widget _app(Widget child) => MaterialApp(
  theme: buildTheme(Brightness.light),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  late PixivSource original;
  late _CommentSource src;

  setUp(() {
    original = Session.instance.source;
    src = _CommentSource();
    Session.instance.debugSource = src;
  });
  tearDown(() => Session.instance.debugSource = original);

  testWidgets('replies unfold inline, page by page, with the author chip', (
    tester,
  ) async {
    src.replyPages
      ..add(PageOf([_comment(2, '谢谢喜欢', userId: 7)], '2'))
      ..add(PageOf([_comment(3, '我也觉得', userId: 30)]));
    await tester.pumpWidget(
      _app(
        CommentTile(
          comment: _comment(1, '太好看了', replies: true),
          novel: false,
          authorId: 7,
        ),
      ),
    );

    expect(find.text('太好看了'), findsOneWidget);
    expect(find.text('作者'), findsNothing);
    await tester.tap(find.text('展开回复'));
    await tester.pump();

    expect(find.text('谢谢喜欢'), findsOneWidget);
    // The work's author replied: the chip sits after their name.
    expect(find.text('作者'), findsOneWidget);
    expect(find.text('展开更多回复'), findsOneWidget);

    await tester.tap(find.text('展开更多回复'));
    await tester.pump();
    expect(find.text('我也觉得'), findsOneWidget);
    // Nothing more to load: the row goes away.
    expect(find.text('展开更多回复'), findsNothing);
    expect(find.text('展开回复'), findsNothing);
    expect(src.replyCalls, [null, '2']);
  });

  testWidgets('a failed reply load offers a retry', (tester) async {
    src.failNextReply = true;
    src.replyPages.add(PageOf([_comment(2, '回复内容')]));
    await tester.pumpWidget(
      _app(
        CommentTile(comment: _comment(1, '评论', replies: true), novel: false),
      ),
    );

    await tester.tap(find.text('展开回复'));
    await tester.pump();
    expect(find.text('回复没加载出来，点这里重试'), findsOneWidget);

    await tester.tap(find.text('回复没加载出来，点这里重试'));
    await tester.pump();
    expect(find.text('回复内容'), findsOneWidget);
    expect(find.text('回复没加载出来，点这里重试'), findsNothing);
  });

  testWidgets('a comment without replies has no unfold row', (tester) async {
    await tester.pumpWidget(
      _app(CommentTile(comment: _comment(1, '评论'), novel: false)),
    );
    expect(find.text('展开回复'), findsNothing);
  });

  testWidgets('preview shows the first three and a link to all', (
    tester,
  ) async {
    src.roots = [for (var i = 1; i <= 5; i++) _comment(i, '第$i条')];
    await tester.pumpWidget(
      _app(const CommentPreview(id: 1, novel: false, count: 5)),
    );
    await tester.pump();

    expect(find.text('共 5 条评论'), findsOneWidget);
    expect(find.text('第1条'), findsOneWidget);
    expect(find.text('第3条'), findsOneWidget);
    expect(find.text('第4条'), findsNothing);
    expect(find.text('查看全部 5 条评论'), findsOneWidget);
  });

  testWidgets('preview of a work with no comments does not load', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const CommentPreview(id: 1, novel: false, count: 0)),
    );
    await tester.pump();

    expect(find.text('还没有评论'), findsOneWidget);
    expect(src.illustCommentCalls, 0);
  });
}
