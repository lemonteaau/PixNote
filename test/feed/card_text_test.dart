import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/app/theme.dart';
import 'package:pixnote/feed/cards.dart';
import 'package:pixnote/l10n/app_localizations.dart';
import 'package:pixnote/state/settings.dart';

import '../search/fake_source.dart';

void main() {
  final text = Settings.instance.illustCardText;
  tearDown(() => text.value = CardText.all);

  testWidgets('illustration cards follow Settings → 插画卡片', (t) async {
    final illust = testIllust(1);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // Unbounded height, as in a waterfall column.
        home: Scaffold(
          body: SingleChildScrollView(
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 185,
                child: IllustCard(illust: illust, heroTag: 'i', onTap: () {}),
              ),
            ),
          ),
        ),
      ),
    );
    final card = find.byType(IllustCard);
    final full = t.getSize(card).height;
    expect(find.text(illust.title), findsOneWidget);
    expect(find.text(illust.author.name), findsOneWidget);

    text.value = CardText.noTitle;
    await t.pump();
    expect(find.text(illust.title), findsNothing);
    expect(find.text(illust.author.name), findsOneWidget);
    final noTitle = t.getSize(card).height;
    expect(noTitle, lessThan(full));
    final picture = 185 * cardAspect(illust);
    expect(
      noTitle - picture,
      closeTo(IllustCard.textHeight(CardText.noTitle), 0.5),
      reason: 'the author page places cards with this estimate',
    );

    text.value = CardText.none;
    await t.pump();
    expect(find.text(illust.author.name), findsNothing);
    // The picture alone: as wide as the card, at the work's aspect.
    expect(t.getSize(card).height, closeTo(picture, 0.5));

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
