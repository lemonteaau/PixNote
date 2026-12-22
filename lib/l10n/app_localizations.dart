import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ja'),
    Locale('ko'),
    Locale('zh'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  ];

  /// No description provided for @cancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get save;

  /// No description provided for @ok.
  ///
  /// In zh, this message translates to:
  /// **'确定'**
  String get ok;

  /// No description provided for @close.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get close;

  /// No description provided for @back.
  ///
  /// In zh, this message translates to:
  /// **'返回'**
  String get back;

  /// No description provided for @more.
  ///
  /// In zh, this message translates to:
  /// **'更多'**
  String get more;

  /// No description provided for @retry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get retry;

  /// No description provided for @loading.
  ///
  /// In zh, this message translates to:
  /// **'加载中'**
  String get loading;

  /// No description provided for @loadingEllipsis.
  ///
  /// In zh, this message translates to:
  /// **'正在加载…'**
  String get loadingEllipsis;

  /// No description provided for @endOfList.
  ///
  /// In zh, this message translates to:
  /// **'— 到底了 —'**
  String get endOfList;

  /// No description provided for @loadFailedTapRetry.
  ///
  /// In zh, this message translates to:
  /// **'加载失败，点这里重试'**
  String get loadFailedTapRetry;

  /// No description provided for @notLoadedTapRetry.
  ///
  /// In zh, this message translates to:
  /// **'没加载出来，点这里重试'**
  String get notLoadedTapRetry;

  /// No description provided for @copied.
  ///
  /// In zh, this message translates to:
  /// **'已复制'**
  String get copied;

  /// No description provided for @linkCopied.
  ///
  /// In zh, this message translates to:
  /// **'链接已复制'**
  String get linkCopied;

  /// No description provided for @copyLink.
  ///
  /// In zh, this message translates to:
  /// **'复制链接'**
  String get copyLink;

  /// No description provided for @openInBrowser.
  ///
  /// In zh, this message translates to:
  /// **'在浏览器中打开'**
  String get openInBrowser;

  /// No description provided for @cantOpenBrowser.
  ///
  /// In zh, this message translates to:
  /// **'打不开浏览器'**
  String get cantOpenBrowser;

  /// No description provided for @edit.
  ///
  /// In zh, this message translates to:
  /// **'编辑'**
  String get edit;

  /// No description provided for @delete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get delete;

  /// No description provided for @deleted.
  ///
  /// In zh, this message translates to:
  /// **'已删除'**
  String get deleted;

  /// No description provided for @done.
  ///
  /// In zh, this message translates to:
  /// **'完成'**
  String get done;

  /// No description provided for @search.
  ///
  /// In zh, this message translates to:
  /// **'搜索'**
  String get search;

  /// No description provided for @expand.
  ///
  /// In zh, this message translates to:
  /// **'展开'**
  String get expand;

  /// No description provided for @share.
  ///
  /// In zh, this message translates to:
  /// **'分享'**
  String get share;

  /// No description provided for @untitled.
  ///
  /// In zh, this message translates to:
  /// **'（无标题）'**
  String get untitled;

  /// No description provided for @comments.
  ///
  /// In zh, this message translates to:
  /// **'评论'**
  String get comments;

  /// Heart button and stat label, the verb/noun for a pixiv bookmark
  ///
  /// In zh, this message translates to:
  /// **'收藏'**
  String get bookmark;

  /// No description provided for @follow.
  ///
  /// In zh, this message translates to:
  /// **'关注'**
  String get follow;

  /// No description provided for @following.
  ///
  /// In zh, this message translates to:
  /// **'已关注'**
  String get following;

  /// No description provided for @author.
  ///
  /// In zh, this message translates to:
  /// **'作者'**
  String get author;

  /// No description provided for @aiGenerated.
  ///
  /// In zh, this message translates to:
  /// **'AI 生成'**
  String get aiGenerated;

  /// No description provided for @original.
  ///
  /// In zh, this message translates to:
  /// **'原创'**
  String get original;

  /// No description provided for @login.
  ///
  /// In zh, this message translates to:
  /// **'登录'**
  String get login;

  /// No description provided for @loginPixiv.
  ///
  /// In zh, this message translates to:
  /// **'登录 Pixiv'**
  String get loginPixiv;

  /// No description provided for @logout.
  ///
  /// In zh, this message translates to:
  /// **'退出登录'**
  String get logout;

  /// No description provided for @needLogin.
  ///
  /// In zh, this message translates to:
  /// **'需要登录 Pixiv'**
  String get needLogin;

  /// No description provided for @illusts.
  ///
  /// In zh, this message translates to:
  /// **'插画'**
  String get illusts;

  /// No description provided for @manga.
  ///
  /// In zh, this message translates to:
  /// **'漫画'**
  String get manga;

  /// No description provided for @novels.
  ///
  /// In zh, this message translates to:
  /// **'小说'**
  String get novels;

  /// No description provided for @ugoira.
  ///
  /// In zh, this message translates to:
  /// **'动图'**
  String get ugoira;

  /// count is already formatted (e.g. 1.2万 / 12K)
  ///
  /// In zh, this message translates to:
  /// **'{count} 浏览'**
  String views(String count);

  /// No description provided for @bookmarksCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 收藏'**
  String bookmarksCount(String count);

  /// No description provided for @seriesLabel.
  ///
  /// In zh, this message translates to:
  /// **'系列 · {title}'**
  String seriesLabel(String title);

  /// No description provided for @tabHome.
  ///
  /// In zh, this message translates to:
  /// **'首页'**
  String get tabHome;

  /// No description provided for @tabSearch.
  ///
  /// In zh, this message translates to:
  /// **'搜索'**
  String get tabSearch;

  /// No description provided for @tabMe.
  ///
  /// In zh, this message translates to:
  /// **'我的'**
  String get tabMe;

  /// No description provided for @refreshShortcut.
  ///
  /// In zh, this message translates to:
  /// **'刷新 (⌘R / F5)'**
  String get refreshShortcut;

  /// No description provided for @newWorks.
  ///
  /// In zh, this message translates to:
  /// **'有新作品'**
  String get newWorks;

  /// No description provided for @chanRecommended.
  ///
  /// In zh, this message translates to:
  /// **'推荐'**
  String get chanRecommended;

  /// No description provided for @chanRanking.
  ///
  /// In zh, this message translates to:
  /// **'排行'**
  String get chanRanking;

  /// No description provided for @chanNewest.
  ///
  /// In zh, this message translates to:
  /// **'新作'**
  String get chanNewest;

  /// No description provided for @chanAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get chanAll;

  /// Home group for illustrations and manga together
  ///
  /// In zh, this message translates to:
  /// **'图片'**
  String get groupArt;

  /// Home group: new works from followed authors
  ///
  /// In zh, this message translates to:
  /// **'关注'**
  String get groupFollow;

  /// No description provided for @commentsTotal.
  ///
  /// In zh, this message translates to:
  /// **'共 {count} 条评论'**
  String commentsTotal(int count);

  /// No description provided for @noComments.
  ///
  /// In zh, this message translates to:
  /// **'还没有评论'**
  String get noComments;

  /// No description provided for @commentsNotLoaded.
  ///
  /// In zh, this message translates to:
  /// **'评论没加载出来，点这里重试'**
  String get commentsNotLoaded;

  /// No description provided for @viewAllComments.
  ///
  /// In zh, this message translates to:
  /// **'查看全部评论'**
  String get viewAllComments;

  /// No description provided for @viewAllCommentsCount.
  ///
  /// In zh, this message translates to:
  /// **'查看全部 {count} 条评论'**
  String viewAllCommentsCount(int count);

  /// No description provided for @repliesNotLoaded.
  ///
  /// In zh, this message translates to:
  /// **'回复没加载出来，点这里重试'**
  String get repliesNotLoaded;

  /// No description provided for @moreReplies.
  ///
  /// In zh, this message translates to:
  /// **'展开更多回复'**
  String get moreReplies;

  /// No description provided for @showReplies.
  ///
  /// In zh, this message translates to:
  /// **'展开回复'**
  String get showReplies;

  /// No description provided for @justViewed.
  ///
  /// In zh, this message translates to:
  /// **'刚刚看过'**
  String get justViewed;

  /// Tab / stat listing bookmarked works
  ///
  /// In zh, this message translates to:
  /// **'收藏'**
  String get bookmarksTab;

  /// No description provided for @findIt.
  ///
  /// In zh, this message translates to:
  /// **'找到它'**
  String get findIt;

  /// No description provided for @inKind.
  ///
  /// In zh, this message translates to:
  /// **'在{kind}里'**
  String inKind(String kind);

  /// No description provided for @profileNotLoaded.
  ///
  /// In zh, this message translates to:
  /// **'资料没加载出来，点这里重试'**
  String get profileNotLoaded;

  /// Profile stat: how many users this one follows
  ///
  /// In zh, this message translates to:
  /// **'关注'**
  String get statFollowing;

  /// No description provided for @statWorks.
  ///
  /// In zh, this message translates to:
  /// **'作品'**
  String get statWorks;

  /// No description provided for @noBio.
  ///
  /// In zh, this message translates to:
  /// **'还没有简介'**
  String get noBio;

  /// No description provided for @searchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索标签或作品'**
  String get searchHint;

  /// No description provided for @trendingTags.
  ///
  /// In zh, this message translates to:
  /// **'热门标签'**
  String get trendingTags;

  /// No description provided for @trendingNotLoaded.
  ///
  /// In zh, this message translates to:
  /// **'热门标签没加载出来，点这里重试'**
  String get trendingNotLoaded;

  /// No description provided for @nothingYet.
  ///
  /// In zh, this message translates to:
  /// **'暂时没有'**
  String get nothingYet;

  /// No description provided for @recentSearches.
  ///
  /// In zh, this message translates to:
  /// **'最近搜索'**
  String get recentSearches;

  /// No description provided for @deleteAll.
  ///
  /// In zh, this message translates to:
  /// **'全部删除'**
  String get deleteAll;

  /// No description provided for @searchFor.
  ///
  /// In zh, this message translates to:
  /// **'搜索「{query}」'**
  String searchFor(String query);

  /// No description provided for @relatedWorks.
  ///
  /// In zh, this message translates to:
  /// **'相关作品'**
  String get relatedWorks;

  /// No description provided for @detailNotLoaded.
  ///
  /// In zh, this message translates to:
  /// **'详情没加载出来，点这里重试'**
  String get detailNotLoaded;

  /// No description provided for @allHiddenAi.
  ///
  /// In zh, this message translates to:
  /// **'这里只有 AI 生成的作品，已按设置隐藏'**
  String get allHiddenAi;

  /// No description provided for @emptyHere.
  ///
  /// In zh, this message translates to:
  /// **'这里还没有内容'**
  String get emptyHere;

  /// No description provided for @loginForFollowing.
  ///
  /// In zh, this message translates to:
  /// **'登录 Pixiv 后可以看关注的作者的新作'**
  String get loginForFollowing;

  /// No description provided for @loadFailedReason.
  ///
  /// In zh, this message translates to:
  /// **'没加载出来：{error}'**
  String loadFailedReason(String error);

  /// No description provided for @goLogin.
  ///
  /// In zh, this message translates to:
  /// **'去登录'**
  String get goLogin;

  /// No description provided for @serialized.
  ///
  /// In zh, this message translates to:
  /// **'连载'**
  String get serialized;

  /// Pill on a card: this novel is in a book the user put together
  ///
  /// In zh, this message translates to:
  /// **'书'**
  String get bookPill;

  /// No description provided for @unbookmark.
  ///
  /// In zh, this message translates to:
  /// **'取消收藏'**
  String get unbookmark;

  /// No description provided for @viewAuthor.
  ///
  /// In zh, this message translates to:
  /// **'看看作者 {name}'**
  String viewAuthor(String name);

  /// No description provided for @viewBook.
  ///
  /// In zh, this message translates to:
  /// **'看看所在的书「{title}」'**
  String viewBook(String title);

  /// No description provided for @mergeIntoBook.
  ///
  /// In zh, this message translates to:
  /// **'和同作者的其他篇合并成书'**
  String get mergeIntoBook;

  /// No description provided for @bookmarkedPublic.
  ///
  /// In zh, this message translates to:
  /// **'已公开收藏'**
  String get bookmarkedPublic;

  /// No description provided for @bookmarkedPrivate.
  ///
  /// In zh, this message translates to:
  /// **'已悄悄收藏'**
  String get bookmarkedPrivate;

  /// No description provided for @bookmarkVisibility.
  ///
  /// In zh, this message translates to:
  /// **'收藏方式'**
  String get bookmarkVisibility;

  /// No description provided for @bookmarkPublic.
  ///
  /// In zh, this message translates to:
  /// **'公开收藏'**
  String get bookmarkPublic;

  /// No description provided for @bookmarkPrivate.
  ///
  /// In zh, this message translates to:
  /// **'不公开收藏'**
  String get bookmarkPrivate;

  /// No description provided for @loginToBookmark.
  ///
  /// In zh, this message translates to:
  /// **'登录后才能收藏和关注'**
  String get loginToBookmark;

  /// No description provided for @failedReason.
  ///
  /// In zh, this message translates to:
  /// **'没成功：{error}'**
  String failedReason(String error);

  /// No description provided for @loadFailedCode.
  ///
  /// In zh, this message translates to:
  /// **'加载失败（{code}）'**
  String loadFailedCode(String code);

  /// No description provided for @loadFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载失败'**
  String get loadFailed;

  /// No description provided for @sessionExpired.
  ///
  /// In zh, this message translates to:
  /// **'登录已失效，请重新登录'**
  String get sessionExpired;

  /// No description provided for @loginFailedCode.
  ///
  /// In zh, this message translates to:
  /// **'登录失败（{code}）'**
  String loginFailedCode(String code);

  /// No description provided for @requestFailedCode.
  ///
  /// In zh, this message translates to:
  /// **'请求失败（{code}）'**
  String requestFailedCode(String code);

  /// No description provided for @textLoadFailedCode.
  ///
  /// In zh, this message translates to:
  /// **'正文加载失败（{code}）'**
  String textLoadFailedCode(String code);

  /// No description provided for @textFormatUnknown.
  ///
  /// In zh, this message translates to:
  /// **'正文格式无法识别'**
  String get textFormatUnknown;

  /// Me page tab: bookmarked illustrations; the tab row already says these are bookmarks in other languages
  ///
  /// In zh, this message translates to:
  /// **'插画收藏'**
  String get illustBookmarks;

  /// No description provided for @novelBookmarks.
  ///
  /// In zh, this message translates to:
  /// **'小说收藏'**
  String get novelBookmarks;

  /// No description provided for @history.
  ///
  /// In zh, this message translates to:
  /// **'浏览记录'**
  String get history;

  /// Me page tab: illustrations the user has viewed
  ///
  /// In zh, this message translates to:
  /// **'插画记录'**
  String get illustHistory;

  /// Me page tab: novels the user has viewed
  ///
  /// In zh, this message translates to:
  /// **'小说记录'**
  String get novelHistory;

  /// No description provided for @settings.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get settings;

  /// No description provided for @publicBookmarks.
  ///
  /// In zh, this message translates to:
  /// **'公开收藏'**
  String get publicBookmarks;

  /// Short line on the Me page login card
  ///
  /// In zh, this message translates to:
  /// **'看关注动态、收藏作品，并和 Pixiv 同步'**
  String get loginPitch;

  /// No description provided for @cantReachPixiv.
  ///
  /// In zh, this message translates to:
  /// **'连不上 Pixiv，检查网络或代理后再试'**
  String get cantReachPixiv;

  /// No description provided for @loginFailedRetry.
  ///
  /// In zh, this message translates to:
  /// **'登录没有成功，请再试一次'**
  String get loginFailedRetry;

  /// No description provided for @loginPageNotOpened.
  ///
  /// In zh, this message translates to:
  /// **'没能打开登录页，可以试试下面的其他方式'**
  String get loginPageNotOpened;

  /// No description provided for @loginPageUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'这台设备打不开登录页，可以用下面的其他方式'**
  String get loginPageUnsupported;

  /// No description provided for @noLoginResult.
  ///
  /// In zh, this message translates to:
  /// **'没有拿到登录结果，请再试一次'**
  String get noLoginResult;

  /// No description provided for @browserNotOpened.
  ///
  /// In zh, this message translates to:
  /// **'没能打开浏览器'**
  String get browserNotOpened;

  /// No description provided for @codeNotFound.
  ///
  /// In zh, this message translates to:
  /// **'没找到 code，请粘贴完整的 pixiv:// 链接'**
  String get codeNotFound;

  /// No description provided for @openLoginPageFirst.
  ///
  /// In zh, this message translates to:
  /// **'请先点「打开登录网页」并在网页里登录'**
  String get openLoginPageFirst;

  /// No description provided for @loginIntro.
  ///
  /// In zh, this message translates to:
  /// **'看关注的作者、收藏作品，和 Pixiv 同步。'**
  String get loginIntro;

  /// No description provided for @loggingIn.
  ///
  /// In zh, this message translates to:
  /// **'正在登录…'**
  String get loggingIn;

  /// No description provided for @loginWithPixiv.
  ///
  /// In zh, this message translates to:
  /// **'用 Pixiv 账号登录'**
  String get loginWithPixiv;

  /// No description provided for @otherWays.
  ///
  /// In zh, this message translates to:
  /// **'其他方式'**
  String get otherWays;

  /// No description provided for @loginPrivacy.
  ///
  /// In zh, this message translates to:
  /// **'PixNote 是非官方客户端，登录信息只保存在这台设备上。'**
  String get loginPrivacy;

  /// No description provided for @pasteCallback.
  ///
  /// In zh, this message translates to:
  /// **'粘贴回调链接'**
  String get pasteCallback;

  /// No description provided for @pasteCallbackHint.
  ///
  /// In zh, this message translates to:
  /// **'浏览器没跳回来时：打开登录网页，登录后复制 pixiv:// 开头的地址粘贴到这里。'**
  String get pasteCallbackHint;

  /// No description provided for @openLoginPage.
  ///
  /// In zh, this message translates to:
  /// **'打开登录网页'**
  String get openLoginPage;

  /// No description provided for @continueAction.
  ///
  /// In zh, this message translates to:
  /// **'继续'**
  String get continueAction;

  /// No description provided for @loginWithToken.
  ///
  /// In zh, this message translates to:
  /// **'用 refresh token 登录'**
  String get loginWithToken;

  /// No description provided for @tokenHint.
  ///
  /// In zh, this message translates to:
  /// **'从其他 Pixiv 客户端导出的 refresh token。'**
  String get tokenHint;

  /// No description provided for @cacheCleared.
  ///
  /// In zh, this message translates to:
  /// **'图片缓存已清除'**
  String get cacheCleared;

  /// No description provided for @cacheClearFailed.
  ///
  /// In zh, this message translates to:
  /// **'没能清除缓存'**
  String get cacheClearFailed;

  /// No description provided for @cacheLimitNote.
  ///
  /// In zh, this message translates to:
  /// **'图片缓存超过上限时，最久没看过的图片会先被删掉'**
  String get cacheLimitNote;

  /// No description provided for @noHistory.
  ///
  /// In zh, this message translates to:
  /// **'没有浏览记录'**
  String get noHistory;

  /// No description provided for @clearHistoryConfirm.
  ///
  /// In zh, this message translates to:
  /// **'清除全部 {count} 条浏览记录？清除后不能恢复。'**
  String clearHistoryConfirm(int count);

  /// No description provided for @clearHistory.
  ///
  /// In zh, this message translates to:
  /// **'清除浏览记录'**
  String get clearHistory;

  /// No description provided for @historyCleared.
  ///
  /// In zh, this message translates to:
  /// **'浏览记录已清除'**
  String get historyCleared;

  /// No description provided for @logoutNote.
  ///
  /// In zh, this message translates to:
  /// **'退出后，这台设备不再保存这个账号的登录信息。'**
  String get logoutNote;

  /// No description provided for @appearance.
  ///
  /// In zh, this message translates to:
  /// **'外观'**
  String get appearance;

  /// No description provided for @theme.
  ///
  /// In zh, this message translates to:
  /// **'主题'**
  String get theme;

  /// No description provided for @browsing.
  ///
  /// In zh, this message translates to:
  /// **'浏览'**
  String get browsing;

  /// No description provided for @hideAiNote.
  ///
  /// In zh, this message translates to:
  /// **'首页、搜索、作者页和相关作品里不显示 AI 生成的插画、漫画和小说，搜索也会请 Pixiv 排除它们。\"我的\"里的收藏和浏览记录不受影响。'**
  String get hideAiNote;

  /// No description provided for @hideAi.
  ///
  /// In zh, this message translates to:
  /// **'隐藏 AI 生成的作品'**
  String get hideAi;

  /// No description provided for @hideUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'隐藏失效作品'**
  String get hideUnavailable;

  /// No description provided for @hideUnavailableNote.
  ///
  /// In zh, this message translates to:
  /// **'失效作品指已删除、设为非公开或仅好友可见的作品。开启后所有列表都不显示它们，包括“我的”里的收藏。'**
  String get hideUnavailableNote;

  /// No description provided for @illustCards.
  ///
  /// In zh, this message translates to:
  /// **'插画卡片'**
  String get illustCards;

  /// No description provided for @cardText.
  ///
  /// In zh, this message translates to:
  /// **'卡片文字'**
  String get cardText;

  /// No description provided for @cardTextAll.
  ///
  /// In zh, this message translates to:
  /// **'完整'**
  String get cardTextAll;

  /// No description provided for @cardTextNoTitle.
  ///
  /// In zh, this message translates to:
  /// **'无标题'**
  String get cardTextNoTitle;

  /// No description provided for @cardTextNone.
  ///
  /// In zh, this message translates to:
  /// **'纯图片'**
  String get cardTextNone;

  /// No description provided for @illustCardsNote.
  ///
  /// In zh, this message translates to:
  /// **'插画和漫画在列表里的卡片。「无标题」只隐藏标题，「纯图片」连作者和收藏数也不显示，只剩图片；长按卡片仍能收藏。小说卡片不受影响。'**
  String get illustCardsNote;

  /// No description provided for @hideBarsOnScroll.
  ///
  /// In zh, this message translates to:
  /// **'滚动时收起顶栏和底栏'**
  String get hideBarsOnScroll;

  /// No description provided for @ratingBadges.
  ///
  /// In zh, this message translates to:
  /// **'卡片上的分级角标'**
  String get ratingBadges;

  /// No description provided for @ratingBadgesNote.
  ///
  /// In zh, this message translates to:
  /// **'作品详情里的 R-18 / R-18G 标签不受影响。'**
  String get ratingBadgesNote;

  /// No description provided for @network.
  ///
  /// In zh, this message translates to:
  /// **'网络'**
  String get network;

  /// No description provided for @directNote.
  ///
  /// In zh, this message translates to:
  /// **'在中国大陆不开代理访问 Pixiv：接口走 HTTP/3，图片不带域名直连 Pixiv 的服务器。用的是暂时没被封的路，随时可能失效。登录网页不经过这里，需要代理，或用 refresh token 登录。'**
  String get directNote;

  /// No description provided for @directConnect.
  ///
  /// In zh, this message translates to:
  /// **'直连（实验性）'**
  String get directConnect;

  /// No description provided for @storage.
  ///
  /// In zh, this message translates to:
  /// **'存储'**
  String get storage;

  /// No description provided for @clearImageCache.
  ///
  /// In zh, this message translates to:
  /// **'清除图片缓存'**
  String get clearImageCache;

  /// No description provided for @clearing.
  ///
  /// In zh, this message translates to:
  /// **'正在清除…'**
  String get clearing;

  /// No description provided for @cacheLimit.
  ///
  /// In zh, this message translates to:
  /// **'缓存上限'**
  String get cacheLimit;

  /// No description provided for @none.
  ///
  /// In zh, this message translates to:
  /// **'无'**
  String get none;

  /// No description provided for @itemsCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 条'**
  String itemsCount(int count);

  /// No description provided for @account.
  ///
  /// In zh, this message translates to:
  /// **'账号'**
  String get account;

  /// No description provided for @pixivAccount.
  ///
  /// In zh, this message translates to:
  /// **'Pixiv 账号'**
  String get pixivAccount;

  /// No description provided for @about.
  ///
  /// In zh, this message translates to:
  /// **'关于'**
  String get about;

  /// No description provided for @versionLabel.
  ///
  /// In zh, this message translates to:
  /// **'版本 {version}'**
  String versionLabel(String version);

  /// No description provided for @unofficialClient.
  ///
  /// In zh, this message translates to:
  /// **'非官方 Pixiv 客户端'**
  String get unofficialClient;

  /// No description provided for @followSystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get followSystem;

  /// No description provided for @themeLight.
  ///
  /// In zh, this message translates to:
  /// **'浅色'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In zh, this message translates to:
  /// **'深色'**
  String get themeDark;

  /// No description provided for @badgeAll.
  ///
  /// In zh, this message translates to:
  /// **'都显示'**
  String get badgeAll;

  /// No description provided for @badgeR18gOnly.
  ///
  /// In zh, this message translates to:
  /// **'仅 R-18G'**
  String get badgeR18gOnly;

  /// No description provided for @badgeNone.
  ///
  /// In zh, this message translates to:
  /// **'不显示'**
  String get badgeNone;

  /// No description provided for @accentOrange.
  ///
  /// In zh, this message translates to:
  /// **'活力橙'**
  String get accentOrange;

  /// No description provided for @accentCoral.
  ///
  /// In zh, this message translates to:
  /// **'珊瑚红'**
  String get accentCoral;

  /// No description provided for @accentPink.
  ///
  /// In zh, this message translates to:
  /// **'樱花粉'**
  String get accentPink;

  /// No description provided for @accentPurple.
  ///
  /// In zh, this message translates to:
  /// **'葡萄紫'**
  String get accentPurple;

  /// No description provided for @accentBlue.
  ///
  /// In zh, this message translates to:
  /// **'晴空蓝'**
  String get accentBlue;

  /// No description provided for @accentTeal.
  ///
  /// In zh, this message translates to:
  /// **'薄荷青'**
  String get accentTeal;

  /// No description provided for @accentGreen.
  ///
  /// In zh, this message translates to:
  /// **'森林绿'**
  String get accentGreen;

  /// No description provided for @custom.
  ///
  /// In zh, this message translates to:
  /// **'自定义'**
  String get custom;

  /// No description provided for @accentColor.
  ///
  /// In zh, this message translates to:
  /// **'主题色'**
  String get accentColor;

  /// No description provided for @hexHint.
  ///
  /// In zh, this message translates to:
  /// **'6 位十六进制色值，比如 FF8E00'**
  String get hexHint;

  /// No description provided for @colorTooLight.
  ///
  /// In zh, this message translates to:
  /// **'颜色很浅，在白色背景上可能看不清'**
  String get colorTooLight;

  /// No description provided for @customAccent.
  ///
  /// In zh, this message translates to:
  /// **'自定义主题色'**
  String get customAccent;

  /// No description provided for @language.
  ///
  /// In zh, this message translates to:
  /// **'语言'**
  String get language;

  /// No description provided for @justNow.
  ///
  /// In zh, this message translates to:
  /// **'刚刚'**
  String get justNow;

  /// No description provided for @minutesAgo.
  ///
  /// In zh, this message translates to:
  /// **'{count} 分钟前'**
  String minutesAgo(int count);

  /// No description provided for @hoursAgo.
  ///
  /// In zh, this message translates to:
  /// **'{count} 小时前'**
  String hoursAgo(int count);

  /// No description provided for @daysAgo.
  ///
  /// In zh, this message translates to:
  /// **'{count} 天前'**
  String daysAgo(int count);

  /// No description provided for @lessThanMinute.
  ///
  /// In zh, this message translates to:
  /// **'不到 1 分钟'**
  String get lessThanMinute;

  /// No description provided for @aboutMinutes.
  ///
  /// In zh, this message translates to:
  /// **'约 {count} 分钟'**
  String aboutMinutes(int count);

  /// No description provided for @aboutHours.
  ///
  /// In zh, this message translates to:
  /// **'约 {count} 小时'**
  String aboutHours(String count);

  /// No description provided for @charCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 字'**
  String charCount(String count);

  /// No description provided for @charCountTenThousand.
  ///
  /// In zh, this message translates to:
  /// **'{count} 万字'**
  String charCountTenThousand(String count);

  /// No description provided for @languageSystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get languageSystem;

  /// No description provided for @rename.
  ///
  /// In zh, this message translates to:
  /// **'重命名'**
  String get rename;

  /// No description provided for @addChapters.
  ///
  /// In zh, this message translates to:
  /// **'添加章节'**
  String get addChapters;

  /// No description provided for @replacements.
  ///
  /// In zh, this message translates to:
  /// **'替换词'**
  String get replacements;

  /// No description provided for @splitBook.
  ///
  /// In zh, this message translates to:
  /// **'拆开这本书'**
  String get splitBook;

  /// No description provided for @splitConfirmRules.
  ///
  /// In zh, this message translates to:
  /// **'拆开后这 {count} 篇会变回单独的小说，这本书的 {rules} 条替换词也会删掉'**
  String splitConfirmRules(int count, int rules);

  /// No description provided for @splitConfirm.
  ///
  /// In zh, this message translates to:
  /// **'拆开后这 {count} 篇会变回单独的小说'**
  String splitConfirm(int count);

  /// No description provided for @split.
  ///
  /// In zh, this message translates to:
  /// **'拆开'**
  String get split;

  /// No description provided for @splitDone.
  ///
  /// In zh, this message translates to:
  /// **'已拆开'**
  String get splitDone;

  /// No description provided for @removeFromBook.
  ///
  /// In zh, this message translates to:
  /// **'移出这本书'**
  String get removeFromBook;

  /// No description provided for @bookSplitLastOne.
  ///
  /// In zh, this message translates to:
  /// **'只剩一篇，书已拆开'**
  String get bookSplitLastOne;

  /// No description provided for @book.
  ///
  /// In zh, this message translates to:
  /// **'书'**
  String get book;

  /// No description provided for @bookGone.
  ///
  /// In zh, this message translates to:
  /// **'这本书已经拆开了'**
  String get bookGone;

  /// No description provided for @chaptersCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 章'**
  String chaptersCount(int count);

  /// No description provided for @continueChapter.
  ///
  /// In zh, this message translates to:
  /// **'继续读第 {n} 章'**
  String continueChapter(int n);

  /// No description provided for @startChapterOne.
  ///
  /// In zh, this message translates to:
  /// **'从第 1 章开始读'**
  String get startChapterOne;

  /// No description provided for @bookNote.
  ///
  /// In zh, this message translates to:
  /// **'这几篇当成一本书来读：上一章、下一章按这里的顺序走，替换词对每一章都生效。拖右边的把手调整顺序，长按一章可以移出。书只存在这台设备上。'**
  String get bookNote;

  /// Title of the page listing a Pixiv series' chapters
  ///
  /// In zh, this message translates to:
  /// **'系列'**
  String get series;

  /// Series chapter list, signed out: chapters a guest cannot open are left out, so they are not numbered
  ///
  /// In zh, this message translates to:
  /// **'未登录时只列出能阅读的章节'**
  String get seriesGuestNote;

  /// Series chapter list: marks the chapter the user came from
  ///
  /// In zh, this message translates to:
  /// **'在读'**
  String get readingNow;

  /// Novel reader: floating button that scrolls back to the start (screen reader label)
  ///
  /// In zh, this message translates to:
  /// **'回到顶部'**
  String get backToTop;

  /// No description provided for @chapterN.
  ///
  /// In zh, this message translates to:
  /// **'第 {n} 章'**
  String chapterN(int n);

  /// No description provided for @dragToReorder.
  ///
  /// In zh, this message translates to:
  /// **'拖动排序'**
  String get dragToReorder;

  /// No description provided for @readFinished.
  ///
  /// In zh, this message translates to:
  /// **'读完了'**
  String get readFinished;

  /// No description provided for @readPercent.
  ///
  /// In zh, this message translates to:
  /// **'读到 {percent}%'**
  String readPercent(int percent);

  /// No description provided for @bookTitle.
  ///
  /// In zh, this message translates to:
  /// **'书名'**
  String get bookTitle;

  /// No description provided for @bookMade.
  ///
  /// In zh, this message translates to:
  /// **'已合并成书'**
  String get bookMade;

  /// No description provided for @addedToBook.
  ///
  /// In zh, this message translates to:
  /// **'已加入这本书'**
  String get addedToBook;

  /// No description provided for @makeBook.
  ///
  /// In zh, this message translates to:
  /// **'合并成书'**
  String get makeBook;

  /// No description provided for @makeBookNote.
  ///
  /// In zh, this message translates to:
  /// **'从 {author} 的小说里选出同一个故事的几篇，合成一本书，按发布时间排好，之后可以拖动调整。pixiv 系列本来就是一本，不在这里。'**
  String makeBookNote(String author);

  /// No description provided for @addToBookNote.
  ///
  /// In zh, this message translates to:
  /// **'选的几篇会按发布时间接在「{title}」后面。'**
  String addToBookNote(String title);

  /// No description provided for @inOtherBook.
  ///
  /// In zh, this message translates to:
  /// **'在「{title}」里，会一起并进来'**
  String inOtherBook(String title);

  /// No description provided for @pickAtLeastTwo.
  ///
  /// In zh, this message translates to:
  /// **'至少选两篇'**
  String get pickAtLeastTwo;

  /// No description provided for @mergeN.
  ///
  /// In zh, this message translates to:
  /// **'合并 {count} 篇'**
  String mergeN(int count);

  /// No description provided for @pickToAdd.
  ///
  /// In zh, this message translates to:
  /// **'选要加入的篇'**
  String get pickToAdd;

  /// No description provided for @addN.
  ///
  /// In zh, this message translates to:
  /// **'加入 {count} 篇'**
  String addN(int count);

  /// No description provided for @loginForAuthorNovels.
  ///
  /// In zh, this message translates to:
  /// **'登录后才能看到作者的全部小说'**
  String get loginForAuthorNovels;

  /// No description provided for @nothingToMerge.
  ///
  /// In zh, this message translates to:
  /// **'{author} 没有别的单篇小说可以合并'**
  String nothingToMerge(String author);

  /// No description provided for @nothingToAdd.
  ///
  /// In zh, this message translates to:
  /// **'{author} 没有别的单篇小说可以加入'**
  String nothingToAdd(String author);

  /// No description provided for @fontSize.
  ///
  /// In zh, this message translates to:
  /// **'字号'**
  String get fontSize;

  /// No description provided for @lineSpacing.
  ///
  /// In zh, this message translates to:
  /// **'行距'**
  String get lineSpacing;

  /// No description provided for @paragraphSpacing.
  ///
  /// In zh, this message translates to:
  /// **'段距'**
  String get paragraphSpacing;

  /// Reader setting: how bold the novel body text is
  ///
  /// In zh, this message translates to:
  /// **'字重'**
  String get fontWeight;

  /// No description provided for @weightLight.
  ///
  /// In zh, this message translates to:
  /// **'细'**
  String get weightLight;

  /// No description provided for @weightRegular.
  ///
  /// In zh, this message translates to:
  /// **'常规'**
  String get weightRegular;

  /// No description provided for @weightMedium.
  ///
  /// In zh, this message translates to:
  /// **'中'**
  String get weightMedium;

  /// No description provided for @weightSemibold.
  ///
  /// In zh, this message translates to:
  /// **'半粗'**
  String get weightSemibold;

  /// No description provided for @weightBold.
  ///
  /// In zh, this message translates to:
  /// **'粗'**
  String get weightBold;

  /// No description provided for @background.
  ///
  /// In zh, this message translates to:
  /// **'背景'**
  String get background;

  /// Switch for showing ruby (furigana) above text
  ///
  /// In zh, this message translates to:
  /// **'注音'**
  String get ruby;

  /// No description provided for @autoScroll.
  ///
  /// In zh, this message translates to:
  /// **'自动播放'**
  String get autoScroll;

  /// No description provided for @stop.
  ///
  /// In zh, this message translates to:
  /// **'停止'**
  String get stop;

  /// No description provided for @start.
  ///
  /// In zh, this message translates to:
  /// **'开始'**
  String get start;

  /// No description provided for @autoNext.
  ///
  /// In zh, this message translates to:
  /// **'自动进入下一话'**
  String get autoNext;

  /// No description provided for @off.
  ///
  /// In zh, this message translates to:
  /// **'关'**
  String get off;

  /// No description provided for @seconds.
  ///
  /// In zh, this message translates to:
  /// **'{count} 秒'**
  String seconds(int count);

  /// No description provided for @notSet.
  ///
  /// In zh, this message translates to:
  /// **'未设置'**
  String get notSet;

  /// No description provided for @contents.
  ///
  /// In zh, this message translates to:
  /// **'目录'**
  String get contents;

  /// No description provided for @bgAuto.
  ///
  /// In zh, this message translates to:
  /// **'跟随'**
  String get bgAuto;

  /// No description provided for @bgWhite.
  ///
  /// In zh, this message translates to:
  /// **'白'**
  String get bgWhite;

  /// No description provided for @bgSepia.
  ///
  /// In zh, this message translates to:
  /// **'米黄'**
  String get bgSepia;

  /// No description provided for @bgGreen.
  ///
  /// In zh, this message translates to:
  /// **'护眼'**
  String get bgGreen;

  /// No description provided for @bgDark.
  ///
  /// In zh, this message translates to:
  /// **'夜间'**
  String get bgDark;

  /// No description provided for @pageN.
  ///
  /// In zh, this message translates to:
  /// **'第 {n} 页'**
  String pageN(int n);

  /// No description provided for @copyParagraph.
  ///
  /// In zh, this message translates to:
  /// **'复制这段'**
  String get copyParagraph;

  /// No description provided for @copyAll.
  ///
  /// In zh, this message translates to:
  /// **'复制全文'**
  String get copyAll;

  /// No description provided for @loginForText.
  ///
  /// In zh, this message translates to:
  /// **'登录后才能看正文'**
  String get loginForText;

  /// No description provided for @textNotLoaded.
  ///
  /// In zh, this message translates to:
  /// **'正文没加载出来'**
  String get textNotLoaded;

  /// No description provided for @releaseForNext.
  ///
  /// In zh, this message translates to:
  /// **'松手进入下一话'**
  String get releaseForNext;

  /// No description provided for @pullForNext.
  ///
  /// In zh, this message translates to:
  /// **'上拉进入下一话'**
  String get pullForNext;

  /// No description provided for @speedN.
  ///
  /// In zh, this message translates to:
  /// **'速度 {speed}'**
  String speedN(int speed);

  /// No description provided for @nextInSeconds.
  ///
  /// In zh, this message translates to:
  /// **'{count} 秒后进入下一话'**
  String nextInSeconds(int count);

  /// No description provided for @now.
  ///
  /// In zh, this message translates to:
  /// **'立即'**
  String get now;

  /// No description provided for @bookLabel.
  ///
  /// In zh, this message translates to:
  /// **'书 · {title}'**
  String bookLabel(String title);

  /// No description provided for @chapterOf.
  ///
  /// In zh, this message translates to:
  /// **'第 {n}/{total} 章'**
  String chapterOf(int n, int total);

  /// No description provided for @continueReadingPercent.
  ///
  /// In zh, this message translates to:
  /// **'继续阅读 {percent}%'**
  String continueReadingPercent(String percent);

  /// No description provided for @theEnd.
  ///
  /// In zh, this message translates to:
  /// **'本篇完'**
  String get theEnd;

  /// No description provided for @nextEpisode.
  ///
  /// In zh, this message translates to:
  /// **'下一话'**
  String get nextEpisode;

  /// No description provided for @continueReading.
  ///
  /// In zh, this message translates to:
  /// **'继续读'**
  String get continueReading;

  /// No description provided for @keepPullingForNext.
  ///
  /// In zh, this message translates to:
  /// **'继续上拉，进入下一话'**
  String get keepPullingForNext;

  /// No description provided for @prevEpisode.
  ///
  /// In zh, this message translates to:
  /// **'上一话'**
  String get prevEpisode;

  /// No description provided for @commentsCount.
  ///
  /// In zh, this message translates to:
  /// **'评论 {count}'**
  String commentsCount(String count);

  /// No description provided for @jumpToPage.
  ///
  /// In zh, this message translates to:
  /// **'跳到第 {n} 页'**
  String jumpToPage(int n);

  /// No description provided for @illustration.
  ///
  /// In zh, this message translates to:
  /// **'插图'**
  String get illustration;

  /// No description provided for @imageLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'图片加载失败'**
  String get imageLoadFailed;

  /// No description provided for @scopeSingle.
  ///
  /// In zh, this message translates to:
  /// **'只对这一篇生效'**
  String get scopeSingle;

  /// No description provided for @scopeBook.
  ///
  /// In zh, this message translates to:
  /// **'对整本书的每一章生效'**
  String get scopeBook;

  /// No description provided for @scopeBookNamed.
  ///
  /// In zh, this message translates to:
  /// **'对书「{title}」的每一章生效'**
  String scopeBookNamed(String title);

  /// No description provided for @scopeSeries.
  ///
  /// In zh, this message translates to:
  /// **'对整个系列的每一章生效'**
  String get scopeSeries;

  /// No description provided for @scopeSeriesNamed.
  ///
  /// In zh, this message translates to:
  /// **'对系列「{title}」的每一章生效'**
  String scopeSeriesNamed(String title);

  /// No description provided for @ruleDelete.
  ///
  /// In zh, this message translates to:
  /// **'删掉「{from}」'**
  String ruleDelete(String from);

  /// No description provided for @ruleReplace.
  ///
  /// In zh, this message translates to:
  /// **'「{from}」→「{to}」'**
  String ruleReplace(String from, String to);

  /// No description provided for @disable.
  ///
  /// In zh, this message translates to:
  /// **'停用'**
  String get disable;

  /// No description provided for @enable.
  ///
  /// In zh, this message translates to:
  /// **'启用'**
  String get enable;

  /// No description provided for @addReplacement.
  ///
  /// In zh, this message translates to:
  /// **'添加替换词'**
  String get addReplacement;

  /// No description provided for @rules.
  ///
  /// In zh, this message translates to:
  /// **'规则'**
  String get rules;

  /// No description provided for @fullTextSearch.
  ///
  /// In zh, this message translates to:
  /// **'全文搜索'**
  String get fullTextSearch;

  /// No description provided for @countEachWord.
  ///
  /// In zh, this message translates to:
  /// **'统计每个词在全书出现几次'**
  String get countEachWord;

  /// No description provided for @replaceNote.
  ///
  /// In zh, this message translates to:
  /// **'只改显示的文字，不改原文，注音和链接地址不受影响。几个词重叠时，较长的那个优先；换上去的字不会再被替换。点一条看它在哪些地方生效，长按编辑或删除。'**
  String get replaceNote;

  /// No description provided for @disabled.
  ///
  /// In zh, this message translates to:
  /// **'已停用'**
  String get disabled;

  /// No description provided for @notFoundIn.
  ///
  /// In zh, this message translates to:
  /// **'没找到'**
  String get notFoundIn;

  /// No description provided for @notFoundLoaded.
  ///
  /// In zh, this message translates to:
  /// **'没找到（已载入的章节里）'**
  String get notFoundLoaded;

  /// No description provided for @hitCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 处'**
  String hitCount(int count);

  /// No description provided for @hitCountLoaded.
  ///
  /// In zh, this message translates to:
  /// **'{count} 处（已载入的章节里）'**
  String hitCountLoaded(int count);

  /// No description provided for @foundN.
  ///
  /// In zh, this message translates to:
  /// **'找到 {count} 处'**
  String foundN(int count);

  /// No description provided for @foundNListed.
  ///
  /// In zh, this message translates to:
  /// **'找到 {count} 处，只列出前 {listed} 处'**
  String foundNListed(int count, int listed);

  /// No description provided for @nothingFound.
  ///
  /// In zh, this message translates to:
  /// **'没有找到'**
  String get nothingFound;

  /// No description provided for @searchReplaced.
  ///
  /// In zh, this message translates to:
  /// **'搜替换后的文字'**
  String get searchReplaced;

  /// No description provided for @editReplacement.
  ///
  /// In zh, this message translates to:
  /// **'编辑替换'**
  String get editReplacement;

  /// No description provided for @replaceWith.
  ///
  /// In zh, this message translates to:
  /// **'替换为…'**
  String get replaceWith;

  /// No description provided for @replacementDetail.
  ///
  /// In zh, this message translates to:
  /// **'替换详情'**
  String get replacementDetail;

  /// No description provided for @ruleGone.
  ///
  /// In zh, this message translates to:
  /// **'这条替换已经删除'**
  String get ruleGone;

  /// No description provided for @searching.
  ///
  /// In zh, this message translates to:
  /// **'正在查找…'**
  String get searching;

  /// No description provided for @notFoundInBook.
  ///
  /// In zh, this message translates to:
  /// **'全书里没有找到「{from}」'**
  String notFoundInBook(String from);

  /// No description provided for @replacedN.
  ///
  /// In zh, this message translates to:
  /// **'替换了 {count} 处'**
  String replacedN(int count);

  /// No description provided for @replacedNChapters.
  ///
  /// In zh, this message translates to:
  /// **'替换了 {count} 处，在 {chapters} 章里'**
  String replacedNChapters(int count, int chapters);

  /// No description provided for @pausedN.
  ///
  /// In zh, this message translates to:
  /// **'停用中；启用后会替换 {count} 处'**
  String pausedN(int count);

  /// No description provided for @pausedNChapters.
  ///
  /// In zh, this message translates to:
  /// **'停用中；启用后会替换 {count} 处，在 {chapters} 章里'**
  String pausedNChapters(int count, int chapters);

  /// No description provided for @enterWordFirst.
  ///
  /// In zh, this message translates to:
  /// **'先填要替换的词'**
  String get enterWordFirst;

  /// No description provided for @wordAlreadyReplaced.
  ///
  /// In zh, this message translates to:
  /// **'这个词已经有替换了'**
  String get wordAlreadyReplaced;

  /// No description provided for @editReplacementTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑替换词'**
  String get editReplacementTitle;

  /// No description provided for @originalWord.
  ///
  /// In zh, this message translates to:
  /// **'原文里的词'**
  String get originalWord;

  /// No description provided for @replaceWithHint.
  ///
  /// In zh, this message translates to:
  /// **'换成（留空就是删掉）'**
  String get replaceWithHint;

  /// No description provided for @removedMark.
  ///
  /// In zh, this message translates to:
  /// **'（删除）'**
  String get removedMark;

  /// No description provided for @noReplacements.
  ///
  /// In zh, this message translates to:
  /// **'还没有替换词'**
  String get noReplacements;

  /// No description provided for @replaceEmptyNote.
  ///
  /// In zh, this message translates to:
  /// **'把译名、称呼或错字换成你习惯的写法，读的时候自动替换。也可以先在「全文搜索」里找到它再替换。'**
  String get replaceEmptyNote;

  /// No description provided for @searchBookText.
  ///
  /// In zh, this message translates to:
  /// **'搜索全书的文字'**
  String get searchBookText;

  /// No description provided for @chapterListNotLoaded.
  ///
  /// In zh, this message translates to:
  /// **'章节列表没加载出来，点这里重试'**
  String get chapterListNotLoaded;

  /// No description provided for @fetchingChapters.
  ///
  /// In zh, this message translates to:
  /// **'正在获取章节列表…'**
  String get fetchingChapters;

  /// No description provided for @loadingChapterN.
  ///
  /// In zh, this message translates to:
  /// **'正在载入第 {n}/{total} 章'**
  String loadingChapterN(int n, int total);

  /// No description provided for @chaptersFailed.
  ///
  /// In zh, this message translates to:
  /// **'有 {count} 章没载入，点这里重试'**
  String chaptersFailed(int count);

  /// No description provided for @allChaptersLoaded.
  ///
  /// In zh, this message translates to:
  /// **'已载入全部 {count} 章'**
  String allChaptersLoaded(int count);

  /// No description provided for @chapterNTitle.
  ///
  /// In zh, this message translates to:
  /// **'第 {n} 章 · {title}'**
  String chapterNTitle(int n, String title);

  /// No description provided for @checkForUpdates.
  ///
  /// In zh, this message translates to:
  /// **'检查更新'**
  String get checkForUpdates;

  /// No description provided for @autoCheckUpdates.
  ///
  /// In zh, this message translates to:
  /// **'自动检查更新'**
  String get autoCheckUpdates;

  /// No description provided for @updateChecking.
  ///
  /// In zh, this message translates to:
  /// **'检查中…'**
  String get updateChecking;

  /// No description provided for @updateUpToDate.
  ///
  /// In zh, this message translates to:
  /// **'已是最新'**
  String get updateUpToDate;

  /// No description provided for @updateAvailable.
  ///
  /// In zh, this message translates to:
  /// **'新版本 {version}'**
  String updateAvailable(String version);

  /// No description provided for @updateCheckFailed.
  ///
  /// In zh, this message translates to:
  /// **'检查失败'**
  String get updateCheckFailed;

  /// No description provided for @updateLatestToast.
  ///
  /// In zh, this message translates to:
  /// **'已是最新版本'**
  String get updateLatestToast;

  /// No description provided for @updateUnreachable.
  ///
  /// In zh, this message translates to:
  /// **'没能连上 GitHub，稍后再试'**
  String get updateUnreachable;

  /// No description provided for @updateSkipped.
  ///
  /// In zh, this message translates to:
  /// **'不再提醒 {version}，可以在设置里手动检查'**
  String updateSkipped(String version);

  /// No description provided for @currentVersion.
  ///
  /// In zh, this message translates to:
  /// **'当前 {version}'**
  String currentVersion(String version);

  /// No description provided for @releasedOn.
  ///
  /// In zh, this message translates to:
  /// **'{date} 发布'**
  String releasedOn(String date);

  /// No description provided for @newVersionFound.
  ///
  /// In zh, this message translates to:
  /// **'发现新版本'**
  String get newVersionFound;

  /// No description provided for @downloadUpdate.
  ///
  /// In zh, this message translates to:
  /// **'下载新版本'**
  String get downloadUpdate;

  /// No description provided for @downloadOnGitHub.
  ///
  /// In zh, this message translates to:
  /// **'去 GitHub 下载'**
  String get downloadOnGitHub;

  /// No description provided for @skipThisVersion.
  ///
  /// In zh, this message translates to:
  /// **'跳过这个版本'**
  String get skipThisVersion;

  /// No description provided for @updateLater.
  ///
  /// In zh, this message translates to:
  /// **'以后再说'**
  String get updateLater;

  /// No description provided for @updateDownloading.
  ///
  /// In zh, this message translates to:
  /// **'下载中 {percent}%'**
  String updateDownloading(int percent);

  /// No description provided for @updateDownloadingPlain.
  ///
  /// In zh, this message translates to:
  /// **'下载中…'**
  String get updateDownloadingPlain;

  /// No description provided for @updateVerifying.
  ///
  /// In zh, this message translates to:
  /// **'校验中…'**
  String get updateVerifying;

  /// No description provided for @installUpdate.
  ///
  /// In zh, this message translates to:
  /// **'安装'**
  String get installUpdate;

  /// No description provided for @cancelDownload.
  ///
  /// In zh, this message translates to:
  /// **'取消下载'**
  String get cancelDownload;

  /// No description provided for @retryDownload.
  ///
  /// In zh, this message translates to:
  /// **'重新下载'**
  String get retryDownload;

  /// No description provided for @updateDownloadFailed.
  ///
  /// In zh, this message translates to:
  /// **'下载失败，可以重试或去 GitHub 下载'**
  String get updateDownloadFailed;

  /// No description provided for @updateFileBroken.
  ///
  /// In zh, this message translates to:
  /// **'下载的文件校验没通过，请重新下载'**
  String get updateFileBroken;

  /// No description provided for @updateInstallFailed.
  ///
  /// In zh, this message translates to:
  /// **'打不开安装程序'**
  String get updateInstallFailed;

  /// No description provided for @filter.
  ///
  /// In zh, this message translates to:
  /// **'筛选'**
  String get filter;

  /// No description provided for @novelFilterTitle.
  ///
  /// In zh, this message translates to:
  /// **'筛选小说'**
  String get novelFilterTitle;

  /// No description provided for @filterMinChars.
  ///
  /// In zh, this message translates to:
  /// **'字数至少'**
  String get filterMinChars;

  /// No description provided for @filterMinBookmarks.
  ///
  /// In zh, this message translates to:
  /// **'收藏至少'**
  String get filterMinBookmarks;

  /// No description provided for @filterAny.
  ///
  /// In zh, this message translates to:
  /// **'不限'**
  String get filterAny;

  /// No description provided for @filterReset.
  ///
  /// In zh, this message translates to:
  /// **'重置'**
  String get filterReset;

  /// No description provided for @filterNote.
  ///
  /// In zh, this message translates to:
  /// **'Pixiv 的搜索不能按字数和收藏筛选，这里边加载边筛，条件越严找得越慢'**
  String get filterNote;

  /// No description provided for @allHiddenFilter.
  ///
  /// In zh, this message translates to:
  /// **'没有符合筛选条件的小说'**
  String get allHiddenFilter;

  /// No description provided for @keepLooking.
  ///
  /// In zh, this message translates to:
  /// **'跳过了很多不符合条件的作品，点此继续找'**
  String get keepLooking;

  /// No description provided for @play.
  ///
  /// In zh, this message translates to:
  /// **'播放'**
  String get play;

  /// No description provided for @playFromHere.
  ///
  /// In zh, this message translates to:
  /// **'从这里播放'**
  String get playFromHere;

  /// No description provided for @pause.
  ///
  /// In zh, this message translates to:
  /// **'暂停'**
  String get pause;

  /// No description provided for @playback.
  ///
  /// In zh, this message translates to:
  /// **'图片播放'**
  String get playback;

  /// No description provided for @playerInterval.
  ///
  /// In zh, this message translates to:
  /// **'每张停留'**
  String get playerInterval;

  /// No description provided for @playerWaitForLoad.
  ///
  /// In zh, this message translates to:
  /// **'等图片加载好再翻'**
  String get playerWaitForLoad;

  /// No description provided for @playbackNote.
  ///
  /// In zh, this message translates to:
  /// **'点列表上方的播放按钮，或长按作品选“从这里播放”，全屏连着看插画。不等加载时，到点还没加载好的图片会跳过。'**
  String get playbackNote;

  /// No description provided for @playerEnded.
  ///
  /// In zh, this message translates to:
  /// **'播完了'**
  String get playerEnded;

  /// No description provided for @playFromStart.
  ///
  /// In zh, this message translates to:
  /// **'从头播放'**
  String get playFromStart;

  /// No description provided for @playerLoadMoreFailed.
  ///
  /// In zh, this message translates to:
  /// **'没能加载更多'**
  String get playerLoadMoreFailed;

  /// No description provided for @playerNothingPlayable.
  ///
  /// In zh, this message translates to:
  /// **'接连几十张都没加载出来'**
  String get playerNothingPlayable;

  /// No description provided for @zoomIn.
  ///
  /// In zh, this message translates to:
  /// **'放大查看'**
  String get zoomIn;

  /// No description provided for @workDetails.
  ///
  /// In zh, this message translates to:
  /// **'作品详情'**
  String get workDetails;

  /// No description provided for @episodeN.
  ///
  /// In zh, this message translates to:
  /// **'第 {n} 话'**
  String episodeN(int n);

  /// No description provided for @episodesCount.
  ///
  /// In zh, this message translates to:
  /// **'共 {count} 话'**
  String episodesCount(int count);

  /// No description provided for @pagesCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 页'**
  String pagesCount(int count);

  /// No description provided for @isFirstEpisode.
  ///
  /// In zh, this message translates to:
  /// **'这是第一话'**
  String get isFirstEpisode;

  /// No description provided for @isLatestEpisode.
  ///
  /// In zh, this message translates to:
  /// **'已经是最新一话'**
  String get isLatestEpisode;

  /// No description provided for @readFromFirst.
  ///
  /// In zh, this message translates to:
  /// **'从第 1 话看起'**
  String get readFromFirst;

  /// No description provided for @blockMenu.
  ///
  /// In zh, this message translates to:
  /// **'屏蔽…'**
  String get blockMenu;

  /// No description provided for @block.
  ///
  /// In zh, this message translates to:
  /// **'屏蔽'**
  String get block;

  /// No description provided for @unblock.
  ///
  /// In zh, this message translates to:
  /// **'取消屏蔽'**
  String get unblock;

  /// No description provided for @blockThing.
  ///
  /// In zh, this message translates to:
  /// **'屏蔽{what}'**
  String blockThing(String what);

  /// No description provided for @unblockThing.
  ///
  /// In zh, this message translates to:
  /// **'取消屏蔽{what}'**
  String unblockThing(String what);

  /// No description provided for @thisWork.
  ///
  /// In zh, this message translates to:
  /// **'这个作品'**
  String get thisWork;

  /// No description provided for @authorNamed.
  ///
  /// In zh, this message translates to:
  /// **'作者 {name}'**
  String authorNamed(String name);

  /// No description provided for @blockNote.
  ///
  /// In zh, this message translates to:
  /// **'屏蔽后不再出现在首页、搜索和相关作品里'**
  String get blockNote;

  /// No description provided for @blockedToast.
  ///
  /// In zh, this message translates to:
  /// **'已屏蔽，可在设置里取消'**
  String get blockedToast;

  /// No description provided for @unblocked.
  ///
  /// In zh, this message translates to:
  /// **'已取消屏蔽'**
  String get unblocked;

  /// No description provided for @blockManage.
  ///
  /// In zh, this message translates to:
  /// **'屏蔽管理'**
  String get blockManage;

  /// No description provided for @blockManageNote.
  ///
  /// In zh, this message translates to:
  /// **'带有这些标签、出自这些作者的作品，以及单独屏蔽的作品，不会出现在首页、搜索、排行榜和相关作品里。\"我的\"里的收藏和浏览记录不受影响。'**
  String get blockManageNote;

  /// No description provided for @blockedTags.
  ///
  /// In zh, this message translates to:
  /// **'标签'**
  String get blockedTags;

  /// No description provided for @blockedAuthors.
  ///
  /// In zh, this message translates to:
  /// **'作者'**
  String get blockedAuthors;

  /// No description provided for @blockedWorks.
  ///
  /// In zh, this message translates to:
  /// **'作品'**
  String get blockedWorks;

  /// No description provided for @blockAddTag.
  ///
  /// In zh, this message translates to:
  /// **'添加标签'**
  String get blockAddTag;

  /// No description provided for @blockTagHint.
  ///
  /// In zh, this message translates to:
  /// **'标签名，不用加 #'**
  String get blockTagHint;

  /// No description provided for @allHiddenBlocked.
  ///
  /// In zh, this message translates to:
  /// **'这里的作品都按你的设置隐藏了'**
  String get allHiddenBlocked;

  /// No description provided for @publicOnes.
  ///
  /// In zh, this message translates to:
  /// **'公开'**
  String get publicOnes;

  /// No description provided for @privateOnes.
  ///
  /// In zh, this message translates to:
  /// **'私密'**
  String get privateOnes;

  /// No description provided for @saveOriginal.
  ///
  /// In zh, this message translates to:
  /// **'保存原图'**
  String get saveOriginal;

  /// No description provided for @saveGif.
  ///
  /// In zh, this message translates to:
  /// **'保存为 GIF'**
  String get saveGif;

  /// No description provided for @saveThisPage.
  ///
  /// In zh, this message translates to:
  /// **'保存这一张原图'**
  String get saveThisPage;

  /// No description provided for @savePagesOf.
  ///
  /// In zh, this message translates to:
  /// **'保存多张（共 {count} 张）'**
  String savePagesOf(int count);

  /// No description provided for @saveAllPages.
  ///
  /// In zh, this message translates to:
  /// **'保存全部 {count} 张'**
  String saveAllPages(int count);

  /// No description provided for @saveSomePages.
  ///
  /// In zh, this message translates to:
  /// **'保存 {count} 张'**
  String saveSomePages(int count);

  /// No description provided for @selectAll.
  ///
  /// In zh, this message translates to:
  /// **'全选'**
  String get selectAll;

  /// No description provided for @selectNone.
  ///
  /// In zh, this message translates to:
  /// **'全不选'**
  String get selectNone;

  /// No description provided for @sharePicture.
  ///
  /// In zh, this message translates to:
  /// **'分享图片'**
  String get sharePicture;

  /// No description provided for @shareGif.
  ///
  /// In zh, this message translates to:
  /// **'分享 GIF'**
  String get shareGif;

  /// No description provided for @saveTo.
  ///
  /// In zh, this message translates to:
  /// **'保存到'**
  String get saveTo;

  /// No description provided for @saving.
  ///
  /// In zh, this message translates to:
  /// **'正在保存…'**
  String get saving;

  /// No description provided for @savingProgress.
  ///
  /// In zh, this message translates to:
  /// **'正在保存 {done}/{total}'**
  String savingProgress(int done, int total);

  /// No description provided for @saveFailed.
  ///
  /// In zh, this message translates to:
  /// **'没保存成功，请再试一次'**
  String get saveFailed;

  /// No description provided for @savedToPhotos.
  ///
  /// In zh, this message translates to:
  /// **'已保存 {count} 张到相册'**
  String savedToPhotos(int count);

  /// No description provided for @savedToFolder.
  ///
  /// In zh, this message translates to:
  /// **'已保存 {count} 张'**
  String savedToFolder(int count);

  /// No description provided for @savedBeforeCancel.
  ///
  /// In zh, this message translates to:
  /// **'已停止，保存了 {count} 张'**
  String savedBeforeCancel(int count);

  /// No description provided for @savedSome.
  ///
  /// In zh, this message translates to:
  /// **'保存了 {saved} 张，{failed} 张没成功'**
  String savedSome(int saved, int failed);

  /// No description provided for @photosDenied.
  ///
  /// In zh, this message translates to:
  /// **'没有相册权限，请到系统设置里允许 PixNote 添加照片'**
  String get photosDenied;

  /// No description provided for @noSpaceLeft.
  ///
  /// In zh, this message translates to:
  /// **'存储空间不足'**
  String get noSpaceLeft;

  /// No description provided for @makingGifPlain.
  ///
  /// In zh, this message translates to:
  /// **'正在制作 GIF…'**
  String get makingGifPlain;

  /// No description provided for @makingGif.
  ///
  /// In zh, this message translates to:
  /// **'正在制作 GIF {percent}%'**
  String makingGif(int percent);

  /// No description provided for @preparingShare.
  ///
  /// In zh, this message translates to:
  /// **'正在准备图片…'**
  String get preparingShare;

  /// No description provided for @shareFailed.
  ///
  /// In zh, this message translates to:
  /// **'没能分享，请再试一次'**
  String get shareFailed;

  /// No description provided for @offlineNovels.
  ///
  /// In zh, this message translates to:
  /// **'离线小说'**
  String get offlineNovels;

  /// No description provided for @offlineSave.
  ///
  /// In zh, this message translates to:
  /// **'离线保存'**
  String get offlineSave;

  /// No description provided for @offlineSaveSeries.
  ///
  /// In zh, this message translates to:
  /// **'离线保存整个系列'**
  String get offlineSaveSeries;

  /// No description provided for @offlineStarted.
  ///
  /// In zh, this message translates to:
  /// **'开始离线保存，进度在设置 → 离线小说里'**
  String get offlineStarted;

  /// No description provided for @offlineStop.
  ///
  /// In zh, this message translates to:
  /// **'停止离线保存'**
  String get offlineStop;

  /// No description provided for @offlineWaiting.
  ///
  /// In zh, this message translates to:
  /// **'等待中'**
  String get offlineWaiting;

  /// No description provided for @offlineProgress.
  ///
  /// In zh, this message translates to:
  /// **'正在保存 {done}/{total} 章'**
  String offlineProgress(int done, int total);

  /// No description provided for @offlineSaved.
  ///
  /// In zh, this message translates to:
  /// **'已离线保存'**
  String get offlineSaved;

  /// No description provided for @offlinePartly.
  ///
  /// In zh, this message translates to:
  /// **'已保存 {saved}/{total} 章'**
  String offlinePartly(int saved, int total);

  /// No description provided for @offlineDone.
  ///
  /// In zh, this message translates to:
  /// **'《{title}》已离线保存'**
  String offlineDone(String title);

  /// No description provided for @offlineSomeFailed.
  ///
  /// In zh, this message translates to:
  /// **'有 {count} 章没保存成功，可以稍后继续'**
  String offlineSomeFailed(int count);

  /// No description provided for @offlineFailed.
  ///
  /// In zh, this message translates to:
  /// **'没能离线保存，请再试一次'**
  String get offlineFailed;

  /// No description provided for @offlineUpdate.
  ///
  /// In zh, this message translates to:
  /// **'检查并保存新章节'**
  String get offlineUpdate;

  /// No description provided for @offlineContinue.
  ///
  /// In zh, this message translates to:
  /// **'继续保存'**
  String get offlineContinue;

  /// No description provided for @offlineRemove.
  ///
  /// In zh, this message translates to:
  /// **'删除离线内容'**
  String get offlineRemove;

  /// No description provided for @offlineRemoved.
  ///
  /// In zh, this message translates to:
  /// **'已删除离线内容'**
  String get offlineRemoved;

  /// No description provided for @offlineEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有离线保存的小说。\n长按小说，或在系列、书籍页里点“离线保存”'**
  String get offlineEmpty;

  /// No description provided for @offlineNote.
  ///
  /// In zh, this message translates to:
  /// **'正文、插图和封面都存在本机，不占图片缓存的额度，没有网络也能读。'**
  String get offlineNote;

  /// No description provided for @backupAndRestore.
  ///
  /// In zh, this message translates to:
  /// **'备份和恢复'**
  String get backupAndRestore;

  /// No description provided for @backUp.
  ///
  /// In zh, this message translates to:
  /// **'导出备份'**
  String get backUp;

  /// No description provided for @restoreBackup.
  ///
  /// In zh, this message translates to:
  /// **'从备份恢复'**
  String get restoreBackup;

  /// No description provided for @backupNote.
  ///
  /// In zh, this message translates to:
  /// **'备份包含设置、书籍、替换词、阅读进度、屏蔽列表、浏览记录和搜索记录，不包含登录信息和离线小说的内容。'**
  String get backupNote;

  /// No description provided for @backupDone.
  ///
  /// In zh, this message translates to:
  /// **'备份已保存'**
  String get backupDone;

  /// No description provided for @backupFailed.
  ///
  /// In zh, this message translates to:
  /// **'没能导出备份'**
  String get backupFailed;

  /// No description provided for @backupInvalid.
  ///
  /// In zh, this message translates to:
  /// **'这不是 PixNote 的备份文件'**
  String get backupInvalid;

  /// No description provided for @backupTooNew.
  ///
  /// In zh, this message translates to:
  /// **'这个备份来自更新的版本，请先更新 PixNote'**
  String get backupTooNew;

  /// No description provided for @restoreConfirm.
  ///
  /// In zh, this message translates to:
  /// **'用备份替换这台设备上现有的设置、书籍、阅读进度和记录？此操作不能撤销。'**
  String get restoreConfirm;

  /// No description provided for @restore.
  ///
  /// In zh, this message translates to:
  /// **'恢复'**
  String get restore;

  /// No description provided for @restoreDone.
  ///
  /// In zh, this message translates to:
  /// **'已从备份恢复'**
  String get restoreDone;

  /// No description provided for @restoreFailed.
  ///
  /// In zh, this message translates to:
  /// **'没能恢复备份'**
  String get restoreFailed;

  /// No description provided for @tagNamed.
  ///
  /// In zh, this message translates to:
  /// **'标签 {name}'**
  String tagNamed(String name);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ja', 'ko', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+script codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.scriptCode) {
          case 'Hant':
            return AppLocalizationsZhHant();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ja':
      return AppLocalizationsJa();
    case 'ko':
      return AppLocalizationsKo();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
