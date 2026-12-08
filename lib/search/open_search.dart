import 'package:flutter/widgets.dart';

import '../app/routes.dart';
import 'search_page.dart';

/// Opens search results for [word] (e.g. a tapped tag) on a pushed page with
/// a back button and the word in the field. [novels] picks the 小说 tab first.
Future<void> openSearch(
  BuildContext context,
  String word, {
  bool novels = false,
}) => pushPage<void>(
  context,
  (_) => SearchResultsPage(word: word, novels: novels),
);
