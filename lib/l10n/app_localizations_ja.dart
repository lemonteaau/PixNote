// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get cancel => 'キャンセル';

  @override
  String get save => '保存';

  @override
  String get ok => 'OK';

  @override
  String get close => '閉じる';

  @override
  String get back => '戻る';

  @override
  String get more => 'その他';

  @override
  String get retry => '再試行';

  @override
  String get loading => '読み込み中';

  @override
  String get loadingEllipsis => '読み込み中…';

  @override
  String get endOfList => '— ここまでです —';

  @override
  String get loadFailedTapRetry => '読み込めませんでした。タップして再試行';

  @override
  String get notLoadedTapRetry => '読み込めませんでした。タップして再試行';

  @override
  String get copied => 'コピーしました';

  @override
  String get linkCopied => 'リンクをコピーしました';

  @override
  String get copyLink => 'リンクをコピー';

  @override
  String get openInBrowser => 'ブラウザで開く';

  @override
  String get cantOpenBrowser => 'ブラウザを開けませんでした';

  @override
  String get edit => '編集';

  @override
  String get delete => '削除';

  @override
  String get deleted => '削除しました';

  @override
  String get done => '完了';

  @override
  String get search => '検索';

  @override
  String get expand => '続きを見る';

  @override
  String get share => '共有';

  @override
  String get untitled => '（無題）';

  @override
  String get comments => 'コメント';

  @override
  String get bookmark => 'ブックマーク';

  @override
  String get follow => 'フォロー';

  @override
  String get following => 'フォロー中';

  @override
  String get author => '作者';

  @override
  String get aiGenerated => 'AI生成';

  @override
  String get original => 'オリジナル';

  @override
  String get login => 'ログイン';

  @override
  String get loginPixiv => 'pixivにログイン';

  @override
  String get logout => 'ログアウト';

  @override
  String get needLogin => 'pixivへのログインが必要です';

  @override
  String get illusts => 'イラスト';

  @override
  String get manga => 'マンガ';

  @override
  String get novels => '小説';

  @override
  String get ugoira => 'うごイラ';

  @override
  String views(String count) {
    return '$count 閲覧';
  }

  @override
  String bookmarksCount(String count) {
    return '$count ブックマーク';
  }

  @override
  String seriesLabel(String title) {
    return 'シリーズ · $title';
  }

  @override
  String get tabHome => 'ホーム';

  @override
  String get tabSearch => '検索';

  @override
  String get tabMe => 'マイページ';

  @override
  String get refreshShortcut => '更新 (⌘R / F5)';

  @override
  String get newWorks => '新しい作品があります';

  @override
  String get chanRecommended => 'おすすめ';

  @override
  String get chanRanking => 'ランキング';

  @override
  String get chanNewest => '新着';

  @override
  String get chanAll => 'すべて';

  @override
  String get groupArt => 'イラスト';

  @override
  String get groupFollow => 'フォロー';

  @override
  String commentsTotal(int count) {
    return 'コメント $count件';
  }

  @override
  String get noComments => 'まだコメントはありません';

  @override
  String get commentsNotLoaded => 'コメントを読み込めませんでした。タップして再試行';

  @override
  String get viewAllComments => 'すべてのコメントを見る';

  @override
  String viewAllCommentsCount(int count) {
    return '$count件のコメントをすべて見る';
  }

  @override
  String get repliesNotLoaded => '返信を読み込めませんでした。タップして再試行';

  @override
  String get moreReplies => '返信をさらに表示';

  @override
  String get showReplies => '返信を表示';

  @override
  String get justViewed => 'さっき見た作品';

  @override
  String get bookmarksTab => 'ブックマーク';

  @override
  String get findIt => '探す';

  @override
  String inKind(String kind) {
    return '$kindにあります';
  }

  @override
  String get profileNotLoaded => 'プロフィールを読み込めませんでした。タップして再試行';

  @override
  String get statFollowing => 'フォロー';

  @override
  String get statWorks => '作品';

  @override
  String get noBio => '自己紹介はまだありません';

  @override
  String get searchHint => 'タグや作品を検索';

  @override
  String get trendingTags => '人気のタグ';

  @override
  String get trendingNotLoaded => '人気のタグを読み込めませんでした。タップして再試行';

  @override
  String get nothingYet => 'まだありません';

  @override
  String get recentSearches => '最近の検索';

  @override
  String get deleteAll => 'すべて削除';

  @override
  String searchFor(String query) {
    return '「$query」を検索';
  }

  @override
  String get relatedWorks => '関連作品';

  @override
  String get detailNotLoaded => '詳細を読み込めませんでした。タップして再試行';

  @override
  String get allHiddenAi => 'AI生成作品のみのため、設定により非表示にしています';

  @override
  String get emptyHere => 'まだ何もありません';

  @override
  String get loginForFollowing => 'pixivにログインすると、フォローしているユーザーの新着作品が見られます';

  @override
  String loadFailedReason(String error) {
    return '読み込めませんでした：$error';
  }

  @override
  String get goLogin => 'ログインする';

  @override
  String get serialized => '連載';

  @override
  String get bookPill => 'ブック';

  @override
  String get unbookmark => 'ブックマーク解除';

  @override
  String viewAuthor(String name) {
    return '$nameさんのページを見る';
  }

  @override
  String viewBook(String title) {
    return '収録先のブック「$title」を見る';
  }

  @override
  String get mergeIntoBook => '同じ作者の他の小説とブックにまとめる';

  @override
  String get bookmarkedPublic => '公開でブックマークしました';

  @override
  String get bookmarkedPrivate => '非公開でブックマークしました';

  @override
  String get bookmarkVisibility => 'ブックマークの公開範囲';

  @override
  String get bookmarkPublic => '公開でブックマーク';

  @override
  String get bookmarkPrivate => '非公開でブックマーク';

  @override
  String get loginToBookmark => 'ブックマークやフォローにはログインが必要です';

  @override
  String failedReason(String error) {
    return '失敗しました：$error';
  }

  @override
  String loadFailedCode(String code) {
    return '読み込みに失敗しました（$code）';
  }

  @override
  String get loadFailed => '読み込みに失敗しました';

  @override
  String get sessionExpired => 'ログインの有効期限が切れました。もう一度ログインしてください';

  @override
  String loginFailedCode(String code) {
    return 'ログインに失敗しました（$code）';
  }

  @override
  String requestFailedCode(String code) {
    return 'リクエストに失敗しました（$code）';
  }

  @override
  String textLoadFailedCode(String code) {
    return '本文の読み込みに失敗しました（$code）';
  }

  @override
  String get textFormatUnknown => '本文の形式を認識できません';

  @override
  String get illustBookmarks => 'イラスト';

  @override
  String get novelBookmarks => '小説';

  @override
  String get history => '閲覧履歴';

  @override
  String get illustHistory => 'イラスト履歴';

  @override
  String get novelHistory => '小説履歴';

  @override
  String get settings => '設定';

  @override
  String get publicBookmarks => '公開ブックマーク';

  @override
  String get loginPitch => 'フォロー新着やブックマークをpixivと同期';

  @override
  String get cantReachPixiv => 'pixivに接続できません。ネットワークやプロキシを確認してもう一度お試しください';

  @override
  String get loginFailedRetry => 'ログインできませんでした。もう一度お試しください';

  @override
  String get loginPageNotOpened => 'ログインページを開けませんでした。下の別の方法をお試しください';

  @override
  String get loginPageUnsupported => 'この端末ではログインページを開けません。下の別の方法をお使いください';

  @override
  String get noLoginResult => 'ログイン結果を受け取れませんでした。もう一度お試しください';

  @override
  String get browserNotOpened => 'ブラウザを開けませんでした';

  @override
  String get codeNotFound => 'codeが見つかりません。pixiv:// で始まるリンクを丸ごと貼り付けてください';

  @override
  String get openLoginPageFirst => '先に「ログインページを開く」をタップしてログインしてください';

  @override
  String get loginIntro => 'フォローしているユーザーやブックマークをpixivと同期できます。';

  @override
  String get loggingIn => 'ログイン中…';

  @override
  String get loginWithPixiv => 'pixivアカウントでログイン';

  @override
  String get otherWays => 'その他の方法';

  @override
  String get loginPrivacy => 'PixNoteは非公式クライアントです。ログイン情報はこの端末にのみ保存されます。';

  @override
  String get pasteCallback => 'コールバックリンクを貼り付け';

  @override
  String get pasteCallbackHint =>
      'ブラウザから戻ってこない場合：ログインページを開いてログインし、pixiv:// で始まるアドレスをコピーしてここに貼り付けてください。';

  @override
  String get openLoginPage => 'ログインページを開く';

  @override
  String get continueAction => '続ける';

  @override
  String get loginWithToken => 'refresh tokenでログイン';

  @override
  String get tokenHint => '他のpixivクライアントから書き出したrefresh token。';

  @override
  String get cacheCleared => '画像キャッシュを削除しました';

  @override
  String get cacheClearFailed => 'キャッシュを削除できませんでした';

  @override
  String get cacheLimitNote => '画像キャッシュが上限を超えると、長く見ていない画像から削除されます';

  @override
  String get noHistory => '閲覧履歴はありません';

  @override
  String clearHistoryConfirm(int count) {
    return '閲覧履歴 $count件をすべて削除しますか？削除すると元に戻せません。';
  }

  @override
  String get clearHistory => '閲覧履歴を削除';

  @override
  String get historyCleared => '閲覧履歴を削除しました';

  @override
  String get logoutNote => 'ログアウトすると、この端末にこのアカウントのログイン情報は残りません。';

  @override
  String get appearance => '外観';

  @override
  String get theme => 'テーマ';

  @override
  String get browsing => '表示';

  @override
  String get hideAiNote =>
      'ホーム、検索、ユーザーページ、関連作品にAI生成のイラスト・マンガ・小説を表示せず、検索でもpixivに除外を依頼します。マイページのブックマークと閲覧履歴には影響しません。';

  @override
  String get hideAi => 'AI生成作品を非表示';

  @override
  String get hideUnavailable => '閲覧できない作品を非表示';

  @override
  String get hideUnavailableNote =>
      '削除・非公開・マイピク限定になった作品です。オンにすると、マイページのブックマークを含むすべての一覧に表示しません。';

  @override
  String get illustCards => 'イラストカード';

  @override
  String get cardText => 'カードの文字';

  @override
  String get cardTextAll => 'すべて';

  @override
  String get cardTextNoTitle => 'タイトルなし';

  @override
  String get cardTextNone => '画像のみ';

  @override
  String get illustCardsNote =>
      '一覧に表示されるイラスト・マンガのカードです。「タイトルなし」はタイトルだけを隠し、「画像のみ」は作者とブックマーク数も隠して画像だけにします。長押しでブックマークできます。小説のカードには影響しません。';

  @override
  String get hideBarsOnScroll => 'スクロール時にバーを隠す';

  @override
  String get ratingBadges => 'カードの年齢制限バッジ';

  @override
  String get ratingBadgesNote => '作品詳細のR-18 / R-18Gタグには影響しません。';

  @override
  String get network => 'ネットワーク';

  @override
  String get directNote =>
      '中国本土からプロキシなしでpixivに接続するための機能です。APIはHTTP/3、画像はドメインなしでpixivのサーバーに直接つなぎます。現時点でブロックされていない経路を使っているため、いつ使えなくなるかわかりません。ログインページはこの機能を通らないので、プロキシを使うか、refresh tokenでログインしてください。';

  @override
  String get directConnect => '直接接続（試験運用）';

  @override
  String get storage => 'ストレージ';

  @override
  String get clearImageCache => '画像キャッシュを削除';

  @override
  String get clearing => '削除中…';

  @override
  String get cacheLimit => 'キャッシュの上限';

  @override
  String get none => 'なし';

  @override
  String itemsCount(int count) {
    return '$count件';
  }

  @override
  String get account => 'アカウント';

  @override
  String get pixivAccount => 'pixivアカウント';

  @override
  String get about => 'このアプリについて';

  @override
  String versionLabel(String version) {
    return 'バージョン $version';
  }

  @override
  String get unofficialClient => '非公式pixivクライアント';

  @override
  String get followSystem => 'システム';

  @override
  String get themeLight => 'ライト';

  @override
  String get themeDark => 'ダーク';

  @override
  String get badgeAll => 'すべて';

  @override
  String get badgeR18gOnly => 'R-18Gのみ';

  @override
  String get badgeNone => '非表示';

  @override
  String get accentOrange => 'オレンジ';

  @override
  String get accentCoral => 'コーラル';

  @override
  String get accentPink => 'さくら';

  @override
  String get accentPurple => 'ぶどう';

  @override
  String get accentBlue => 'スカイ';

  @override
  String get accentTeal => 'ミント';

  @override
  String get accentGreen => 'フォレスト';

  @override
  String get custom => 'カスタム';

  @override
  String get accentColor => 'テーマカラー';

  @override
  String get hexHint => '6桁の16進数カラーコード（例：FF8E00）';

  @override
  String get colorTooLight => '色が薄いため、白い背景では見えにくいかもしれません';

  @override
  String get customAccent => 'テーマカラーをカスタム';

  @override
  String get language => '言語';

  @override
  String get justNow => 'たった今';

  @override
  String minutesAgo(int count) {
    return '$count分前';
  }

  @override
  String hoursAgo(int count) {
    return '$count時間前';
  }

  @override
  String daysAgo(int count) {
    return '$count日前';
  }

  @override
  String get lessThanMinute => '1分未満';

  @override
  String aboutMinutes(int count) {
    return '約$count分';
  }

  @override
  String aboutHours(String count) {
    return '約$count時間';
  }

  @override
  String charCount(String count) {
    return '$count文字';
  }

  @override
  String charCountTenThousand(String count) {
    return '$count万文字';
  }

  @override
  String get languageSystem => '端末の設定に従う';

  @override
  String get rename => '名前を変更';

  @override
  String get addChapters => '章を追加';

  @override
  String get replacements => '単語の置き換え';

  @override
  String get splitBook => 'このブックを解除';

  @override
  String splitConfirmRules(int count, int rules) {
    return 'この$count作品は個別の小説に戻り、このブックの置き換え$rules件も削除されます';
  }

  @override
  String splitConfirm(int count) {
    return 'この$count作品は個別の小説に戻ります';
  }

  @override
  String get split => '解除';

  @override
  String get splitDone => 'ブックを解除しました';

  @override
  String get removeFromBook => 'ブックから外す';

  @override
  String get bookSplitLastOne => '残りが1作品になったため、ブックを解除しました';

  @override
  String get book => 'ブック';

  @override
  String get bookGone => 'このブックは解除されました';

  @override
  String chaptersCount(int count) {
    return '全$count章';
  }

  @override
  String continueChapter(int n) {
    return '第$n章から続きを読む';
  }

  @override
  String get startChapterOne => '第1章から読む';

  @override
  String get bookNote =>
      'これらの小説を1冊のブックとして読めます。前の章・次の章はこの順番で進み、置き換えはすべての章に適用されます。右のハンドルをドラッグして並べ替え、長押しで章を外せます。ブックはこの端末にのみ保存されます。';

  @override
  String get series => 'シリーズ';

  @override
  String get seriesGuestNote => 'ログインしていないため、読める章だけを表示しています';

  @override
  String get readingNow => '読書中';

  @override
  String get backToTop => '先頭へ戻る';

  @override
  String chapterN(int n) {
    return '第$n章';
  }

  @override
  String get dragToReorder => 'ドラッグして並べ替え';

  @override
  String get readFinished => '読了';

  @override
  String readPercent(int percent) {
    return '$percent%まで読んだ';
  }

  @override
  String get bookTitle => 'ブック名';

  @override
  String get bookMade => 'ブックにまとめました';

  @override
  String get addedToBook => 'ブックに追加しました';

  @override
  String get makeBook => 'ブックにまとめる';

  @override
  String makeBookNote(String author) {
    return '$authorさんの小説から同じ物語の作品を選んで1冊のブックにまとめます。投稿日順に並び、あとからドラッグで並べ替えられます。pixivのシリーズはすでに1冊なので、ここには表示されません。';
  }

  @override
  String addToBookNote(String title) {
    return '選んだ作品は投稿日順に「$title」の後ろに追加されます。';
  }

  @override
  String inOtherBook(String title) {
    return '「$title」に収録中。まとめて追加されます';
  }

  @override
  String get pickAtLeastTwo => '2作品以上選んでください';

  @override
  String mergeN(int count) {
    return '$count作品をまとめる';
  }

  @override
  String get pickToAdd => '追加する作品を選択';

  @override
  String addN(int count) {
    return '$count作品を追加';
  }

  @override
  String get loginForAuthorNovels => 'ログインすると作者のすべての小説を表示できます';

  @override
  String nothingToMerge(String author) {
    return '$authorさんには、まとめられる他の単発小説がありません';
  }

  @override
  String nothingToAdd(String author) {
    return '$authorさんには、追加できる他の単発小説がありません';
  }

  @override
  String get fontSize => '文字サイズ';

  @override
  String get lineSpacing => '行間';

  @override
  String get paragraphSpacing => '段落の間隔';

  @override
  String get fontWeight => '文字の太さ';

  @override
  String get weightLight => '細';

  @override
  String get weightRegular => '標準';

  @override
  String get weightMedium => '中';

  @override
  String get weightSemibold => 'やや太';

  @override
  String get weightBold => '太';

  @override
  String get background => '背景';

  @override
  String get ruby => 'ルビ';

  @override
  String get autoScroll => '自動スクロール';

  @override
  String get stop => '停止';

  @override
  String get start => '開始';

  @override
  String get autoNext => '次の話へ自動で進む';

  @override
  String get off => 'オフ';

  @override
  String seconds(int count) {
    return '$count秒';
  }

  @override
  String get notSet => '未設定';

  @override
  String get contents => '目次';

  @override
  String get bgAuto => '自動';

  @override
  String get bgWhite => '白';

  @override
  String get bgSepia => 'セピア';

  @override
  String get bgGreen => 'グリーン';

  @override
  String get bgDark => '夜間';

  @override
  String pageN(int n) {
    return '$nページ';
  }

  @override
  String get copyParagraph => 'この段落をコピー';

  @override
  String get copyAll => '本文をすべてコピー';

  @override
  String get loginForText => 'ログインすると本文を読めます';

  @override
  String get textNotLoaded => '本文を読み込めませんでした';

  @override
  String get releaseForNext => '離すと次の話へ';

  @override
  String get pullForNext => '引き上げて次の話へ';

  @override
  String speedN(int speed) {
    return '速度 $speed';
  }

  @override
  String nextInSeconds(int count) {
    return '$count秒後に次の話へ';
  }

  @override
  String get now => '今すぐ';

  @override
  String bookLabel(String title) {
    return 'ブック · $title';
  }

  @override
  String chapterOf(int n, int total) {
    return '第$n/$total章';
  }

  @override
  String continueReadingPercent(String percent) {
    return '続きから読む $percent%';
  }

  @override
  String get theEnd => '終わり';

  @override
  String get nextEpisode => '次の話';

  @override
  String get continueReading => '続きを読む';

  @override
  String get keepPullingForNext => 'さらに引き上げて次の話へ';

  @override
  String get prevEpisode => '前の話';

  @override
  String commentsCount(String count) {
    return 'コメント $count';
  }

  @override
  String jumpToPage(int n) {
    return '$nページへ';
  }

  @override
  String get illustration => '挿絵';

  @override
  String get imageLoadFailed => '画像を読み込めませんでした';

  @override
  String get scopeSingle => 'この作品にのみ適用';

  @override
  String get scopeBook => 'ブックのすべての章に適用';

  @override
  String scopeBookNamed(String title) {
    return 'ブック「$title」のすべての章に適用';
  }

  @override
  String get scopeSeries => 'シリーズのすべての話に適用';

  @override
  String scopeSeriesNamed(String title) {
    return 'シリーズ「$title」のすべての話に適用';
  }

  @override
  String ruleDelete(String from) {
    return '「$from」を消す';
  }

  @override
  String ruleReplace(String from, String to) {
    return '「$from」→「$to」';
  }

  @override
  String get disable => '無効にする';

  @override
  String get enable => '有効にする';

  @override
  String get addReplacement => '置き換えを追加';

  @override
  String get rules => 'ルール';

  @override
  String get fullTextSearch => '全文検索';

  @override
  String get countEachWord => '各単語が全体で何回出てくるか数える';

  @override
  String get replaceNote =>
      '表示される文字だけを置き換え、原文は変わりません。ルビやリンク先には影響しません。単語が重なる場合は長いほうが優先され、置き換えた文字がさらに置き換えられることはありません。タップで適用箇所を確認、長押しで編集・削除できます。';

  @override
  String get disabled => '無効';

  @override
  String get notFoundIn => '見つかりません';

  @override
  String get notFoundLoaded => '見つかりません（読み込み済みの章）';

  @override
  String hitCount(int count) {
    return '$count件';
  }

  @override
  String hitCountLoaded(int count) {
    return '$count件（読み込み済みの章）';
  }

  @override
  String foundN(int count) {
    return '$count件見つかりました';
  }

  @override
  String foundNListed(int count, int listed) {
    return '$count件見つかりました（最初の$listed件を表示）';
  }

  @override
  String get nothingFound => '見つかりませんでした';

  @override
  String get searchReplaced => '置き換え後の文字で検索';

  @override
  String get editReplacement => '置き換えを編集';

  @override
  String get replaceWith => '置き換える…';

  @override
  String get replacementDetail => '置き換えの詳細';

  @override
  String get ruleGone => 'この置き換えは削除されました';

  @override
  String get searching => '検索中…';

  @override
  String notFoundInBook(String from) {
    return '「$from」は見つかりませんでした';
  }

  @override
  String replacedN(int count) {
    return '$count件を置き換えました';
  }

  @override
  String replacedNChapters(int count, int chapters) {
    return '$chapters章で$count件を置き換えました';
  }

  @override
  String pausedN(int count) {
    return '無効中。有効にすると$count件を置き換えます';
  }

  @override
  String pausedNChapters(int count, int chapters) {
    return '無効中。有効にすると$chapters章で$count件を置き換えます';
  }

  @override
  String get enterWordFirst => '置き換える単語を入力してください';

  @override
  String get wordAlreadyReplaced => 'この単語はすでに置き換え済みです';

  @override
  String get editReplacementTitle => '置き換えを編集';

  @override
  String get originalWord => '原文の単語';

  @override
  String get replaceWithHint => '置き換え後（空欄で削除）';

  @override
  String get removedMark => '（削除）';

  @override
  String get noReplacements => '置き換えはまだありません';

  @override
  String get replaceEmptyNote =>
      '訳名や呼び方、誤字をお好みの表記に置き換えて読めます。「全文検索」で見つけてから置き換えることもできます。';

  @override
  String get searchBookText => '全文から検索';

  @override
  String get chapterListNotLoaded => '章の一覧を読み込めませんでした。タップして再試行';

  @override
  String get fetchingChapters => '章の一覧を取得中…';

  @override
  String loadingChapterN(int n, int total) {
    return '第$n/$total章を読み込み中';
  }

  @override
  String chaptersFailed(int count) {
    return '$count章を読み込めませんでした。タップして再試行';
  }

  @override
  String allChaptersLoaded(int count) {
    return '全$count章を読み込みました';
  }

  @override
  String chapterNTitle(int n, String title) {
    return '第$n章 · $title';
  }

  @override
  String get checkForUpdates => 'アップデートを確認';

  @override
  String get autoCheckUpdates => 'アップデートを自動で確認';

  @override
  String get updateChecking => '確認中…';

  @override
  String get updateUpToDate => '最新です';

  @override
  String updateAvailable(String version) {
    return '$version があります';
  }

  @override
  String get updateCheckFailed => '確認できませんでした';

  @override
  String get updateLatestToast => '最新バージョンです';

  @override
  String get updateUnreachable => 'GitHub に接続できませんでした。しばらくしてからお試しください';

  @override
  String updateSkipped(String version) {
    return '$version の通知はしません。設定から手動で確認できます';
  }

  @override
  String currentVersion(String version) {
    return '現在 $version';
  }

  @override
  String releasedOn(String date) {
    return '$date リリース';
  }

  @override
  String get newVersionFound => '新しいバージョン';

  @override
  String get downloadUpdate => 'ダウンロード';

  @override
  String get downloadOnGitHub => 'GitHub でダウンロード';

  @override
  String get skipThisVersion => 'このバージョンをスキップ';

  @override
  String get updateLater => 'あとで';

  @override
  String updateDownloading(int percent) {
    return 'ダウンロード中 $percent%';
  }

  @override
  String get updateDownloadingPlain => 'ダウンロード中…';

  @override
  String get updateVerifying => '検証中…';

  @override
  String get installUpdate => 'インストール';

  @override
  String get cancelDownload => 'ダウンロードを中止';

  @override
  String get retryDownload => 'もう一度ダウンロード';

  @override
  String get updateDownloadFailed =>
      'ダウンロードに失敗しました。再試行するか GitHub からダウンロードしてください';

  @override
  String get updateFileBroken => 'ダウンロードしたファイルの検証に失敗しました。もう一度ダウンロードしてください';

  @override
  String get updateInstallFailed => 'インストーラーを開けませんでした';

  @override
  String get filter => '絞り込み';

  @override
  String get novelFilterTitle => '小説を絞り込む';

  @override
  String get filterMinChars => '文字数';

  @override
  String get filterMinBookmarks => 'ブックマーク数';

  @override
  String get filterAny => '指定なし';

  @override
  String get filterReset => 'リセット';

  @override
  String get filterNote =>
      'pixivの検索は文字数やブックマーク数で絞り込めないため、読み込みながら絞り込みます。条件が厳しいほど時間がかかります。';

  @override
  String get allHiddenFilter => '条件に合う小説はありません';

  @override
  String get keepLooking => '条件に合わない作品が続いたため止めました。タップして続ける';

  @override
  String get play => '再生';

  @override
  String get playFromHere => 'ここから再生';

  @override
  String get pause => '一時停止';

  @override
  String get playback => '画像の再生';

  @override
  String get playerInterval => '1枚の表示時間';

  @override
  String get playerWaitForLoad => '読み込みを待ってから次へ';

  @override
  String get playbackNote =>
      'リスト上の再生ボタンをタップするか、作品を長押しして「ここから再生」を選ぶと、イラストを全画面で次々に見られます。待たない場合、時間内に読み込めなかった画像は飛ばします。';

  @override
  String get playerEnded => '最後まで再生しました';

  @override
  String get playFromStart => '最初から再生';

  @override
  String get playerLoadMoreFailed => '続きを読み込めませんでした';

  @override
  String get playerNothingPlayable => '数十枚続けて読み込めませんでした';

  @override
  String get zoomIn => '拡大して見る';

  @override
  String get workDetails => '作品の詳細';

  @override
  String episodeN(int n) {
    return '第$n話';
  }

  @override
  String episodesCount(int count) {
    return '全$count話';
  }

  @override
  String pagesCount(int count) {
    return '$countページ';
  }

  @override
  String get isFirstEpisode => '最初の話です';

  @override
  String get isLatestEpisode => '最新話です';

  @override
  String get readFromFirst => '第1話から読む';

  @override
  String get blockMenu => 'ブロック…';

  @override
  String get block => 'ブロック';

  @override
  String get unblock => 'ブロック解除';

  @override
  String blockThing(String what) {
    return '$whatをブロック';
  }

  @override
  String unblockThing(String what) {
    return '$whatのブロックを解除';
  }

  @override
  String get thisWork => 'この作品';

  @override
  String authorNamed(String name) {
    return '作者「$name」';
  }

  @override
  String get blockNote => 'ブロックすると、ホーム・検索・関連作品に表示されなくなります';

  @override
  String get blockedToast => 'ブロックしました。設定で解除できます';

  @override
  String get unblocked => 'ブロックを解除しました';

  @override
  String get blockManage => 'ブロックの管理';

  @override
  String get blockManageNote =>
      'これらのタグが付いた作品、これらの作者の作品、個別にブロックした作品は、ホーム・検索・ランキング・関連作品に表示されません。マイページのブックマークと閲覧履歴には影響しません。';

  @override
  String get blockedTags => 'タグ';

  @override
  String get blockedAuthors => '作者';

  @override
  String get blockedWorks => '作品';

  @override
  String get blockAddTag => 'タグを追加';

  @override
  String get blockTagHint => 'タグ名（#は不要）';

  @override
  String get allHiddenBlocked => 'ここの作品はすべて設定により非表示になっています';

  @override
  String get publicOnes => '公開';

  @override
  String get privateOnes => '非公開';

  @override
  String get saveOriginal => '元画像を保存';

  @override
  String get saveGif => 'GIFで保存';

  @override
  String get saveThisPage => 'この1枚を元画像で保存';

  @override
  String savePagesOf(int count) {
    return '複数枚を保存（全$count枚）';
  }

  @override
  String saveAllPages(int count) {
    return '$count枚すべて保存';
  }

  @override
  String saveSomePages(int count) {
    return '$count枚を保存';
  }

  @override
  String get selectAll => 'すべて選択';

  @override
  String get selectNone => '選択を解除';

  @override
  String get sharePicture => '画像を共有';

  @override
  String get shareGif => 'GIFを共有';

  @override
  String get saveTo => '保存先';

  @override
  String get saving => '保存中…';

  @override
  String savingProgress(int done, int total) {
    return '保存中 $done/$total';
  }

  @override
  String get saveFailed => '保存できませんでした。もう一度お試しください';

  @override
  String savedToPhotos(int count) {
    return '$count枚を写真に保存しました';
  }

  @override
  String savedToFolder(int count) {
    return '$count枚を保存しました';
  }

  @override
  String savedBeforeCancel(int count) {
    return '中止しました。$count枚は保存済みです';
  }

  @override
  String savedSome(int saved, int failed) {
    return '$saved枚を保存、$failed枚は失敗しました';
  }

  @override
  String get photosDenied => '写真へのアクセスがありません。端末の設定でPixNoteに写真の追加を許可してください';

  @override
  String get noSpaceLeft => '空き容量が足りません';

  @override
  String get makingGifPlain => 'GIFを作成中…';

  @override
  String makingGif(int percent) {
    return 'GIFを作成中 $percent%';
  }

  @override
  String get preparingShare => '画像を準備中…';

  @override
  String get shareFailed => '共有できませんでした。もう一度お試しください';

  @override
  String get offlineNovels => 'オフライン小説';

  @override
  String get offlineSave => 'オフライン保存';

  @override
  String get offlineSaveSeries => 'シリーズ全体をオフライン保存';

  @override
  String get offlineStarted => 'オフライン保存を開始しました。進み具合は設定 → オフライン小説で確認できます';

  @override
  String get offlineStop => 'オフライン保存を中止';

  @override
  String get offlineWaiting => '待機中';

  @override
  String offlineProgress(int done, int total) {
    return '保存中 $done/$total章';
  }

  @override
  String get offlineSaved => 'オフライン保存済み';

  @override
  String offlinePartly(int saved, int total) {
    return '$saved/$total章を保存済み';
  }

  @override
  String offlineDone(String title) {
    return '「$title」をオフライン保存しました';
  }

  @override
  String offlineSomeFailed(int count) {
    return '$count章を保存できませんでした。後で続きから保存できます';
  }

  @override
  String get offlineFailed => 'オフライン保存できませんでした。もう一度お試しください';

  @override
  String get offlineUpdate => '新しい章を確認して保存';

  @override
  String get offlineContinue => '続きを保存';

  @override
  String get offlineRemove => 'オフラインデータを削除';

  @override
  String get offlineRemoved => 'オフラインデータを削除しました';

  @override
  String get offlineEmpty =>
      'オフライン保存した小説はまだありません。\n小説を長押しするか、シリーズや本のページで「オフライン保存」を選んでください';

  @override
  String get offlineNote => '本文・挿絵・表紙を端末に保存します。画像キャッシュの上限には含まれず、オフラインでも読めます。';

  @override
  String get backupAndRestore => 'バックアップと復元';

  @override
  String get backUp => 'バックアップを書き出す';

  @override
  String get restoreBackup => 'バックアップから復元';

  @override
  String get backupNote =>
      '設定、本、単語の置き換え、読書の進み具合、ブロックリスト、閲覧履歴、検索履歴が含まれます。ログイン情報とオフライン小説は含まれません。';

  @override
  String get backupDone => 'バックアップを保存しました';

  @override
  String get backupFailed => 'バックアップを書き出せませんでした';

  @override
  String get backupInvalid => 'PixNoteのバックアップではありません';

  @override
  String get backupTooNew => '新しいバージョンのバックアップです。先にPixNoteを更新してください';

  @override
  String get restoreConfirm =>
      'この端末の設定、本、読書の進み具合、履歴をバックアップの内容で置き換えますか？この操作は取り消せません。';

  @override
  String get restore => '復元';

  @override
  String get restoreDone => 'バックアップから復元しました';

  @override
  String get restoreFailed => 'バックアップを復元できませんでした';

  @override
  String tagNamed(String name) {
    return 'タグ「$name」';
  }
}
