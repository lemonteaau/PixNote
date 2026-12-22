// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get ok => 'OK';

  @override
  String get close => 'Close';

  @override
  String get back => 'Back';

  @override
  String get more => 'More';

  @override
  String get retry => 'Retry';

  @override
  String get loading => 'Loading';

  @override
  String get loadingEllipsis => 'Loading…';

  @override
  String get endOfList => '— That’s all —';

  @override
  String get loadFailedTapRetry => 'Couldn’t load. Tap to retry';

  @override
  String get notLoadedTapRetry => 'Couldn’t load. Tap to retry';

  @override
  String get copied => 'Copied';

  @override
  String get linkCopied => 'Link copied';

  @override
  String get copyLink => 'Copy link';

  @override
  String get openInBrowser => 'Open in browser';

  @override
  String get cantOpenBrowser => 'Couldn’t open the browser';

  @override
  String get edit => 'Edit';

  @override
  String get delete => 'Delete';

  @override
  String get deleted => 'Deleted';

  @override
  String get done => 'Done';

  @override
  String get search => 'Search';

  @override
  String get expand => 'More';

  @override
  String get share => 'Share';

  @override
  String get untitled => '(Untitled)';

  @override
  String get comments => 'Comments';

  @override
  String get bookmark => 'Bookmark';

  @override
  String get follow => 'Follow';

  @override
  String get following => 'Following';

  @override
  String get author => 'Author';

  @override
  String get aiGenerated => 'AI-generated';

  @override
  String get original => 'Original';

  @override
  String get login => 'Log in';

  @override
  String get loginPixiv => 'Log in to pixiv';

  @override
  String get logout => 'Log out';

  @override
  String get needLogin => 'Log in to pixiv first';

  @override
  String get illusts => 'Illustrations';

  @override
  String get manga => 'Manga';

  @override
  String get novels => 'Novels';

  @override
  String get ugoira => 'Ugoira';

  @override
  String views(String count) {
    return '$count views';
  }

  @override
  String bookmarksCount(String count) {
    return '$count bookmarks';
  }

  @override
  String seriesLabel(String title) {
    return 'Series · $title';
  }

  @override
  String get tabHome => 'Home';

  @override
  String get tabSearch => 'Search';

  @override
  String get tabMe => 'Me';

  @override
  String get refreshShortcut => 'Refresh (⌘R / F5)';

  @override
  String get newWorks => 'New works';

  @override
  String get chanRecommended => 'For you';

  @override
  String get chanRanking => 'Ranking';

  @override
  String get chanNewest => 'Latest';

  @override
  String get chanAll => 'All';

  @override
  String get groupArt => 'Art';

  @override
  String get groupFollow => 'Following';

  @override
  String commentsTotal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count comments',
      one: '1 comment',
    );
    return '$_temp0';
  }

  @override
  String get noComments => 'No comments yet';

  @override
  String get commentsNotLoaded => 'Couldn’t load comments. Tap to retry';

  @override
  String get viewAllComments => 'View all comments';

  @override
  String viewAllCommentsCount(int count) {
    return 'View all $count comments';
  }

  @override
  String get repliesNotLoaded => 'Couldn’t load replies. Tap to retry';

  @override
  String get moreReplies => 'Show more replies';

  @override
  String get showReplies => 'Show replies';

  @override
  String get justViewed => 'Just viewed';

  @override
  String get bookmarksTab => 'Bookmarks';

  @override
  String get findIt => 'Find it';

  @override
  String inKind(String kind) {
    return 'In $kind';
  }

  @override
  String get profileNotLoaded => 'Couldn’t load the profile. Tap to retry';

  @override
  String get statFollowing => 'Following';

  @override
  String get statWorks => 'Works';

  @override
  String get noBio => 'No bio yet';

  @override
  String get searchHint => 'Search tags or works';

  @override
  String get trendingTags => 'Trending tags';

  @override
  String get trendingNotLoaded => 'Couldn’t load trending tags. Tap to retry';

  @override
  String get nothingYet => 'Nothing yet';

  @override
  String get recentSearches => 'Recent searches';

  @override
  String get deleteAll => 'Delete all';

  @override
  String searchFor(String query) {
    return 'Search “$query”';
  }

  @override
  String get relatedWorks => 'Related works';

  @override
  String get detailNotLoaded => 'Couldn’t load details. Tap to retry';

  @override
  String get allHiddenAi =>
      'Only AI-generated works here, hidden by your settings';

  @override
  String get emptyHere => 'Nothing here yet';

  @override
  String get loginForFollowing =>
      'Log in to pixiv to see new works from authors you follow';

  @override
  String loadFailedReason(String error) {
    return 'Couldn’t load: $error';
  }

  @override
  String get goLogin => 'Log in';

  @override
  String get serialized => 'Series';

  @override
  String get bookPill => 'Book';

  @override
  String get unbookmark => 'Remove bookmark';

  @override
  String viewAuthor(String name) {
    return 'View $name’s profile';
  }

  @override
  String viewBook(String title) {
    return 'Open its book “$title”';
  }

  @override
  String get mergeIntoBook => 'Make a book with this author’s other novels';

  @override
  String get bookmarkedPublic => 'Bookmarked publicly';

  @override
  String get bookmarkedPrivate => 'Bookmarked privately';

  @override
  String get bookmarkVisibility => 'Bookmark as';

  @override
  String get bookmarkPublic => 'Public bookmark';

  @override
  String get bookmarkPrivate => 'Private bookmark';

  @override
  String get loginToBookmark => 'Log in to bookmark and follow';

  @override
  String failedReason(String error) {
    return 'Didn’t work: $error';
  }

  @override
  String loadFailedCode(String code) {
    return 'Couldn’t load ($code)';
  }

  @override
  String get loadFailed => 'Couldn’t load';

  @override
  String get sessionExpired => 'Your login has expired. Please log in again';

  @override
  String loginFailedCode(String code) {
    return 'Login failed ($code)';
  }

  @override
  String requestFailedCode(String code) {
    return 'Request failed ($code)';
  }

  @override
  String textLoadFailedCode(String code) {
    return 'Couldn’t load the text ($code)';
  }

  @override
  String get textFormatUnknown => 'Couldn’t read the text format';

  @override
  String get illustBookmarks => 'Illustrations';

  @override
  String get novelBookmarks => 'Novels';

  @override
  String get history => 'History';

  @override
  String get illustHistory => 'Illust history';

  @override
  String get novelHistory => 'Novel history';

  @override
  String get settings => 'Settings';

  @override
  String get publicBookmarks => 'Public bookmarks';

  @override
  String get loginPitch =>
      'See who you follow, bookmark works, and sync with pixiv';

  @override
  String get cantReachPixiv =>
      'Can’t reach pixiv. Check your network or proxy and try again';

  @override
  String get loginFailedRetry => 'Login didn’t work. Please try again';

  @override
  String get loginPageNotOpened =>
      'Couldn’t open the login page. Try one of the other ways below';

  @override
  String get loginPageUnsupported =>
      'This device can’t open the login page. Use one of the other ways below';

  @override
  String get noLoginResult => 'Didn’t get a login result. Please try again';

  @override
  String get browserNotOpened => 'Couldn’t open the browser';

  @override
  String get codeNotFound => 'No code found. Paste the full pixiv:// link';

  @override
  String get openLoginPageFirst =>
      'Tap “Open login page” and log in there first';

  @override
  String get loginIntro =>
      'Follow authors, bookmark works, and sync with pixiv.';

  @override
  String get loggingIn => 'Logging in…';

  @override
  String get loginWithPixiv => 'Log in with pixiv';

  @override
  String get otherWays => 'Other ways';

  @override
  String get loginPrivacy =>
      'PixNote is an unofficial client. Your login stays on this device.';

  @override
  String get pasteCallback => 'Paste the callback link';

  @override
  String get pasteCallbackHint =>
      'If the browser doesn’t come back: open the login page, log in, then copy the address starting with pixiv:// and paste it here.';

  @override
  String get openLoginPage => 'Open login page';

  @override
  String get continueAction => 'Continue';

  @override
  String get loginWithToken => 'Log in with a refresh token';

  @override
  String get tokenHint => 'A refresh token exported from another pixiv client.';

  @override
  String get cacheCleared => 'Image cache cleared';

  @override
  String get cacheClearFailed => 'Couldn’t clear the cache';

  @override
  String get cacheLimitNote =>
      'When the image cache is full, the images you haven’t seen for longest go first';

  @override
  String get noHistory => 'No history';

  @override
  String clearHistoryConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Clear all $count items of history? This can’t be undone.',
      one: 'Clear 1 item of history? This can’t be undone.',
    );
    return '$_temp0';
  }

  @override
  String get clearHistory => 'Clear history';

  @override
  String get historyCleared => 'History cleared';

  @override
  String get logoutNote =>
      'After logging out, this device no longer keeps this account’s login.';

  @override
  String get appearance => 'Appearance';

  @override
  String get theme => 'Theme';

  @override
  String get browsing => 'Browsing';

  @override
  String get hideAiNote =>
      'AI-generated illustrations, manga and novels are left out of Home, Search, author pages and related works, and searches ask pixiv to exclude them. Bookmarks and history under Me aren’t affected.';

  @override
  String get hideAi => 'Hide AI-generated works';

  @override
  String get hideUnavailable => 'Hide unavailable works';

  @override
  String get hideUnavailableNote =>
      'Unavailable works are ones that were deleted, made private or limited to My pixiv. When on, no list shows them, bookmarks under Me included.';

  @override
  String get illustCards => 'Illustration cards';

  @override
  String get cardText => 'Card text';

  @override
  String get cardTextAll => 'Full';

  @override
  String get cardTextNoTitle => 'No title';

  @override
  String get cardTextNone => 'Image only';

  @override
  String get illustCardsNote =>
      'Cards for illustrations and manga in lists. No title hides just the title; Image only also hides the author and bookmark count, leaving the picture. You can still bookmark by long-pressing a card. Novel cards aren’t affected.';

  @override
  String get hideBarsOnScroll => 'Hide bars while scrolling';

  @override
  String get ratingBadges => 'Rating badges on cards';

  @override
  String get ratingBadgesNote =>
      'R-18 / R-18G tags on work pages aren’t affected.';

  @override
  String get network => 'Network';

  @override
  String get directNote =>
      'For reaching pixiv from mainland China without a proxy: the API goes over HTTP/3 and images connect to pixiv’s servers by IP. These routes aren’t blocked for now but may stop working at any time. The login page doesn’t use them; it needs a proxy, or log in with a refresh token.';

  @override
  String get directConnect => 'Direct connection (experimental)';

  @override
  String get storage => 'Storage';

  @override
  String get clearImageCache => 'Clear image cache';

  @override
  String get clearing => 'Clearing…';

  @override
  String get cacheLimit => 'Cache limit';

  @override
  String get none => 'None';

  @override
  String itemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get account => 'Account';

  @override
  String get pixivAccount => 'pixiv account';

  @override
  String get about => 'About';

  @override
  String versionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get unofficialClient => 'Unofficial pixiv client';

  @override
  String get followSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get badgeAll => 'All';

  @override
  String get badgeR18gOnly => 'R-18G only';

  @override
  String get badgeNone => 'None';

  @override
  String get accentOrange => 'Orange';

  @override
  String get accentCoral => 'Coral';

  @override
  String get accentPink => 'Sakura';

  @override
  String get accentPurple => 'Grape';

  @override
  String get accentBlue => 'Sky';

  @override
  String get accentTeal => 'Mint';

  @override
  String get accentGreen => 'Forest';

  @override
  String get custom => 'Custom';

  @override
  String get accentColor => 'Accent color';

  @override
  String get hexHint => 'A 6-digit hex value, like FF8E00';

  @override
  String get colorTooLight => 'Very light; may be hard to see on white';

  @override
  String get customAccent => 'Custom accent color';

  @override
  String get language => 'Language';

  @override
  String get justNow => 'Just now';

  @override
  String minutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mins ago',
      one: '1 min ago',
    );
    return '$_temp0';
  }

  @override
  String hoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hrs ago',
      one: '1 hr ago',
    );
    return '$_temp0';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get lessThanMinute => '< 1 min';

  @override
  String aboutMinutes(int count) {
    return '$count min';
  }

  @override
  String aboutHours(String count) {
    return '$count hr';
  }

  @override
  String charCount(String count) {
    return '$count chars';
  }

  @override
  String charCountTenThousand(String count) {
    return '$count chars';
  }

  @override
  String get languageSystem => 'System default';

  @override
  String get rename => 'Rename';

  @override
  String get addChapters => 'Add chapters';

  @override
  String get replacements => 'Word replacements';

  @override
  String get splitBook => 'Split this book';

  @override
  String splitConfirmRules(int count, int rules) {
    String _temp0 = intl.Intl.pluralLogic(
      rules,
      locale: localeName,
      other: '$rules word replacements',
      one: '1 word replacement',
    );
    return 'These $count novels will be separate again, and this book’s $_temp0 will be deleted';
  }

  @override
  String splitConfirm(int count) {
    return 'These $count novels will be separate again';
  }

  @override
  String get split => 'Split';

  @override
  String get splitDone => 'Book split';

  @override
  String get removeFromBook => 'Remove from book';

  @override
  String get bookSplitLastOne => 'Only one left, so the book was split';

  @override
  String get book => 'Book';

  @override
  String get bookGone => 'This book has been split';

  @override
  String chaptersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chapters',
      one: '1 chapter',
    );
    return '$_temp0';
  }

  @override
  String continueChapter(int n) {
    return 'Continue chapter $n';
  }

  @override
  String get startChapterOne => 'Start reading';

  @override
  String get bookNote =>
      'Read these novels as one book: previous and next follow this order, and word replacements apply to every chapter. Drag the handles to reorder; long-press a chapter to remove it. The book lives only on this device.';

  @override
  String get series => 'Series';

  @override
  String get seriesGuestNote =>
      'Signed out, only the chapters you can read are listed';

  @override
  String get readingNow => 'Reading';

  @override
  String get backToTop => 'Back to top';

  @override
  String chapterN(int n) {
    return 'Chapter $n';
  }

  @override
  String get dragToReorder => 'Drag to reorder';

  @override
  String get readFinished => 'Finished';

  @override
  String readPercent(int percent) {
    return '$percent% read';
  }

  @override
  String get bookTitle => 'Book title';

  @override
  String get bookMade => 'Book made';

  @override
  String get addedToBook => 'Added to the book';

  @override
  String get makeBook => 'Make a book';

  @override
  String makeBookNote(String author) {
    return 'Pick the novels by $author that belong to one story to make a book. They’re ordered by date and you can reorder them later. pixiv series are books already and aren’t listed.';
  }

  @override
  String addToBookNote(String title) {
    return 'The novels you pick go after “$title”, ordered by date.';
  }

  @override
  String inOtherBook(String title) {
    return 'In “$title”; it comes along too';
  }

  @override
  String get pickAtLeastTwo => 'Pick at least two';

  @override
  String mergeN(int count) {
    return 'Combine $count';
  }

  @override
  String get pickToAdd => 'Pick novels to add';

  @override
  String addN(int count) {
    return 'Add $count';
  }

  @override
  String get loginForAuthorNovels =>
      'Log in to see all of this author’s novels';

  @override
  String nothingToMerge(String author) {
    return '$author has no other standalone novels to combine';
  }

  @override
  String nothingToAdd(String author) {
    return '$author has no other standalone novels to add';
  }

  @override
  String get fontSize => 'Text size';

  @override
  String get lineSpacing => 'Line spacing';

  @override
  String get paragraphSpacing => 'Paragraph spacing';

  @override
  String get fontWeight => 'Text weight';

  @override
  String get weightLight => 'Light';

  @override
  String get weightRegular => 'Regular';

  @override
  String get weightMedium => 'Medium';

  @override
  String get weightSemibold => 'Semibold';

  @override
  String get weightBold => 'Bold';

  @override
  String get background => 'Background';

  @override
  String get ruby => 'Ruby';

  @override
  String get autoScroll => 'Auto-scroll';

  @override
  String get stop => 'Stop';

  @override
  String get start => 'Start';

  @override
  String get autoNext => 'Auto-advance to next';

  @override
  String get off => 'Off';

  @override
  String seconds(int count) {
    return '${count}s';
  }

  @override
  String get notSet => 'None';

  @override
  String get contents => 'Contents';

  @override
  String get bgAuto => 'Auto';

  @override
  String get bgWhite => 'White';

  @override
  String get bgSepia => 'Sepia';

  @override
  String get bgGreen => 'Green';

  @override
  String get bgDark => 'Night';

  @override
  String pageN(int n) {
    return 'Page $n';
  }

  @override
  String get copyParagraph => 'Copy paragraph';

  @override
  String get copyAll => 'Copy all text';

  @override
  String get loginForText => 'Log in to read this';

  @override
  String get textNotLoaded => 'Couldn’t load the text';

  @override
  String get releaseForNext => 'Release for next';

  @override
  String get pullForNext => 'Pull up for next';

  @override
  String speedN(int speed) {
    return 'Speed $speed';
  }

  @override
  String nextInSeconds(int count) {
    return 'Next in ${count}s';
  }

  @override
  String get now => 'Now';

  @override
  String bookLabel(String title) {
    return 'Book · $title';
  }

  @override
  String chapterOf(int n, int total) {
    return 'Ch. $n/$total';
  }

  @override
  String continueReadingPercent(String percent) {
    return 'Continue reading · $percent%';
  }

  @override
  String get theEnd => 'The end';

  @override
  String get nextEpisode => 'Next';

  @override
  String get continueReading => 'Keep reading';

  @override
  String get keepPullingForNext => 'Keep pulling up for the next one';

  @override
  String get prevEpisode => 'Previous';

  @override
  String commentsCount(String count) {
    return 'Comments $count';
  }

  @override
  String jumpToPage(int n) {
    return 'Go to page $n';
  }

  @override
  String get illustration => 'Illustration';

  @override
  String get imageLoadFailed => 'Couldn’t load the image';

  @override
  String get scopeSingle => 'Applies to this novel only';

  @override
  String get scopeBook => 'Applies to every chapter of the book';

  @override
  String scopeBookNamed(String title) {
    return 'Applies to every chapter of “$title”';
  }

  @override
  String get scopeSeries => 'Applies to every chapter of the series';

  @override
  String scopeSeriesNamed(String title) {
    return 'Applies to every chapter of the series “$title”';
  }

  @override
  String ruleDelete(String from) {
    return 'Remove “$from”';
  }

  @override
  String ruleReplace(String from, String to) {
    return '“$from” → “$to”';
  }

  @override
  String get disable => 'Turn off';

  @override
  String get enable => 'Turn on';

  @override
  String get addReplacement => 'Add a replacement';

  @override
  String get rules => 'Rules';

  @override
  String get fullTextSearch => 'Search text';

  @override
  String get countEachWord => 'Count each word across the book';

  @override
  String get replaceNote =>
      'Only what you see changes, not the original; ruby and link addresses are left alone. When words overlap, the longer one wins, and replaced text isn’t replaced again. Tap a rule to see where it applies; long-press to edit or delete.';

  @override
  String get disabled => 'Off';

  @override
  String get notFoundIn => 'Not found';

  @override
  String get notFoundLoaded => 'Not found (in loaded chapters)';

  @override
  String hitCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count matches',
      one: '1 match',
    );
    return '$_temp0';
  }

  @override
  String hitCountLoaded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count matches',
      one: '1 match',
    );
    return '$_temp0 (in loaded chapters)';
  }

  @override
  String foundN(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count matches',
      one: '1 match',
    );
    return '$_temp0';
  }

  @override
  String foundNListed(int count, int listed) {
    return '$count matches, showing the first $listed';
  }

  @override
  String get nothingFound => 'Nothing found';

  @override
  String get searchReplaced => 'Search replaced text';

  @override
  String get editReplacement => 'Edit replacement';

  @override
  String get replaceWith => 'Replace with…';

  @override
  String get replacementDetail => 'Replacement';

  @override
  String get ruleGone => 'This replacement was deleted';

  @override
  String get searching => 'Searching…';

  @override
  String notFoundInBook(String from) {
    return '“$from” isn’t in the book';
  }

  @override
  String replacedN(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Replaced $count matches',
      one: 'Replaced 1 match',
    );
    return '$_temp0';
  }

  @override
  String replacedNChapters(int count, int chapters) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Replaced $count matches',
      one: 'Replaced 1 match',
    );
    String _temp1 = intl.Intl.pluralLogic(
      chapters,
      locale: localeName,
      other: '$chapters chapters',
      one: '1 chapter',
    );
    return '$_temp0 in $_temp1';
  }

  @override
  String pausedN(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Off; turning it on replaces $count matches',
      one: 'Off; turning it on replaces 1 match',
    );
    return '$_temp0';
  }

  @override
  String pausedNChapters(int count, int chapters) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Off; turning it on replaces $count matches',
      one: 'Off; turning it on replaces 1 match',
    );
    String _temp1 = intl.Intl.pluralLogic(
      chapters,
      locale: localeName,
      other: '$chapters chapters',
      one: '1 chapter',
    );
    return '$_temp0 in $_temp1';
  }

  @override
  String get enterWordFirst => 'Enter a word to replace first';

  @override
  String get wordAlreadyReplaced => 'This word is already replaced';

  @override
  String get editReplacementTitle => 'Edit replacement';

  @override
  String get originalWord => 'Word in the text';

  @override
  String get replaceWithHint => 'Replace with (empty removes it)';

  @override
  String get removedMark => '(removed)';

  @override
  String get noReplacements => 'No replacements yet';

  @override
  String get replaceEmptyNote =>
      'Swap names, forms of address or typos for the spelling you prefer, as you read. You can also find a word in “Search text” first and replace it from there.';

  @override
  String get searchBookText => 'Search the whole book';

  @override
  String get chapterListNotLoaded =>
      'Couldn’t load the chapter list. Tap to retry';

  @override
  String get fetchingChapters => 'Getting the chapter list…';

  @override
  String loadingChapterN(int n, int total) {
    return 'Loading chapter $n/$total';
  }

  @override
  String chaptersFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chapters didn’t load. Tap to retry',
      one: '1 chapter didn’t load. Tap to retry',
    );
    return '$_temp0';
  }

  @override
  String allChaptersLoaded(int count) {
    return 'All $count chapters loaded';
  }

  @override
  String chapterNTitle(int n, String title) {
    return 'Chapter $n · $title';
  }

  @override
  String get checkForUpdates => 'Check for updates';

  @override
  String get autoCheckUpdates => 'Check for updates automatically';

  @override
  String get updateChecking => 'Checking…';

  @override
  String get updateUpToDate => 'Up to date';

  @override
  String updateAvailable(String version) {
    return '$version available';
  }

  @override
  String get updateCheckFailed => 'Couldn’t check';

  @override
  String get updateLatestToast => 'You’re on the latest version';

  @override
  String get updateUnreachable => 'Couldn’t reach GitHub. Try again later';

  @override
  String updateSkipped(String version) {
    return 'You won’t be reminded about $version. You can still check in Settings';
  }

  @override
  String currentVersion(String version) {
    return 'Current $version';
  }

  @override
  String releasedOn(String date) {
    return 'Released $date';
  }

  @override
  String get newVersionFound => 'New version';

  @override
  String get downloadUpdate => 'Download';

  @override
  String get downloadOnGitHub => 'Download on GitHub';

  @override
  String get skipThisVersion => 'Skip this version';

  @override
  String get updateLater => 'Later';

  @override
  String updateDownloading(int percent) {
    return 'Downloading $percent%';
  }

  @override
  String get updateDownloadingPlain => 'Downloading…';

  @override
  String get updateVerifying => 'Verifying…';

  @override
  String get installUpdate => 'Install';

  @override
  String get cancelDownload => 'Cancel download';

  @override
  String get retryDownload => 'Download again';

  @override
  String get updateDownloadFailed =>
      'Download failed. Try again or download on GitHub';

  @override
  String get updateFileBroken =>
      'The download didn’t pass verification. Please download again';

  @override
  String get updateInstallFailed => 'Couldn’t open the installer';

  @override
  String get filter => 'Filter';

  @override
  String get novelFilterTitle => 'Filter novels';

  @override
  String get filterMinChars => 'Minimum length';

  @override
  String get filterMinBookmarks => 'Minimum bookmarks';

  @override
  String get filterAny => 'Any';

  @override
  String get filterReset => 'Reset';

  @override
  String get filterNote =>
      'pixiv search can’t filter by length or bookmarks, so results are filtered as they load. Stricter filters take longer.';

  @override
  String get allHiddenFilter => 'No novels match your filters';

  @override
  String get keepLooking =>
      'Skipped many works that don’t match. Tap to keep looking';

  @override
  String get play => 'Play';

  @override
  String get playFromHere => 'Play from here';

  @override
  String get pause => 'Pause';

  @override
  String get playback => 'Playback';

  @override
  String get playerInterval => 'Time per image';

  @override
  String get playerWaitForLoad => 'Wait for images to load';

  @override
  String get playbackNote =>
      'Tap the play button above a list, or long-press a work and choose “Play from here”, to watch illustrations full screen one after another. Without waiting, images not loaded in time are skipped.';

  @override
  String get playerEnded => 'That’s all of them';

  @override
  String get playFromStart => 'Play from the start';

  @override
  String get playerLoadMoreFailed => 'Couldn’t load more';

  @override
  String get playerNothingPlayable => 'Dozens of images in a row didn’t load';

  @override
  String get zoomIn => 'Zoom in';

  @override
  String get workDetails => 'Details';

  @override
  String episodeN(int n) {
    return 'Episode $n';
  }

  @override
  String episodesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodes',
      one: '1 episode',
    );
    return '$_temp0';
  }

  @override
  String pagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$_temp0';
  }

  @override
  String get isFirstEpisode => 'This is the first';

  @override
  String get isLatestEpisode => 'This is the latest';

  @override
  String get readFromFirst => 'Start from episode 1';

  @override
  String get blockMenu => 'Block…';

  @override
  String get block => 'Block';

  @override
  String get unblock => 'Unblock';

  @override
  String blockThing(String what) {
    return 'Block $what';
  }

  @override
  String unblockThing(String what) {
    return 'Unblock $what';
  }

  @override
  String get thisWork => 'this work';

  @override
  String authorNamed(String name) {
    return '$name';
  }

  @override
  String get blockNote =>
      'Blocked works no longer show up in Home, Search or related works';

  @override
  String get blockedToast => 'Blocked. Undo in Settings';

  @override
  String get unblocked => 'Unblocked';

  @override
  String get blockManage => 'Blocked';

  @override
  String get blockManageNote =>
      'Works with these tags or by these artists, and works you blocked one by one, are left out of Home, Search, rankings and related works. Bookmarks and history under Me aren’t affected.';

  @override
  String get blockedTags => 'Tags';

  @override
  String get blockedAuthors => 'Artists';

  @override
  String get blockedWorks => 'Works';

  @override
  String get blockAddTag => 'Add tag';

  @override
  String get blockTagHint => 'Tag name, without #';

  @override
  String get allHiddenBlocked => 'Everything here is hidden by your settings';

  @override
  String get publicOnes => 'Public';

  @override
  String get privateOnes => 'Private';

  @override
  String get saveOriginal => 'Save original';

  @override
  String get saveGif => 'Save as GIF';

  @override
  String get saveThisPage => 'Save this original';

  @override
  String savePagesOf(int count) {
    return 'Save several ($count pages)';
  }

  @override
  String saveAllPages(int count) {
    return 'Save all $count';
  }

  @override
  String saveSomePages(int count) {
    return 'Save $count';
  }

  @override
  String get selectAll => 'Select all';

  @override
  String get selectNone => 'Select none';

  @override
  String get sharePicture => 'Share picture';

  @override
  String get shareGif => 'Share GIF';

  @override
  String get saveTo => 'Save to';

  @override
  String get saving => 'Saving…';

  @override
  String savingProgress(int done, int total) {
    return 'Saving $done/$total';
  }

  @override
  String get saveFailed => 'Couldn’t save. Please try again';

  @override
  String savedToPhotos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Saved $count to Photos',
      one: 'Saved to Photos',
    );
    return '$_temp0';
  }

  @override
  String savedToFolder(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Saved $count',
      one: 'Saved',
    );
    return '$_temp0';
  }

  @override
  String savedBeforeCancel(int count) {
    return 'Stopped. $count saved';
  }

  @override
  String savedSome(int saved, int failed) {
    return '$saved saved, $failed failed';
  }

  @override
  String get photosDenied =>
      'No access to Photos. Allow PixNote to add photos in system settings';

  @override
  String get noSpaceLeft => 'Not enough storage';

  @override
  String get makingGifPlain => 'Making GIF…';

  @override
  String makingGif(int percent) {
    return 'Making GIF $percent%';
  }

  @override
  String get preparingShare => 'Preparing picture…';

  @override
  String get shareFailed => 'Couldn’t share. Please try again';

  @override
  String get offlineNovels => 'Offline novels';

  @override
  String get offlineSave => 'Save offline';

  @override
  String get offlineSaveSeries => 'Save whole series offline';

  @override
  String get offlineStarted =>
      'Saving offline. See progress in Settings → Offline novels';

  @override
  String get offlineStop => 'Stop saving offline';

  @override
  String get offlineWaiting => 'Waiting';

  @override
  String offlineProgress(int done, int total) {
    return 'Saving $done/$total';
  }

  @override
  String get offlineSaved => 'Saved offline';

  @override
  String offlinePartly(int saved, int total) {
    return '$saved/$total saved';
  }

  @override
  String offlineDone(String title) {
    return '“$title” is saved offline';
  }

  @override
  String offlineSomeFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chapters',
      one: '1 chapter',
    );
    return '$_temp0 couldn’t be saved. You can continue later';
  }

  @override
  String get offlineFailed => 'Couldn’t save offline. Please try again';

  @override
  String get offlineUpdate => 'Check for new chapters';

  @override
  String get offlineContinue => 'Continue saving';

  @override
  String get offlineRemove => 'Remove offline copy';

  @override
  String get offlineRemoved => 'Offline copy removed';

  @override
  String get offlineEmpty =>
      'No novels saved offline yet.\nLong-press a novel, or use Save offline on a series or book page';

  @override
  String get offlineNote =>
      'Text, illustrations and covers are kept on this device, outside the image cache limit, and can be read without a connection.';

  @override
  String get backupAndRestore => 'Backup and restore';

  @override
  String get backUp => 'Export backup';

  @override
  String get restoreBackup => 'Restore from backup';

  @override
  String get backupNote =>
      'A backup holds settings, books, word replacements, reading progress, the block list, and browsing and search history. It doesn’t include your sign-in or offline novels.';

  @override
  String get backupDone => 'Backup saved';

  @override
  String get backupFailed => 'Couldn’t export the backup';

  @override
  String get backupInvalid => 'This isn’t a PixNote backup';

  @override
  String get backupTooNew =>
      'This backup is from a newer version. Update PixNote first';

  @override
  String get restoreConfirm =>
      'Replace the settings, books, reading progress and history on this device with the backup? This can’t be undone.';

  @override
  String get restore => 'Restore';

  @override
  String get restoreDone => 'Restored from backup';

  @override
  String get restoreFailed => 'Couldn’t restore the backup';

  @override
  String tagNamed(String name) {
    return '#$name';
  }
}
