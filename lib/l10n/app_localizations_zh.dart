// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get cancel => '取消';

  @override
  String get save => '保存';

  @override
  String get ok => '确定';

  @override
  String get close => '关闭';

  @override
  String get back => '返回';

  @override
  String get more => '更多';

  @override
  String get retry => '重试';

  @override
  String get loading => '加载中';

  @override
  String get loadingEllipsis => '正在加载…';

  @override
  String get endOfList => '— 到底了 —';

  @override
  String get loadFailedTapRetry => '加载失败，点这里重试';

  @override
  String get notLoadedTapRetry => '没加载出来，点这里重试';

  @override
  String get copied => '已复制';

  @override
  String get linkCopied => '链接已复制';

  @override
  String get copyLink => '复制链接';

  @override
  String get openInBrowser => '在浏览器中打开';

  @override
  String get cantOpenBrowser => '打不开浏览器';

  @override
  String get edit => '编辑';

  @override
  String get delete => '删除';

  @override
  String get deleted => '已删除';

  @override
  String get done => '完成';

  @override
  String get search => '搜索';

  @override
  String get expand => '展开';

  @override
  String get share => '分享';

  @override
  String get untitled => '（无标题）';

  @override
  String get comments => '评论';

  @override
  String get bookmark => '收藏';

  @override
  String get follow => '关注';

  @override
  String get following => '已关注';

  @override
  String get author => '作者';

  @override
  String get aiGenerated => 'AI 生成';

  @override
  String get original => '原创';

  @override
  String get login => '登录';

  @override
  String get loginPixiv => '登录 Pixiv';

  @override
  String get logout => '退出登录';

  @override
  String get needLogin => '需要登录 Pixiv';

  @override
  String get illusts => '插画';

  @override
  String get manga => '漫画';

  @override
  String get novels => '小说';

  @override
  String get ugoira => '动图';

  @override
  String views(String count) {
    return '$count 浏览';
  }

  @override
  String bookmarksCount(String count) {
    return '$count 收藏';
  }

  @override
  String seriesLabel(String title) {
    return '系列 · $title';
  }

  @override
  String get tabHome => '首页';

  @override
  String get tabSearch => '搜索';

  @override
  String get tabMe => '我的';

  @override
  String get refreshShortcut => '刷新 (⌘R / F5)';

  @override
  String get newWorks => '有新作品';

  @override
  String get chanRecommended => '推荐';

  @override
  String get chanRanking => '排行';

  @override
  String get chanNewest => '新作';

  @override
  String get chanAll => '全部';

  @override
  String get groupArt => '图片';

  @override
  String get groupFollow => '关注';

  @override
  String commentsTotal(int count) {
    return '共 $count 条评论';
  }

  @override
  String get noComments => '还没有评论';

  @override
  String get commentsNotLoaded => '评论没加载出来，点这里重试';

  @override
  String get viewAllComments => '查看全部评论';

  @override
  String viewAllCommentsCount(int count) {
    return '查看全部 $count 条评论';
  }

  @override
  String get repliesNotLoaded => '回复没加载出来，点这里重试';

  @override
  String get moreReplies => '展开更多回复';

  @override
  String get showReplies => '展开回复';

  @override
  String get justViewed => '刚刚看过';

  @override
  String get bookmarksTab => '收藏';

  @override
  String get findIt => '找到它';

  @override
  String inKind(String kind) {
    return '在$kind里';
  }

  @override
  String get profileNotLoaded => '资料没加载出来，点这里重试';

  @override
  String get statFollowing => '关注';

  @override
  String get statWorks => '作品';

  @override
  String get noBio => '还没有简介';

  @override
  String get searchHint => '搜索标签或作品';

  @override
  String get trendingTags => '热门标签';

  @override
  String get trendingNotLoaded => '热门标签没加载出来，点这里重试';

  @override
  String get nothingYet => '暂时没有';

  @override
  String get recentSearches => '最近搜索';

  @override
  String get deleteAll => '全部删除';

  @override
  String searchFor(String query) {
    return '搜索「$query」';
  }

  @override
  String get relatedWorks => '相关作品';

  @override
  String get detailNotLoaded => '详情没加载出来，点这里重试';

  @override
  String get allHiddenAi => '这里只有 AI 生成的作品，已按设置隐藏';

  @override
  String get emptyHere => '这里还没有内容';

  @override
  String get loginForFollowing => '登录 Pixiv 后可以看关注的作者的新作';

  @override
  String loadFailedReason(String error) {
    return '没加载出来：$error';
  }

  @override
  String get goLogin => '去登录';

  @override
  String get serialized => '连载';

  @override
  String get bookPill => '书';

  @override
  String get unbookmark => '取消收藏';

  @override
  String viewAuthor(String name) {
    return '看看作者 $name';
  }

  @override
  String viewBook(String title) {
    return '看看所在的书「$title」';
  }

  @override
  String get mergeIntoBook => '和同作者的其他篇合并成书';

  @override
  String get bookmarkedPublic => '已公开收藏';

  @override
  String get bookmarkedPrivate => '已悄悄收藏';

  @override
  String get bookmarkVisibility => '收藏方式';

  @override
  String get bookmarkPublic => '公开收藏';

  @override
  String get bookmarkPrivate => '不公开收藏';

  @override
  String get loginToBookmark => '登录后才能收藏和关注';

  @override
  String failedReason(String error) {
    return '没成功：$error';
  }

  @override
  String loadFailedCode(String code) {
    return '加载失败（$code）';
  }

  @override
  String get loadFailed => '加载失败';

  @override
  String get sessionExpired => '登录已失效，请重新登录';

  @override
  String loginFailedCode(String code) {
    return '登录失败（$code）';
  }

  @override
  String requestFailedCode(String code) {
    return '请求失败（$code）';
  }

  @override
  String textLoadFailedCode(String code) {
    return '正文加载失败（$code）';
  }

  @override
  String get textFormatUnknown => '正文格式无法识别';

  @override
  String get illustBookmarks => '插画收藏';

  @override
  String get novelBookmarks => '小说收藏';

  @override
  String get history => '浏览记录';

  @override
  String get illustHistory => '插画记录';

  @override
  String get novelHistory => '小说记录';

  @override
  String get settings => '设置';

  @override
  String get publicBookmarks => '公开收藏';

  @override
  String get loginPitch => '看关注动态、收藏作品，并和 Pixiv 同步';

  @override
  String get cantReachPixiv => '连不上 Pixiv，检查网络或代理后再试';

  @override
  String get loginFailedRetry => '登录没有成功，请再试一次';

  @override
  String get loginPageNotOpened => '没能打开登录页，可以试试下面的其他方式';

  @override
  String get loginPageUnsupported => '这台设备打不开登录页，可以用下面的其他方式';

  @override
  String get noLoginResult => '没有拿到登录结果，请再试一次';

  @override
  String get browserNotOpened => '没能打开浏览器';

  @override
  String get codeNotFound => '没找到 code，请粘贴完整的 pixiv:// 链接';

  @override
  String get openLoginPageFirst => '请先点「打开登录网页」并在网页里登录';

  @override
  String get loginIntro => '看关注的作者、收藏作品，和 Pixiv 同步。';

  @override
  String get loggingIn => '正在登录…';

  @override
  String get loginWithPixiv => '用 Pixiv 账号登录';

  @override
  String get otherWays => '其他方式';

  @override
  String get loginPrivacy => 'PixNote 是非官方客户端，登录信息只保存在这台设备上。';

  @override
  String get pasteCallback => '粘贴回调链接';

  @override
  String get pasteCallbackHint => '浏览器没跳回来时：打开登录网页，登录后复制 pixiv:// 开头的地址粘贴到这里。';

  @override
  String get openLoginPage => '打开登录网页';

  @override
  String get continueAction => '继续';

  @override
  String get loginWithToken => '用 refresh token 登录';

  @override
  String get tokenHint => '从其他 Pixiv 客户端导出的 refresh token。';

  @override
  String get cacheCleared => '图片缓存已清除';

  @override
  String get cacheClearFailed => '没能清除缓存';

  @override
  String get cacheLimitNote => '图片缓存超过上限时，最久没看过的图片会先被删掉';

  @override
  String get noHistory => '没有浏览记录';

  @override
  String clearHistoryConfirm(int count) {
    return '清除全部 $count 条浏览记录？清除后不能恢复。';
  }

  @override
  String get clearHistory => '清除浏览记录';

  @override
  String get historyCleared => '浏览记录已清除';

  @override
  String get logoutNote => '退出后，这台设备不再保存这个账号的登录信息。';

  @override
  String get appearance => '外观';

  @override
  String get theme => '主题';

  @override
  String get browsing => '浏览';

  @override
  String get hideAiNote =>
      '首页、搜索、作者页和相关作品里不显示 AI 生成的插画、漫画和小说，搜索也会请 Pixiv 排除它们。\"我的\"里的收藏和浏览记录不受影响。';

  @override
  String get hideAi => '隐藏 AI 生成的作品';

  @override
  String get hideUnavailable => '隐藏失效作品';

  @override
  String get hideUnavailableNote =>
      '失效作品指已删除、设为非公开或仅好友可见的作品。开启后所有列表都不显示它们，包括“我的”里的收藏。';

  @override
  String get illustCards => '插画卡片';

  @override
  String get cardText => '卡片文字';

  @override
  String get cardTextAll => '完整';

  @override
  String get cardTextNoTitle => '无标题';

  @override
  String get cardTextNone => '纯图片';

  @override
  String get illustCardsNote =>
      '插画和漫画在列表里的卡片。「无标题」只隐藏标题，「纯图片」连作者和收藏数也不显示，只剩图片；长按卡片仍能收藏。小说卡片不受影响。';

  @override
  String get hideBarsOnScroll => '滚动时收起顶栏和底栏';

  @override
  String get ratingBadges => '卡片上的分级角标';

  @override
  String get ratingBadgesNote => '作品详情里的 R-18 / R-18G 标签不受影响。';

  @override
  String get network => '网络';

  @override
  String get directNote =>
      '在中国大陆不开代理访问 Pixiv：接口走 HTTP/3，图片不带域名直连 Pixiv 的服务器。用的是暂时没被封的路，随时可能失效。登录网页不经过这里，需要代理，或用 refresh token 登录。';

  @override
  String get directConnect => '直连（实验性）';

  @override
  String get storage => '存储';

  @override
  String get clearImageCache => '清除图片缓存';

  @override
  String get clearing => '正在清除…';

  @override
  String get cacheLimit => '缓存上限';

  @override
  String get none => '无';

  @override
  String itemsCount(int count) {
    return '$count 条';
  }

  @override
  String get account => '账号';

  @override
  String get pixivAccount => 'Pixiv 账号';

  @override
  String get about => '关于';

  @override
  String versionLabel(String version) {
    return '版本 $version';
  }

  @override
  String get unofficialClient => '非官方 Pixiv 客户端';

  @override
  String get followSystem => '跟随系统';

  @override
  String get themeLight => '浅色';

  @override
  String get themeDark => '深色';

  @override
  String get badgeAll => '都显示';

  @override
  String get badgeR18gOnly => '仅 R-18G';

  @override
  String get badgeNone => '不显示';

  @override
  String get accentOrange => '活力橙';

  @override
  String get accentCoral => '珊瑚红';

  @override
  String get accentPink => '樱花粉';

  @override
  String get accentPurple => '葡萄紫';

  @override
  String get accentBlue => '晴空蓝';

  @override
  String get accentTeal => '薄荷青';

  @override
  String get accentGreen => '森林绿';

  @override
  String get custom => '自定义';

  @override
  String get accentColor => '主题色';

  @override
  String get hexHint => '6 位十六进制色值，比如 FF8E00';

  @override
  String get colorTooLight => '颜色很浅，在白色背景上可能看不清';

  @override
  String get customAccent => '自定义主题色';

  @override
  String get language => '语言';

  @override
  String get justNow => '刚刚';

  @override
  String minutesAgo(int count) {
    return '$count 分钟前';
  }

  @override
  String hoursAgo(int count) {
    return '$count 小时前';
  }

  @override
  String daysAgo(int count) {
    return '$count 天前';
  }

  @override
  String get lessThanMinute => '不到 1 分钟';

  @override
  String aboutMinutes(int count) {
    return '约 $count 分钟';
  }

  @override
  String aboutHours(String count) {
    return '约 $count 小时';
  }

  @override
  String charCount(String count) {
    return '$count 字';
  }

  @override
  String charCountTenThousand(String count) {
    return '$count 万字';
  }

  @override
  String get languageSystem => '跟随系统';

  @override
  String get rename => '重命名';

  @override
  String get addChapters => '添加章节';

  @override
  String get replacements => '替换词';

  @override
  String get splitBook => '拆开这本书';

  @override
  String splitConfirmRules(int count, int rules) {
    return '拆开后这 $count 篇会变回单独的小说，这本书的 $rules 条替换词也会删掉';
  }

  @override
  String splitConfirm(int count) {
    return '拆开后这 $count 篇会变回单独的小说';
  }

  @override
  String get split => '拆开';

  @override
  String get splitDone => '已拆开';

  @override
  String get removeFromBook => '移出这本书';

  @override
  String get bookSplitLastOne => '只剩一篇，书已拆开';

  @override
  String get book => '书';

  @override
  String get bookGone => '这本书已经拆开了';

  @override
  String chaptersCount(int count) {
    return '$count 章';
  }

  @override
  String continueChapter(int n) {
    return '继续读第 $n 章';
  }

  @override
  String get startChapterOne => '从第 1 章开始读';

  @override
  String get bookNote =>
      '这几篇当成一本书来读：上一章、下一章按这里的顺序走，替换词对每一章都生效。拖右边的把手调整顺序，长按一章可以移出。书只存在这台设备上。';

  @override
  String get series => '系列';

  @override
  String get seriesGuestNote => '未登录时只列出能阅读的章节';

  @override
  String get readingNow => '在读';

  @override
  String get backToTop => '回到顶部';

  @override
  String chapterN(int n) {
    return '第 $n 章';
  }

  @override
  String get dragToReorder => '拖动排序';

  @override
  String get readFinished => '读完了';

  @override
  String readPercent(int percent) {
    return '读到 $percent%';
  }

  @override
  String get bookTitle => '书名';

  @override
  String get bookMade => '已合并成书';

  @override
  String get addedToBook => '已加入这本书';

  @override
  String get makeBook => '合并成书';

  @override
  String makeBookNote(String author) {
    return '从 $author 的小说里选出同一个故事的几篇，合成一本书，按发布时间排好，之后可以拖动调整。pixiv 系列本来就是一本，不在这里。';
  }

  @override
  String addToBookNote(String title) {
    return '选的几篇会按发布时间接在「$title」后面。';
  }

  @override
  String inOtherBook(String title) {
    return '在「$title」里，会一起并进来';
  }

  @override
  String get pickAtLeastTwo => '至少选两篇';

  @override
  String mergeN(int count) {
    return '合并 $count 篇';
  }

  @override
  String get pickToAdd => '选要加入的篇';

  @override
  String addN(int count) {
    return '加入 $count 篇';
  }

  @override
  String get loginForAuthorNovels => '登录后才能看到作者的全部小说';

  @override
  String nothingToMerge(String author) {
    return '$author 没有别的单篇小说可以合并';
  }

  @override
  String nothingToAdd(String author) {
    return '$author 没有别的单篇小说可以加入';
  }

  @override
  String get fontSize => '字号';

  @override
  String get lineSpacing => '行距';

  @override
  String get paragraphSpacing => '段距';

  @override
  String get fontWeight => '字重';

  @override
  String get weightLight => '细';

  @override
  String get weightRegular => '常规';

  @override
  String get weightMedium => '中';

  @override
  String get weightSemibold => '半粗';

  @override
  String get weightBold => '粗';

  @override
  String get background => '背景';

  @override
  String get ruby => '注音';

  @override
  String get autoScroll => '自动播放';

  @override
  String get stop => '停止';

  @override
  String get start => '开始';

  @override
  String get autoNext => '自动进入下一话';

  @override
  String get off => '关';

  @override
  String seconds(int count) {
    return '$count 秒';
  }

  @override
  String get notSet => '未设置';

  @override
  String get contents => '目录';

  @override
  String get bgAuto => '跟随';

  @override
  String get bgWhite => '白';

  @override
  String get bgSepia => '米黄';

  @override
  String get bgGreen => '护眼';

  @override
  String get bgDark => '夜间';

  @override
  String pageN(int n) {
    return '第 $n 页';
  }

  @override
  String get copyParagraph => '复制这段';

  @override
  String get copyAll => '复制全文';

  @override
  String get loginForText => '登录后才能看正文';

  @override
  String get textNotLoaded => '正文没加载出来';

  @override
  String get releaseForNext => '松手进入下一话';

  @override
  String get pullForNext => '上拉进入下一话';

  @override
  String speedN(int speed) {
    return '速度 $speed';
  }

  @override
  String nextInSeconds(int count) {
    return '$count 秒后进入下一话';
  }

  @override
  String get now => '立即';

  @override
  String bookLabel(String title) {
    return '书 · $title';
  }

  @override
  String chapterOf(int n, int total) {
    return '第 $n/$total 章';
  }

  @override
  String continueReadingPercent(String percent) {
    return '继续阅读 $percent%';
  }

  @override
  String get theEnd => '本篇完';

  @override
  String get nextEpisode => '下一话';

  @override
  String get continueReading => '继续读';

  @override
  String get keepPullingForNext => '继续上拉，进入下一话';

  @override
  String get prevEpisode => '上一话';

  @override
  String commentsCount(String count) {
    return '评论 $count';
  }

  @override
  String jumpToPage(int n) {
    return '跳到第 $n 页';
  }

  @override
  String get illustration => '插图';

  @override
  String get imageLoadFailed => '图片加载失败';

  @override
  String get scopeSingle => '只对这一篇生效';

  @override
  String get scopeBook => '对整本书的每一章生效';

  @override
  String scopeBookNamed(String title) {
    return '对书「$title」的每一章生效';
  }

  @override
  String get scopeSeries => '对整个系列的每一章生效';

  @override
  String scopeSeriesNamed(String title) {
    return '对系列「$title」的每一章生效';
  }

  @override
  String ruleDelete(String from) {
    return '删掉「$from」';
  }

  @override
  String ruleReplace(String from, String to) {
    return '「$from」→「$to」';
  }

  @override
  String get disable => '停用';

  @override
  String get enable => '启用';

  @override
  String get addReplacement => '添加替换词';

  @override
  String get rules => '规则';

  @override
  String get fullTextSearch => '全文搜索';

  @override
  String get countEachWord => '统计每个词在全书出现几次';

  @override
  String get replaceNote =>
      '只改显示的文字，不改原文，注音和链接地址不受影响。几个词重叠时，较长的那个优先；换上去的字不会再被替换。点一条看它在哪些地方生效，长按编辑或删除。';

  @override
  String get disabled => '已停用';

  @override
  String get notFoundIn => '没找到';

  @override
  String get notFoundLoaded => '没找到（已载入的章节里）';

  @override
  String hitCount(int count) {
    return '$count 处';
  }

  @override
  String hitCountLoaded(int count) {
    return '$count 处（已载入的章节里）';
  }

  @override
  String foundN(int count) {
    return '找到 $count 处';
  }

  @override
  String foundNListed(int count, int listed) {
    return '找到 $count 处，只列出前 $listed 处';
  }

  @override
  String get nothingFound => '没有找到';

  @override
  String get searchReplaced => '搜替换后的文字';

  @override
  String get editReplacement => '编辑替换';

  @override
  String get replaceWith => '替换为…';

  @override
  String get replacementDetail => '替换详情';

  @override
  String get ruleGone => '这条替换已经删除';

  @override
  String get searching => '正在查找…';

  @override
  String notFoundInBook(String from) {
    return '全书里没有找到「$from」';
  }

  @override
  String replacedN(int count) {
    return '替换了 $count 处';
  }

  @override
  String replacedNChapters(int count, int chapters) {
    return '替换了 $count 处，在 $chapters 章里';
  }

  @override
  String pausedN(int count) {
    return '停用中；启用后会替换 $count 处';
  }

  @override
  String pausedNChapters(int count, int chapters) {
    return '停用中；启用后会替换 $count 处，在 $chapters 章里';
  }

  @override
  String get enterWordFirst => '先填要替换的词';

  @override
  String get wordAlreadyReplaced => '这个词已经有替换了';

  @override
  String get editReplacementTitle => '编辑替换词';

  @override
  String get originalWord => '原文里的词';

  @override
  String get replaceWithHint => '换成（留空就是删掉）';

  @override
  String get removedMark => '（删除）';

  @override
  String get noReplacements => '还没有替换词';

  @override
  String get replaceEmptyNote =>
      '把译名、称呼或错字换成你习惯的写法，读的时候自动替换。也可以先在「全文搜索」里找到它再替换。';

  @override
  String get searchBookText => '搜索全书的文字';

  @override
  String get chapterListNotLoaded => '章节列表没加载出来，点这里重试';

  @override
  String get fetchingChapters => '正在获取章节列表…';

  @override
  String loadingChapterN(int n, int total) {
    return '正在载入第 $n/$total 章';
  }

  @override
  String chaptersFailed(int count) {
    return '有 $count 章没载入，点这里重试';
  }

  @override
  String allChaptersLoaded(int count) {
    return '已载入全部 $count 章';
  }

  @override
  String chapterNTitle(int n, String title) {
    return '第 $n 章 · $title';
  }

  @override
  String get checkForUpdates => '检查更新';

  @override
  String get autoCheckUpdates => '自动检查更新';

  @override
  String get updateChecking => '检查中…';

  @override
  String get updateUpToDate => '已是最新';

  @override
  String updateAvailable(String version) {
    return '新版本 $version';
  }

  @override
  String get updateCheckFailed => '检查失败';

  @override
  String get updateLatestToast => '已是最新版本';

  @override
  String get updateUnreachable => '没能连上 GitHub，稍后再试';

  @override
  String updateSkipped(String version) {
    return '不再提醒 $version，可以在设置里手动检查';
  }

  @override
  String currentVersion(String version) {
    return '当前 $version';
  }

  @override
  String releasedOn(String date) {
    return '$date 发布';
  }

  @override
  String get newVersionFound => '发现新版本';

  @override
  String get downloadUpdate => '下载新版本';

  @override
  String get downloadOnGitHub => '去 GitHub 下载';

  @override
  String get skipThisVersion => '跳过这个版本';

  @override
  String get updateLater => '以后再说';

  @override
  String updateDownloading(int percent) {
    return '下载中 $percent%';
  }

  @override
  String get updateDownloadingPlain => '下载中…';

  @override
  String get updateVerifying => '校验中…';

  @override
  String get installUpdate => '安装';

  @override
  String get cancelDownload => '取消下载';

  @override
  String get retryDownload => '重新下载';

  @override
  String get updateDownloadFailed => '下载失败，可以重试或去 GitHub 下载';

  @override
  String get updateFileBroken => '下载的文件校验没通过，请重新下载';

  @override
  String get updateInstallFailed => '打不开安装程序';

  @override
  String get filter => '筛选';

  @override
  String get novelFilterTitle => '筛选小说';

  @override
  String get filterMinChars => '字数至少';

  @override
  String get filterMinBookmarks => '收藏至少';

  @override
  String get filterAny => '不限';

  @override
  String get filterReset => '重置';

  @override
  String get filterNote => 'Pixiv 的搜索不能按字数和收藏筛选，这里边加载边筛，条件越严找得越慢';

  @override
  String get allHiddenFilter => '没有符合筛选条件的小说';

  @override
  String get keepLooking => '跳过了很多不符合条件的作品，点此继续找';

  @override
  String get play => '播放';

  @override
  String get playFromHere => '从这里播放';

  @override
  String get pause => '暂停';

  @override
  String get playback => '图片播放';

  @override
  String get playerInterval => '每张停留';

  @override
  String get playerWaitForLoad => '等图片加载好再翻';

  @override
  String get playbackNote =>
      '点列表上方的播放按钮，或长按作品选“从这里播放”，全屏连着看插画。不等加载时，到点还没加载好的图片会跳过。';

  @override
  String get playerEnded => '播完了';

  @override
  String get playFromStart => '从头播放';

  @override
  String get playerLoadMoreFailed => '没能加载更多';

  @override
  String get playerNothingPlayable => '接连几十张都没加载出来';

  @override
  String get zoomIn => '放大查看';

  @override
  String get workDetails => '作品详情';

  @override
  String episodeN(int n) {
    return '第 $n 话';
  }

  @override
  String episodesCount(int count) {
    return '共 $count 话';
  }

  @override
  String pagesCount(int count) {
    return '$count 页';
  }

  @override
  String get isFirstEpisode => '这是第一话';

  @override
  String get isLatestEpisode => '已经是最新一话';

  @override
  String get readFromFirst => '从第 1 话看起';

  @override
  String get blockMenu => '屏蔽…';

  @override
  String get block => '屏蔽';

  @override
  String get unblock => '取消屏蔽';

  @override
  String blockThing(String what) {
    return '屏蔽$what';
  }

  @override
  String unblockThing(String what) {
    return '取消屏蔽$what';
  }

  @override
  String get thisWork => '这个作品';

  @override
  String authorNamed(String name) {
    return '作者 $name';
  }

  @override
  String get blockNote => '屏蔽后不再出现在首页、搜索和相关作品里';

  @override
  String get blockedToast => '已屏蔽，可在设置里取消';

  @override
  String get unblocked => '已取消屏蔽';

  @override
  String get blockManage => '屏蔽管理';

  @override
  String get blockManageNote =>
      '带有这些标签、出自这些作者的作品，以及单独屏蔽的作品，不会出现在首页、搜索、排行榜和相关作品里。\"我的\"里的收藏和浏览记录不受影响。';

  @override
  String get blockedTags => '标签';

  @override
  String get blockedAuthors => '作者';

  @override
  String get blockedWorks => '作品';

  @override
  String get blockAddTag => '添加标签';

  @override
  String get blockTagHint => '标签名，不用加 #';

  @override
  String get allHiddenBlocked => '这里的作品都按你的设置隐藏了';

  @override
  String get publicOnes => '公开';

  @override
  String get privateOnes => '私密';

  @override
  String get saveOriginal => '保存原图';

  @override
  String get saveGif => '保存为 GIF';

  @override
  String get saveThisPage => '保存这一张原图';

  @override
  String savePagesOf(int count) {
    return '保存多张（共 $count 张）';
  }

  @override
  String saveAllPages(int count) {
    return '保存全部 $count 张';
  }

  @override
  String saveSomePages(int count) {
    return '保存 $count 张';
  }

  @override
  String get selectAll => '全选';

  @override
  String get selectNone => '全不选';

  @override
  String get sharePicture => '分享图片';

  @override
  String get shareGif => '分享 GIF';

  @override
  String get saveTo => '保存到';

  @override
  String get saving => '正在保存…';

  @override
  String savingProgress(int done, int total) {
    return '正在保存 $done/$total';
  }

  @override
  String get saveFailed => '没保存成功，请再试一次';

  @override
  String savedToPhotos(int count) {
    return '已保存 $count 张到相册';
  }

  @override
  String savedToFolder(int count) {
    return '已保存 $count 张';
  }

  @override
  String savedBeforeCancel(int count) {
    return '已停止，保存了 $count 张';
  }

  @override
  String savedSome(int saved, int failed) {
    return '保存了 $saved 张，$failed 张没成功';
  }

  @override
  String get photosDenied => '没有相册权限，请到系统设置里允许 PixNote 添加照片';

  @override
  String get noSpaceLeft => '存储空间不足';

  @override
  String get makingGifPlain => '正在制作 GIF…';

  @override
  String makingGif(int percent) {
    return '正在制作 GIF $percent%';
  }

  @override
  String get preparingShare => '正在准备图片…';

  @override
  String get shareFailed => '没能分享，请再试一次';

  @override
  String get offlineNovels => '离线小说';

  @override
  String get offlineSave => '离线保存';

  @override
  String get offlineSaveSeries => '离线保存整个系列';

  @override
  String get offlineStarted => '开始离线保存，进度在设置 → 离线小说里';

  @override
  String get offlineStop => '停止离线保存';

  @override
  String get offlineWaiting => '等待中';

  @override
  String offlineProgress(int done, int total) {
    return '正在保存 $done/$total 章';
  }

  @override
  String get offlineSaved => '已离线保存';

  @override
  String offlinePartly(int saved, int total) {
    return '已保存 $saved/$total 章';
  }

  @override
  String offlineDone(String title) {
    return '《$title》已离线保存';
  }

  @override
  String offlineSomeFailed(int count) {
    return '有 $count 章没保存成功，可以稍后继续';
  }

  @override
  String get offlineFailed => '没能离线保存，请再试一次';

  @override
  String get offlineUpdate => '检查并保存新章节';

  @override
  String get offlineContinue => '继续保存';

  @override
  String get offlineRemove => '删除离线内容';

  @override
  String get offlineRemoved => '已删除离线内容';

  @override
  String get offlineEmpty => '还没有离线保存的小说。\n长按小说，或在系列、书籍页里点“离线保存”';

  @override
  String get offlineNote => '正文、插图和封面都存在本机，不占图片缓存的额度，没有网络也能读。';

  @override
  String get backupAndRestore => '备份和恢复';

  @override
  String get backUp => '导出备份';

  @override
  String get restoreBackup => '从备份恢复';

  @override
  String get backupNote => '备份包含设置、书籍、替换词、阅读进度、屏蔽列表、浏览记录和搜索记录，不包含登录信息和离线小说的内容。';

  @override
  String get backupDone => '备份已保存';

  @override
  String get backupFailed => '没能导出备份';

  @override
  String get backupInvalid => '这不是 PixNote 的备份文件';

  @override
  String get backupTooNew => '这个备份来自更新的版本，请先更新 PixNote';

  @override
  String get restoreConfirm => '用备份替换这台设备上现有的设置、书籍、阅读进度和记录？此操作不能撤销。';

  @override
  String get restore => '恢复';

  @override
  String get restoreDone => '已从备份恢复';

  @override
  String get restoreFailed => '没能恢复备份';

  @override
  String tagNamed(String name) {
    return '标签 $name';
  }
}

/// The translations for Chinese, using the Han script (`zh_Hant`).
class AppLocalizationsZhHant extends AppLocalizationsZh {
  AppLocalizationsZhHant() : super('zh_Hant');

  @override
  String get cancel => '取消';

  @override
  String get save => '儲存';

  @override
  String get ok => '確定';

  @override
  String get close => '關閉';

  @override
  String get back => '返回';

  @override
  String get more => '更多';

  @override
  String get retry => '重試';

  @override
  String get loading => '載入中';

  @override
  String get loadingEllipsis => '正在載入…';

  @override
  String get endOfList => '— 到底了 —';

  @override
  String get loadFailedTapRetry => '載入失敗，點這裡重試';

  @override
  String get notLoadedTapRetry => '沒能載入，點這裡重試';

  @override
  String get copied => '已複製';

  @override
  String get linkCopied => '連結已複製';

  @override
  String get copyLink => '複製連結';

  @override
  String get openInBrowser => '在瀏覽器中開啟';

  @override
  String get cantOpenBrowser => '無法開啟瀏覽器';

  @override
  String get edit => '編輯';

  @override
  String get delete => '刪除';

  @override
  String get deleted => '已刪除';

  @override
  String get done => '完成';

  @override
  String get search => '搜尋';

  @override
  String get expand => '展開';

  @override
  String get share => '分享';

  @override
  String get untitled => '（無標題）';

  @override
  String get comments => '留言';

  @override
  String get bookmark => '收藏';

  @override
  String get follow => '追蹤';

  @override
  String get following => '已追蹤';

  @override
  String get author => '作者';

  @override
  String get aiGenerated => 'AI 生成';

  @override
  String get original => '原創';

  @override
  String get login => '登入';

  @override
  String get loginPixiv => '登入 Pixiv';

  @override
  String get logout => '登出';

  @override
  String get needLogin => '需要登入 Pixiv';

  @override
  String get illusts => '插畫';

  @override
  String get manga => '漫畫';

  @override
  String get novels => '小說';

  @override
  String get ugoira => '動圖';

  @override
  String views(String count) {
    return '$count 次瀏覽';
  }

  @override
  String bookmarksCount(String count) {
    return '$count 收藏';
  }

  @override
  String seriesLabel(String title) {
    return '系列 · $title';
  }

  @override
  String get tabHome => '首頁';

  @override
  String get tabSearch => '搜尋';

  @override
  String get tabMe => '我的';

  @override
  String get refreshShortcut => '重新整理 (⌘R / F5)';

  @override
  String get newWorks => '有新作品';

  @override
  String get chanRecommended => '推薦';

  @override
  String get chanRanking => '排行榜';

  @override
  String get chanNewest => '最新';

  @override
  String get chanAll => '全部';

  @override
  String get groupArt => '圖片';

  @override
  String get groupFollow => '追蹤';

  @override
  String commentsTotal(int count) {
    return '共 $count 則留言';
  }

  @override
  String get noComments => '還沒有留言';

  @override
  String get commentsNotLoaded => '留言沒能載入，點這裡重試';

  @override
  String get viewAllComments => '查看所有留言';

  @override
  String viewAllCommentsCount(int count) {
    return '查看全部 $count 則留言';
  }

  @override
  String get repliesNotLoaded => '回覆沒能載入，點這裡重試';

  @override
  String get moreReplies => '展開更多回覆';

  @override
  String get showReplies => '展開回覆';

  @override
  String get justViewed => '剛剛看過';

  @override
  String get bookmarksTab => '收藏';

  @override
  String get findIt => '找到它';

  @override
  String inKind(String kind) {
    return '在$kind裡';
  }

  @override
  String get profileNotLoaded => '資料沒能載入，點這裡重試';

  @override
  String get statFollowing => '追蹤中';

  @override
  String get statWorks => '作品';

  @override
  String get noBio => '還沒有簡介';

  @override
  String get searchHint => '搜尋標籤或作品';

  @override
  String get trendingTags => '熱門標籤';

  @override
  String get trendingNotLoaded => '熱門標籤沒能載入，點這裡重試';

  @override
  String get nothingYet => '暫時沒有';

  @override
  String get recentSearches => '最近搜尋';

  @override
  String get deleteAll => '全部刪除';

  @override
  String searchFor(String query) {
    return '搜尋「$query」';
  }

  @override
  String get relatedWorks => '相關作品';

  @override
  String get detailNotLoaded => '詳細資料沒能載入，點這裡重試';

  @override
  String get allHiddenAi => '這裡只有 AI 生成的作品，已依設定隱藏';

  @override
  String get emptyHere => '這裡還沒有內容';

  @override
  String get loginForFollowing => '登入 Pixiv 後就能看追蹤作者的新作品';

  @override
  String loadFailedReason(String error) {
    return '沒能載入：$error';
  }

  @override
  String get goLogin => '前往登入';

  @override
  String get serialized => '連載';

  @override
  String get bookPill => '書';

  @override
  String get unbookmark => '取消收藏';

  @override
  String viewAuthor(String name) {
    return '看看作者 $name';
  }

  @override
  String viewBook(String title) {
    return '看看所在的書「$title」';
  }

  @override
  String get mergeIntoBook => '和同作者的其他篇合併成書';

  @override
  String get bookmarkedPublic => '已公開收藏';

  @override
  String get bookmarkedPrivate => '已不公開收藏';

  @override
  String get bookmarkVisibility => '收藏方式';

  @override
  String get bookmarkPublic => '公開收藏';

  @override
  String get bookmarkPrivate => '不公開收藏';

  @override
  String get loginToBookmark => '登入後才能收藏和追蹤';

  @override
  String failedReason(String error) {
    return '沒有成功：$error';
  }

  @override
  String loadFailedCode(String code) {
    return '載入失敗（$code）';
  }

  @override
  String get loadFailed => '載入失敗';

  @override
  String get sessionExpired => '登入已失效，請重新登入';

  @override
  String loginFailedCode(String code) {
    return '登入失敗（$code）';
  }

  @override
  String requestFailedCode(String code) {
    return '請求失敗（$code）';
  }

  @override
  String textLoadFailedCode(String code) {
    return '內文載入失敗（$code）';
  }

  @override
  String get textFormatUnknown => '無法辨識內文格式';

  @override
  String get illustBookmarks => '插畫收藏';

  @override
  String get novelBookmarks => '小說收藏';

  @override
  String get history => '瀏覽紀錄';

  @override
  String get illustHistory => '插畫紀錄';

  @override
  String get novelHistory => '小說紀錄';

  @override
  String get settings => '設定';

  @override
  String get publicBookmarks => '公開收藏';

  @override
  String get loginPitch => '看追蹤動態、收藏作品，並與 Pixiv 同步';

  @override
  String get cantReachPixiv => '連不上 Pixiv，請檢查網路或代理後再試';

  @override
  String get loginFailedRetry => '登入沒有成功，請再試一次';

  @override
  String get loginPageNotOpened => '沒能開啟登入頁，可以試試下面的其他方式';

  @override
  String get loginPageUnsupported => '這台裝置打不開登入頁，可以用下面的其他方式';

  @override
  String get noLoginResult => '沒有取得登入結果，請再試一次';

  @override
  String get browserNotOpened => '沒能開啟瀏覽器';

  @override
  String get codeNotFound => '找不到 code，請貼上完整的 pixiv:// 連結';

  @override
  String get openLoginPageFirst => '請先點「開啟登入網頁」並在網頁中登入';

  @override
  String get loginIntro => '看追蹤的作者、收藏作品，與 Pixiv 同步。';

  @override
  String get loggingIn => '正在登入…';

  @override
  String get loginWithPixiv => '使用 Pixiv 帳號登入';

  @override
  String get otherWays => '其他方式';

  @override
  String get loginPrivacy => 'PixNote 是非官方用戶端，登入資訊只會儲存在這台裝置上。';

  @override
  String get pasteCallback => '貼上回呼連結';

  @override
  String get pasteCallbackHint => '瀏覽器沒有跳回來時：開啟登入網頁，登入後複製 pixiv:// 開頭的網址貼到這裡。';

  @override
  String get openLoginPage => '開啟登入網頁';

  @override
  String get continueAction => '繼續';

  @override
  String get loginWithToken => '使用 refresh token 登入';

  @override
  String get tokenHint => '從其他 Pixiv 用戶端匯出的 refresh token。';

  @override
  String get cacheCleared => '圖片快取已清除';

  @override
  String get cacheClearFailed => '沒能清除快取';

  @override
  String get cacheLimitNote => '圖片快取超過上限時，最久沒看的圖片會先被刪除';

  @override
  String get noHistory => '沒有瀏覽紀錄';

  @override
  String clearHistoryConfirm(int count) {
    return '要清除全部 $count 筆瀏覽紀錄嗎？清除後無法復原。';
  }

  @override
  String get clearHistory => '清除瀏覽紀錄';

  @override
  String get historyCleared => '瀏覽紀錄已清除';

  @override
  String get logoutNote => '登出後，這台裝置將不再保存此帳號的登入資訊。';

  @override
  String get appearance => '外觀';

  @override
  String get theme => '主題';

  @override
  String get browsing => '瀏覽';

  @override
  String get hideAiNote =>
      '首頁、搜尋、作者頁和相關作品中不顯示 AI 生成的插畫、漫畫和小說，搜尋時也會請 Pixiv 排除它們。「我的」裡的收藏和瀏覽紀錄不受影響。';

  @override
  String get hideAi => '隱藏 AI 生成的作品';

  @override
  String get hideUnavailable => '隱藏失效作品';

  @override
  String get hideUnavailableNote =>
      '失效作品指已刪除、設為非公開或僅好友可見的作品。開啟後所有列表都不顯示它們，包括「我的」裡的收藏。';

  @override
  String get illustCards => '插畫卡片';

  @override
  String get cardText => '卡片文字';

  @override
  String get cardTextAll => '完整';

  @override
  String get cardTextNoTitle => '無標題';

  @override
  String get cardTextNone => '純圖片';

  @override
  String get illustCardsNote =>
      '插畫和漫畫在列表中的卡片。「無標題」只隱藏標題，「純圖片」連作者和收藏數也不顯示，只剩圖片；長按卡片仍可收藏。小說卡片不受影響。';

  @override
  String get hideBarsOnScroll => '捲動時收起頂欄和底欄';

  @override
  String get ratingBadges => '卡片上的分級標記';

  @override
  String get ratingBadgesNote => '作品詳細中的 R-18 / R-18G 標籤不受影響。';

  @override
  String get network => '網路';

  @override
  String get directNote =>
      '在中國大陸不開代理存取 Pixiv：API 走 HTTP/3，圖片不帶網域直連 Pixiv 的伺服器。用的是暫時沒被封鎖的路線，隨時可能失效。登入網頁不經過這裡，需要代理，或用 refresh token 登入。';

  @override
  String get directConnect => '直連（實驗性）';

  @override
  String get storage => '儲存空間';

  @override
  String get clearImageCache => '清除圖片快取';

  @override
  String get clearing => '正在清除…';

  @override
  String get cacheLimit => '快取上限';

  @override
  String get none => '無';

  @override
  String itemsCount(int count) {
    return '$count 筆';
  }

  @override
  String get account => '帳號';

  @override
  String get pixivAccount => 'Pixiv 帳號';

  @override
  String get about => '關於';

  @override
  String versionLabel(String version) {
    return '版本 $version';
  }

  @override
  String get unofficialClient => '非官方 Pixiv 用戶端';

  @override
  String get followSystem => '跟隨系統';

  @override
  String get themeLight => '淺色';

  @override
  String get themeDark => '深色';

  @override
  String get badgeAll => '全部顯示';

  @override
  String get badgeR18gOnly => '僅 R-18G';

  @override
  String get badgeNone => '不顯示';

  @override
  String get accentOrange => '活力橙';

  @override
  String get accentCoral => '珊瑚紅';

  @override
  String get accentPink => '櫻花粉';

  @override
  String get accentPurple => '葡萄紫';

  @override
  String get accentBlue => '晴空藍';

  @override
  String get accentTeal => '薄荷青';

  @override
  String get accentGreen => '森林綠';

  @override
  String get custom => '自訂';

  @override
  String get accentColor => '主題色';

  @override
  String get hexHint => '6 位十六進位色碼，例如 FF8E00';

  @override
  String get colorTooLight => '顏色很淺，在白色背景上可能看不清楚';

  @override
  String get customAccent => '自訂主題色';

  @override
  String get language => '語言';

  @override
  String get justNow => '剛剛';

  @override
  String minutesAgo(int count) {
    return '$count 分鐘前';
  }

  @override
  String hoursAgo(int count) {
    return '$count 小時前';
  }

  @override
  String daysAgo(int count) {
    return '$count 天前';
  }

  @override
  String get lessThanMinute => '不到 1 分鐘';

  @override
  String aboutMinutes(int count) {
    return '約 $count 分鐘';
  }

  @override
  String aboutHours(String count) {
    return '約 $count 小時';
  }

  @override
  String charCount(String count) {
    return '$count 字';
  }

  @override
  String charCountTenThousand(String count) {
    return '$count 萬字';
  }

  @override
  String get languageSystem => '跟隨系統';

  @override
  String get rename => '重新命名';

  @override
  String get addChapters => '新增章節';

  @override
  String get replacements => '替換詞';

  @override
  String get splitBook => '拆開這本書';

  @override
  String splitConfirmRules(int count, int rules) {
    return '拆開後這 $count 篇會變回單獨的小說，這本書的 $rules 筆替換詞也會刪除';
  }

  @override
  String splitConfirm(int count) {
    return '拆開後這 $count 篇會變回單獨的小說';
  }

  @override
  String get split => '拆開';

  @override
  String get splitDone => '已拆開';

  @override
  String get removeFromBook => '移出這本書';

  @override
  String get bookSplitLastOne => '只剩一篇，書已拆開';

  @override
  String get book => '書';

  @override
  String get bookGone => '這本書已經拆開了';

  @override
  String chaptersCount(int count) {
    return '$count 章';
  }

  @override
  String continueChapter(int n) {
    return '繼續讀第 $n 章';
  }

  @override
  String get startChapterOne => '從第 1 章開始讀';

  @override
  String get bookNote =>
      '這幾篇當成一本書來讀：上一章、下一章依這裡的順序走，替換詞對每一章都生效。拖曳右邊的把手調整順序，長按一章可以移出。書只存在這台裝置上。';

  @override
  String get series => '系列';

  @override
  String get seriesGuestNote => '未登入時只列出能閱讀的章節';

  @override
  String get readingNow => '在讀';

  @override
  String get backToTop => '回到頂部';

  @override
  String chapterN(int n) {
    return '第 $n 章';
  }

  @override
  String get dragToReorder => '拖曳排序';

  @override
  String get readFinished => '讀完了';

  @override
  String readPercent(int percent) {
    return '讀到 $percent%';
  }

  @override
  String get bookTitle => '書名';

  @override
  String get bookMade => '已合併成書';

  @override
  String get addedToBook => '已加入這本書';

  @override
  String get makeBook => '合併成書';

  @override
  String makeBookNote(String author) {
    return '從 $author 的小說裡選出同一個故事的幾篇，合成一本書，依發布時間排好，之後可以拖曳調整。pixiv 系列本來就是一本，不在這裡。';
  }

  @override
  String addToBookNote(String title) {
    return '選的幾篇會依發布時間接在「$title」後面。';
  }

  @override
  String inOtherBook(String title) {
    return '在「$title」裡，會一起併進來';
  }

  @override
  String get pickAtLeastTwo => '至少選兩篇';

  @override
  String mergeN(int count) {
    return '合併 $count 篇';
  }

  @override
  String get pickToAdd => '選要加入的篇';

  @override
  String addN(int count) {
    return '加入 $count 篇';
  }

  @override
  String get loginForAuthorNovels => '登入後才能看到作者的所有小說';

  @override
  String nothingToMerge(String author) {
    return '$author 沒有別的單篇小說可以合併';
  }

  @override
  String nothingToAdd(String author) {
    return '$author 沒有別的單篇小說可以加入';
  }

  @override
  String get fontSize => '字級';

  @override
  String get lineSpacing => '行距';

  @override
  String get paragraphSpacing => '段距';

  @override
  String get fontWeight => '字重';

  @override
  String get weightLight => '細';

  @override
  String get weightRegular => '標準';

  @override
  String get weightMedium => '中';

  @override
  String get weightSemibold => '半粗';

  @override
  String get weightBold => '粗';

  @override
  String get background => '背景';

  @override
  String get ruby => '注音假名';

  @override
  String get autoScroll => '自動捲動';

  @override
  String get stop => '停止';

  @override
  String get start => '開始';

  @override
  String get autoNext => '自動進入下一話';

  @override
  String get off => '關';

  @override
  String seconds(int count) {
    return '$count 秒';
  }

  @override
  String get notSet => '未設定';

  @override
  String get contents => '目錄';

  @override
  String get bgAuto => '跟隨';

  @override
  String get bgWhite => '白';

  @override
  String get bgSepia => '米黃';

  @override
  String get bgGreen => '護眼';

  @override
  String get bgDark => '夜間';

  @override
  String pageN(int n) {
    return '第 $n 頁';
  }

  @override
  String get copyParagraph => '複製這段';

  @override
  String get copyAll => '複製全文';

  @override
  String get loginForText => '登入後才能看內文';

  @override
  String get textNotLoaded => '內文沒能載入';

  @override
  String get releaseForNext => '放開進入下一話';

  @override
  String get pullForNext => '上拉進入下一話';

  @override
  String speedN(int speed) {
    return '速度 $speed';
  }

  @override
  String nextInSeconds(int count) {
    return '$count 秒後進入下一話';
  }

  @override
  String get now => '立即';

  @override
  String bookLabel(String title) {
    return '書 · $title';
  }

  @override
  String chapterOf(int n, int total) {
    return '第 $n/$total 章';
  }

  @override
  String continueReadingPercent(String percent) {
    return '繼續閱讀 $percent%';
  }

  @override
  String get theEnd => '本篇完';

  @override
  String get nextEpisode => '下一話';

  @override
  String get continueReading => '繼續讀';

  @override
  String get keepPullingForNext => '繼續上拉，進入下一話';

  @override
  String get prevEpisode => '上一話';

  @override
  String commentsCount(String count) {
    return '留言 $count';
  }

  @override
  String jumpToPage(int n) {
    return '跳到第 $n 頁';
  }

  @override
  String get illustration => '插圖';

  @override
  String get imageLoadFailed => '圖片載入失敗';

  @override
  String get scopeSingle => '只對這一篇生效';

  @override
  String get scopeBook => '對整本書的每一章生效';

  @override
  String scopeBookNamed(String title) {
    return '對書「$title」的每一章生效';
  }

  @override
  String get scopeSeries => '對整個系列的每一章生效';

  @override
  String scopeSeriesNamed(String title) {
    return '對系列「$title」的每一章生效';
  }

  @override
  String ruleDelete(String from) {
    return '刪掉「$from」';
  }

  @override
  String ruleReplace(String from, String to) {
    return '「$from」→「$to」';
  }

  @override
  String get disable => '停用';

  @override
  String get enable => '啟用';

  @override
  String get addReplacement => '新增替換詞';

  @override
  String get rules => '規則';

  @override
  String get fullTextSearch => '全文搜尋';

  @override
  String get countEachWord => '統計每個詞在全書出現幾次';

  @override
  String get replaceNote =>
      '只改顯示的文字，不改原文，注音和連結網址不受影響。幾個詞重疊時，較長的那個優先；換上去的字不會再被替換。點一筆查看它在哪些地方生效，長按可編輯或刪除。';

  @override
  String get disabled => '已停用';

  @override
  String get notFoundIn => '找不到';

  @override
  String get notFoundLoaded => '找不到（已載入的章節中）';

  @override
  String hitCount(int count) {
    return '$count 處';
  }

  @override
  String hitCountLoaded(int count) {
    return '$count 處（已載入的章節中）';
  }

  @override
  String foundN(int count) {
    return '找到 $count 處';
  }

  @override
  String foundNListed(int count, int listed) {
    return '找到 $count 處，只列出前 $listed 處';
  }

  @override
  String get nothingFound => '找不到';

  @override
  String get searchReplaced => '搜尋替換後的文字';

  @override
  String get editReplacement => '編輯替換';

  @override
  String get replaceWith => '替換為…';

  @override
  String get replacementDetail => '替換詳情';

  @override
  String get ruleGone => '這筆替換已經刪除';

  @override
  String get searching => '正在搜尋…';

  @override
  String notFoundInBook(String from) {
    return '全書中找不到「$from」';
  }

  @override
  String replacedN(int count) {
    return '替換了 $count 處';
  }

  @override
  String replacedNChapters(int count, int chapters) {
    return '替換了 $count 處，在 $chapters 章中';
  }

  @override
  String pausedN(int count) {
    return '停用中；啟用後會替換 $count 處';
  }

  @override
  String pausedNChapters(int count, int chapters) {
    return '停用中；啟用後會替換 $count 處，在 $chapters 章中';
  }

  @override
  String get enterWordFirst => '請先填寫要替換的詞';

  @override
  String get wordAlreadyReplaced => '這個詞已經有替換了';

  @override
  String get editReplacementTitle => '編輯替換詞';

  @override
  String get originalWord => '原文中的詞';

  @override
  String get replaceWithHint => '換成（留空就是刪除）';

  @override
  String get removedMark => '（刪除）';

  @override
  String get noReplacements => '還沒有替換詞';

  @override
  String get replaceEmptyNote =>
      '把譯名、稱呼或錯字換成你習慣的寫法，閱讀時會自動替換。也可以先在「全文搜尋」裡找到它再替換。';

  @override
  String get searchBookText => '搜尋全書的文字';

  @override
  String get chapterListNotLoaded => '章節列表沒能載入，點這裡重試';

  @override
  String get fetchingChapters => '正在取得章節列表…';

  @override
  String loadingChapterN(int n, int total) {
    return '正在載入第 $n/$total 章';
  }

  @override
  String chaptersFailed(int count) {
    return '有 $count 章沒能載入，點這裡重試';
  }

  @override
  String allChaptersLoaded(int count) {
    return '已載入全部 $count 章';
  }

  @override
  String chapterNTitle(int n, String title) {
    return '第 $n 章 · $title';
  }

  @override
  String get checkForUpdates => '檢查更新';

  @override
  String get autoCheckUpdates => '自動檢查更新';

  @override
  String get updateChecking => '檢查中…';

  @override
  String get updateUpToDate => '已是最新版';

  @override
  String updateAvailable(String version) {
    return '新版本 $version';
  }

  @override
  String get updateCheckFailed => '檢查失敗';

  @override
  String get updateLatestToast => '已經是最新版本';

  @override
  String get updateUnreachable => '無法連上 GitHub，請稍後再試';

  @override
  String updateSkipped(String version) {
    return '不再提醒 $version，可以在設定中手動檢查';
  }

  @override
  String currentVersion(String version) {
    return '目前 $version';
  }

  @override
  String releasedOn(String date) {
    return '$date 發布';
  }

  @override
  String get newVersionFound => '有新版本';

  @override
  String get downloadUpdate => '下載新版本';

  @override
  String get downloadOnGitHub => '前往 GitHub 下載';

  @override
  String get skipThisVersion => '略過這個版本';

  @override
  String get updateLater => '以後再說';

  @override
  String updateDownloading(int percent) {
    return '下載中 $percent%';
  }

  @override
  String get updateDownloadingPlain => '下載中…';

  @override
  String get updateVerifying => '校驗中…';

  @override
  String get installUpdate => '安裝';

  @override
  String get cancelDownload => '取消下載';

  @override
  String get retryDownload => '重新下載';

  @override
  String get updateDownloadFailed => '下載失敗，可以重試或前往 GitHub 下載';

  @override
  String get updateFileBroken => '下載的檔案未通過校驗，請重新下載';

  @override
  String get updateInstallFailed => '無法開啟安裝程式';

  @override
  String get filter => '篩選';

  @override
  String get novelFilterTitle => '篩選小說';

  @override
  String get filterMinChars => '字數至少';

  @override
  String get filterMinBookmarks => '收藏至少';

  @override
  String get filterAny => '不限';

  @override
  String get filterReset => '重設';

  @override
  String get filterNote => 'pixiv 的搜尋無法依字數和收藏篩選，這裡邊載入邊篩，條件越嚴找得越慢';

  @override
  String get allHiddenFilter => '沒有符合篩選條件的小說';

  @override
  String get keepLooking => '跳過了很多不符合條件的作品，點此繼續找';

  @override
  String get play => '播放';

  @override
  String get playFromHere => '從這裡播放';

  @override
  String get pause => '暫停';

  @override
  String get playback => '圖片播放';

  @override
  String get playerInterval => '每張停留';

  @override
  String get playerWaitForLoad => '等圖片載入好再翻';

  @override
  String get playbackNote =>
      '點列表上方的播放按鈕，或長按作品選「從這裡播放」，全螢幕連著看插畫。不等載入時，到點還沒載入好的圖片會跳過。';

  @override
  String get playerEnded => '播完了';

  @override
  String get playFromStart => '從頭播放';

  @override
  String get playerLoadMoreFailed => '沒能載入更多';

  @override
  String get playerNothingPlayable => '接連幾十張都沒載入出來';

  @override
  String get zoomIn => '放大查看';

  @override
  String get workDetails => '作品詳情';

  @override
  String episodeN(int n) {
    return '第 $n 話';
  }

  @override
  String episodesCount(int count) {
    return '共 $count 話';
  }

  @override
  String pagesCount(int count) {
    return '$count 頁';
  }

  @override
  String get isFirstEpisode => '這是第一話';

  @override
  String get isLatestEpisode => '已經是最新一話';

  @override
  String get readFromFirst => '從第 1 話看起';

  @override
  String get blockMenu => '封鎖…';

  @override
  String get block => '封鎖';

  @override
  String get unblock => '取消封鎖';

  @override
  String blockThing(String what) {
    return '封鎖$what';
  }

  @override
  String unblockThing(String what) {
    return '取消封鎖$what';
  }

  @override
  String get thisWork => '這個作品';

  @override
  String authorNamed(String name) {
    return '作者 $name';
  }

  @override
  String get blockNote => '封鎖後不再出現在首頁、搜尋和相關作品裡';

  @override
  String get blockedToast => '已封鎖，可在設定裡取消';

  @override
  String get unblocked => '已取消封鎖';

  @override
  String get blockManage => '封鎖管理';

  @override
  String get blockManageNote =>
      '帶有這些標籤、出自這些作者的作品，以及單獨封鎖的作品，不會出現在首頁、搜尋、排行榜和相關作品裡。「我的」裡的收藏和瀏覽記錄不受影響。';

  @override
  String get blockedTags => '標籤';

  @override
  String get blockedAuthors => '作者';

  @override
  String get blockedWorks => '作品';

  @override
  String get blockAddTag => '新增標籤';

  @override
  String get blockTagHint => '標籤名稱，不用加 #';

  @override
  String get allHiddenBlocked => '這裡的作品都依你的設定隱藏了';

  @override
  String get publicOnes => '公開';

  @override
  String get privateOnes => '私密';

  @override
  String get saveOriginal => '儲存原圖';

  @override
  String get saveGif => '儲存為 GIF';

  @override
  String get saveThisPage => '儲存這一張原圖';

  @override
  String savePagesOf(int count) {
    return '儲存多張（共 $count 張）';
  }

  @override
  String saveAllPages(int count) {
    return '儲存全部 $count 張';
  }

  @override
  String saveSomePages(int count) {
    return '儲存 $count 張';
  }

  @override
  String get selectAll => '全選';

  @override
  String get selectNone => '全不選';

  @override
  String get sharePicture => '分享圖片';

  @override
  String get shareGif => '分享 GIF';

  @override
  String get saveTo => '儲存到';

  @override
  String get saving => '正在儲存…';

  @override
  String savingProgress(int done, int total) {
    return '正在儲存 $done/$total';
  }

  @override
  String get saveFailed => '沒有儲存成功，請再試一次';

  @override
  String savedToPhotos(int count) {
    return '已儲存 $count 張到相簿';
  }

  @override
  String savedToFolder(int count) {
    return '已儲存 $count 張';
  }

  @override
  String savedBeforeCancel(int count) {
    return '已停止，儲存了 $count 張';
  }

  @override
  String savedSome(int saved, int failed) {
    return '儲存了 $saved 張，$failed 張沒成功';
  }

  @override
  String get photosDenied => '沒有相簿權限，請到系統設定裡允許 PixNote 加入照片';

  @override
  String get noSpaceLeft => '儲存空間不足';

  @override
  String get makingGifPlain => '正在製作 GIF…';

  @override
  String makingGif(int percent) {
    return '正在製作 GIF $percent%';
  }

  @override
  String get preparingShare => '正在準備圖片…';

  @override
  String get shareFailed => '沒能分享，請再試一次';

  @override
  String get offlineNovels => '離線小說';

  @override
  String get offlineSave => '離線儲存';

  @override
  String get offlineSaveSeries => '離線儲存整個系列';

  @override
  String get offlineStarted => '開始離線儲存，進度在設定 → 離線小說裡';

  @override
  String get offlineStop => '停止離線儲存';

  @override
  String get offlineWaiting => '等待中';

  @override
  String offlineProgress(int done, int total) {
    return '正在儲存 $done/$total 章';
  }

  @override
  String get offlineSaved => '已離線儲存';

  @override
  String offlinePartly(int saved, int total) {
    return '已儲存 $saved/$total 章';
  }

  @override
  String offlineDone(String title) {
    return '《$title》已離線儲存';
  }

  @override
  String offlineSomeFailed(int count) {
    return '有 $count 章沒儲存成功，可以稍後繼續';
  }

  @override
  String get offlineFailed => '沒能離線儲存，請再試一次';

  @override
  String get offlineUpdate => '檢查並儲存新章節';

  @override
  String get offlineContinue => '繼續儲存';

  @override
  String get offlineRemove => '刪除離線內容';

  @override
  String get offlineRemoved => '已刪除離線內容';

  @override
  String get offlineEmpty => '還沒有離線儲存的小說。\n長按小說，或在系列、書籍頁裡點「離線儲存」';

  @override
  String get offlineNote => '正文、插圖和封面都存在本機，不佔圖片快取的額度，沒有網路也能讀。';

  @override
  String get backupAndRestore => '備份和還原';

  @override
  String get backUp => '匯出備份';

  @override
  String get restoreBackup => '從備份還原';

  @override
  String get backupNote => '備份包含設定、書籍、替換詞、閱讀進度、封鎖清單、瀏覽記錄和搜尋記錄，不包含登入資訊和離線小說的內容。';

  @override
  String get backupDone => '備份已儲存';

  @override
  String get backupFailed => '沒能匯出備份';

  @override
  String get backupInvalid => '這不是 PixNote 的備份檔案';

  @override
  String get backupTooNew => '這個備份來自較新的版本，請先更新 PixNote';

  @override
  String get restoreConfirm => '用備份取代這台裝置上現有的設定、書籍、閱讀進度和記錄？此操作無法復原。';

  @override
  String get restore => '還原';

  @override
  String get restoreDone => '已從備份還原';

  @override
  String get restoreFailed => '沒能還原備份';

  @override
  String tagNamed(String name) {
    return '標籤 $name';
  }
}
