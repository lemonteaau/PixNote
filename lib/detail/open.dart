import 'package:flutter/material.dart';

import '../api/models.dart';
import '../novel/novel_page.dart';
import 'detail_route.dart';
import 'illust_page.dart';

/// Card → illust detail (§7). [heroTag] is the card's Hero tag.
Future<void> openIllust(BuildContext context, Illust illust,
    {required String heroTag}) {
  return pushDetail<void>(
      context, (_) => IllustPage(illust: illust, heroTag: heroTag));
}

/// Another episode of the same series, in place of the one on screen.
Future<void> replaceIllust(BuildContext context, Illust illust,
    {required String heroTag}) {
  return replaceDetail<void>(
      context, (_) => IllustPage(illust: illust, heroTag: heroTag));
}

/// Card → novel reading page (§12: same transition as illusts).
Future<void> openNovel(BuildContext context, Novel novel,
    {required String heroTag}) {
  return pushDetail<void>(
      context, (_) => NovelPage(novel: novel, heroTag: heroTag));
}
