// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get cancel => '취소';

  @override
  String get save => '저장';

  @override
  String get ok => '확인';

  @override
  String get close => '닫기';

  @override
  String get back => '뒤로';

  @override
  String get more => '더보기';

  @override
  String get retry => '다시 시도';

  @override
  String get loading => '불러오는 중';

  @override
  String get loadingEllipsis => '불러오는 중…';

  @override
  String get endOfList => '— 마지막이에요 —';

  @override
  String get loadFailedTapRetry => '불러오지 못했어요. 눌러서 다시 시도';

  @override
  String get notLoadedTapRetry => '불러오지 못했어요. 눌러서 다시 시도';

  @override
  String get copied => '복사했어요';

  @override
  String get linkCopied => '링크를 복사했어요';

  @override
  String get copyLink => '링크 복사';

  @override
  String get openInBrowser => '브라우저에서 열기';

  @override
  String get cantOpenBrowser => '브라우저를 열 수 없어요';

  @override
  String get edit => '편집';

  @override
  String get delete => '삭제';

  @override
  String get deleted => '삭제했어요';

  @override
  String get done => '완료';

  @override
  String get search => '검색';

  @override
  String get expand => '더보기';

  @override
  String get share => '공유';

  @override
  String get untitled => '(제목 없음)';

  @override
  String get comments => '댓글';

  @override
  String get bookmark => '북마크';

  @override
  String get follow => '팔로우';

  @override
  String get following => '팔로잉';

  @override
  String get author => '작가';

  @override
  String get aiGenerated => 'AI 생성';

  @override
  String get original => '오리지널';

  @override
  String get login => '로그인';

  @override
  String get loginPixiv => 'pixiv 로그인';

  @override
  String get logout => '로그아웃';

  @override
  String get needLogin => 'pixiv 로그인이 필요해요';

  @override
  String get illusts => '일러스트';

  @override
  String get manga => '만화';

  @override
  String get novels => '소설';

  @override
  String get ugoira => '우고이라';

  @override
  String views(String count) {
    return '조회 $count';
  }

  @override
  String bookmarksCount(String count) {
    return '북마크 $count';
  }

  @override
  String seriesLabel(String title) {
    return '시리즈 · $title';
  }

  @override
  String get tabHome => '홈';

  @override
  String get tabSearch => '검색';

  @override
  String get tabMe => '마이';

  @override
  String get refreshShortcut => '새로고침 (⌘R / F5)';

  @override
  String get newWorks => '새 작품이 있어요';

  @override
  String get chanRecommended => '추천';

  @override
  String get chanRanking => '랭킹';

  @override
  String get chanNewest => '최신';

  @override
  String get chanAll => '전체';

  @override
  String get groupArt => '일러스트';

  @override
  String get groupFollow => '팔로우';

  @override
  String commentsTotal(int count) {
    return '댓글 $count개';
  }

  @override
  String get noComments => '아직 댓글이 없어요';

  @override
  String get commentsNotLoaded => '댓글을 불러오지 못했어요. 눌러서 다시 시도';

  @override
  String get viewAllComments => '댓글 모두 보기';

  @override
  String viewAllCommentsCount(int count) {
    return '댓글 $count개 모두 보기';
  }

  @override
  String get repliesNotLoaded => '답글을 불러오지 못했어요. 눌러서 다시 시도';

  @override
  String get moreReplies => '답글 더 보기';

  @override
  String get showReplies => '답글 보기';

  @override
  String get justViewed => '방금 본 작품';

  @override
  String get bookmarksTab => '북마크';

  @override
  String get findIt => '찾기';

  @override
  String inKind(String kind) {
    return '$kind에 있어요';
  }

  @override
  String get profileNotLoaded => '프로필을 불러오지 못했어요. 눌러서 다시 시도';

  @override
  String get statFollowing => '팔로우';

  @override
  String get statWorks => '작품';

  @override
  String get noBio => '아직 소개가 없어요';

  @override
  String get searchHint => '태그나 작품 검색';

  @override
  String get trendingTags => '인기 태그';

  @override
  String get trendingNotLoaded => '인기 태그를 불러오지 못했어요. 눌러서 다시 시도';

  @override
  String get nothingYet => '아직 없어요';

  @override
  String get recentSearches => '최근 검색';

  @override
  String get deleteAll => '모두 삭제';

  @override
  String searchFor(String query) {
    return '“$query” 검색';
  }

  @override
  String get relatedWorks => '관련 작품';

  @override
  String get detailNotLoaded => '상세 정보를 불러오지 못했어요. 눌러서 다시 시도';

  @override
  String get allHiddenAi => 'AI 생성 작품만 있어서 설정에 따라 숨겼어요';

  @override
  String get emptyHere => '아직 아무것도 없어요';

  @override
  String get loginForFollowing => 'pixiv에 로그인하면 팔로우한 작가의 새 작품을 볼 수 있어요';

  @override
  String loadFailedReason(String error) {
    return '불러오지 못했어요: $error';
  }

  @override
  String get goLogin => '로그인하기';

  @override
  String get serialized => '연재';

  @override
  String get bookPill => '책';

  @override
  String get unbookmark => '북마크 해제';

  @override
  String viewAuthor(String name) {
    return '$name 작가 보기';
  }

  @override
  String viewBook(String title) {
    return '수록된 책 “$title” 보기';
  }

  @override
  String get mergeIntoBook => '같은 작가의 다른 소설과 책으로 묶기';

  @override
  String get bookmarkedPublic => '공개로 북마크했어요';

  @override
  String get bookmarkedPrivate => '비공개로 북마크했어요';

  @override
  String get bookmarkVisibility => '북마크 공개 범위';

  @override
  String get bookmarkPublic => '공개 북마크';

  @override
  String get bookmarkPrivate => '비공개 북마크';

  @override
  String get loginToBookmark => '북마크와 팔로우는 로그인 후에 할 수 있어요';

  @override
  String failedReason(String error) {
    return '실패했어요: $error';
  }

  @override
  String loadFailedCode(String code) {
    return '불러오지 못했어요 ($code)';
  }

  @override
  String get loadFailed => '불러오지 못했어요';

  @override
  String get sessionExpired => '로그인이 만료됐어요. 다시 로그인해 주세요';

  @override
  String loginFailedCode(String code) {
    return '로그인 실패 ($code)';
  }

  @override
  String requestFailedCode(String code) {
    return '요청 실패 ($code)';
  }

  @override
  String textLoadFailedCode(String code) {
    return '본문을 불러오지 못했어요 ($code)';
  }

  @override
  String get textFormatUnknown => '본문 형식을 인식할 수 없어요';

  @override
  String get illustBookmarks => '일러스트';

  @override
  String get novelBookmarks => '소설';

  @override
  String get history => '열람 기록';

  @override
  String get illustHistory => '일러스트 기록';

  @override
  String get novelHistory => '소설 기록';

  @override
  String get settings => '설정';

  @override
  String get publicBookmarks => '공개 북마크';

  @override
  String get loginPitch => '팔로우 소식과 북마크를 pixiv와 동기화';

  @override
  String get cantReachPixiv => 'pixiv에 연결할 수 없어요. 네트워크나 프록시를 확인한 뒤 다시 시도해 주세요';

  @override
  String get loginFailedRetry => '로그인하지 못했어요. 다시 시도해 주세요';

  @override
  String get loginPageNotOpened => '로그인 페이지를 열지 못했어요. 아래의 다른 방법을 시도해 보세요';

  @override
  String get loginPageUnsupported =>
      '이 기기에서는 로그인 페이지를 열 수 없어요. 아래의 다른 방법을 이용해 주세요';

  @override
  String get noLoginResult => '로그인 결과를 받지 못했어요. 다시 시도해 주세요';

  @override
  String get browserNotOpened => '브라우저를 열지 못했어요';

  @override
  String get codeNotFound => 'code를 찾지 못했어요. pixiv:// 링크 전체를 붙여 넣어 주세요';

  @override
  String get openLoginPageFirst => '먼저 ‘로그인 페이지 열기’를 눌러 로그인해 주세요';

  @override
  String get loginIntro => '팔로우한 작가와 북마크를 pixiv와 동기화할 수 있어요.';

  @override
  String get loggingIn => '로그인 중…';

  @override
  String get loginWithPixiv => 'pixiv 계정으로 로그인';

  @override
  String get otherWays => '다른 방법';

  @override
  String get loginPrivacy => 'PixNote는 비공식 클라이언트예요. 로그인 정보는 이 기기에만 저장돼요.';

  @override
  String get pasteCallback => '콜백 링크 붙여 넣기';

  @override
  String get pasteCallbackHint =>
      '브라우저에서 돌아오지 않으면: 로그인 페이지를 열어 로그인한 뒤, pixiv:// 로 시작하는 주소를 복사해 여기에 붙여 넣으세요.';

  @override
  String get openLoginPage => '로그인 페이지 열기';

  @override
  String get continueAction => '계속';

  @override
  String get loginWithToken => 'refresh token으로 로그인';

  @override
  String get tokenHint => '다른 pixiv 클라이언트에서 내보낸 refresh token.';

  @override
  String get cacheCleared => '이미지 캐시를 지웠어요';

  @override
  String get cacheClearFailed => '캐시를 지우지 못했어요';

  @override
  String get cacheLimitNote => '이미지 캐시가 한도를 넘으면 가장 오래 안 본 이미지부터 지워져요';

  @override
  String get noHistory => '열람 기록이 없어요';

  @override
  String clearHistoryConfirm(int count) {
    return '열람 기록 $count개를 모두 지울까요? 지우면 되돌릴 수 없어요.';
  }

  @override
  String get clearHistory => '열람 기록 지우기';

  @override
  String get historyCleared => '열람 기록을 지웠어요';

  @override
  String get logoutNote => '로그아웃하면 이 기기에 이 계정의 로그인 정보가 더 이상 남지 않아요.';

  @override
  String get appearance => '화면';

  @override
  String get theme => '테마';

  @override
  String get browsing => '탐색';

  @override
  String get hideAiNote =>
      '홈, 검색, 작가 페이지, 관련 작품에서 AI 생성 일러스트·만화·소설을 보여 주지 않고, 검색할 때도 pixiv에 제외를 요청해요. 마이의 북마크와 열람 기록에는 영향이 없어요.';

  @override
  String get hideAi => 'AI 생성 작품 숨기기';

  @override
  String get hideUnavailable => '볼 수 없는 작품 숨기기';

  @override
  String get hideUnavailableNote =>
      '삭제됐거나 비공개, 마이픽 한정으로 바뀐 작품이에요. 켜면 마이의 북마크를 포함한 모든 목록에서 보여 주지 않아요.';

  @override
  String get illustCards => '일러스트 카드';

  @override
  String get cardText => '카드 글자';

  @override
  String get cardTextAll => '전체';

  @override
  String get cardTextNoTitle => '제목 없이';

  @override
  String get cardTextNone => '이미지만';

  @override
  String get illustCardsNote =>
      '목록에 보이는 일러스트·만화 카드예요. \'제목 없이\'는 제목만 숨기고, \'이미지만\'은 작가와 북마크 수도 숨겨 이미지만 남겨요. 카드를 길게 눌러 북마크할 수 있어요. 소설 카드에는 영향이 없어요.';

  @override
  String get hideBarsOnScroll => '스크롤할 때 상단·하단 바 숨기기';

  @override
  String get ratingBadges => '카드의 연령 제한 배지';

  @override
  String get ratingBadgesNote => '작품 상세의 R-18 / R-18G 태그에는 영향이 없어요.';

  @override
  String get network => '네트워크';

  @override
  String get directNote =>
      '중국 본토에서 프록시 없이 pixiv에 접속하기 위한 기능이에요. API는 HTTP/3로, 이미지는 도메인 없이 pixiv 서버에 바로 연결해요. 아직 차단되지 않은 경로를 쓰는 것이라 언제든 막힐 수 있어요. 로그인 페이지는 이 기능을 거치지 않으니 프록시를 쓰거나 refresh token으로 로그인하세요.';

  @override
  String get directConnect => '직접 연결 (실험적)';

  @override
  String get storage => '저장 공간';

  @override
  String get clearImageCache => '이미지 캐시 지우기';

  @override
  String get clearing => '지우는 중…';

  @override
  String get cacheLimit => '캐시 한도';

  @override
  String get none => '없음';

  @override
  String itemsCount(int count) {
    return '$count개';
  }

  @override
  String get account => '계정';

  @override
  String get pixivAccount => 'pixiv 계정';

  @override
  String get about => '정보';

  @override
  String versionLabel(String version) {
    return '버전 $version';
  }

  @override
  String get unofficialClient => '비공식 pixiv 클라이언트';

  @override
  String get followSystem => '시스템';

  @override
  String get themeLight => '라이트';

  @override
  String get themeDark => '다크';

  @override
  String get badgeAll => '모두';

  @override
  String get badgeR18gOnly => 'R-18G만';

  @override
  String get badgeNone => '숨김';

  @override
  String get accentOrange => '오렌지';

  @override
  String get accentCoral => '코랄';

  @override
  String get accentPink => '벚꽃';

  @override
  String get accentPurple => '포도';

  @override
  String get accentBlue => '하늘';

  @override
  String get accentTeal => '민트';

  @override
  String get accentGreen => '숲';

  @override
  String get custom => '직접 설정';

  @override
  String get accentColor => '테마 색상';

  @override
  String get hexHint => '6자리 16진수 색상 코드 (예: FF8E00)';

  @override
  String get colorTooLight => '색이 연해서 흰 배경에서는 잘 안 보일 수 있어요';

  @override
  String get customAccent => '테마 색상 직접 설정';

  @override
  String get language => '언어';

  @override
  String get justNow => '방금';

  @override
  String minutesAgo(int count) {
    return '$count분 전';
  }

  @override
  String hoursAgo(int count) {
    return '$count시간 전';
  }

  @override
  String daysAgo(int count) {
    return '$count일 전';
  }

  @override
  String get lessThanMinute => '1분 미만';

  @override
  String aboutMinutes(int count) {
    return '약 $count분';
  }

  @override
  String aboutHours(String count) {
    return '약 $count시간';
  }

  @override
  String charCount(String count) {
    return '$count자';
  }

  @override
  String charCountTenThousand(String count) {
    return '$count만 자';
  }

  @override
  String get languageSystem => '시스템 설정 따르기';

  @override
  String get rename => '이름 바꾸기';

  @override
  String get addChapters => '챕터 추가';

  @override
  String get replacements => '단어 바꾸기';

  @override
  String get splitBook => '이 책 풀기';

  @override
  String splitConfirmRules(int count, int rules) {
    return '이 $count편은 다시 따로따로인 소설이 되고, 이 책의 단어 바꾸기 $rules개도 지워져요';
  }

  @override
  String splitConfirm(int count) {
    return '이 $count편은 다시 따로따로인 소설이 돼요';
  }

  @override
  String get split => '풀기';

  @override
  String get splitDone => '책을 풀었어요';

  @override
  String get removeFromBook => '책에서 빼기';

  @override
  String get bookSplitLastOne => '한 편만 남아서 책을 풀었어요';

  @override
  String get book => '책';

  @override
  String get bookGone => '이 책은 이미 풀렸어요';

  @override
  String chaptersCount(int count) {
    return '$count장';
  }

  @override
  String continueChapter(int n) {
    return '$n장 이어 읽기';
  }

  @override
  String get startChapterOne => '1장부터 읽기';

  @override
  String get bookNote =>
      '이 소설들을 한 권의 책으로 읽어요. 이전 장·다음 장은 이 순서대로 넘어가고, 단어 바꾸기는 모든 장에 적용돼요. 오른쪽 손잡이를 끌어 순서를 바꾸고, 길게 누르면 장을 뺄 수 있어요. 책은 이 기기에만 저장돼요.';

  @override
  String get series => '시리즈';

  @override
  String get seriesGuestNote => '로그인하지 않아 읽을 수 있는 장만 표시됩니다';

  @override
  String get readingNow => '읽는 중';

  @override
  String get backToTop => '맨 위로';

  @override
  String chapterN(int n) {
    return '$n장';
  }

  @override
  String get dragToReorder => '끌어서 순서 바꾸기';

  @override
  String get readFinished => '다 읽음';

  @override
  String readPercent(int percent) {
    return '$percent% 읽음';
  }

  @override
  String get bookTitle => '책 제목';

  @override
  String get bookMade => '책으로 묶었어요';

  @override
  String get addedToBook => '책에 추가했어요';

  @override
  String get makeBook => '책으로 묶기';

  @override
  String makeBookNote(String author) {
    return '$author 작가의 소설 중 같은 이야기에 속하는 편들을 골라 한 권의 책으로 묶어요. 게시일 순으로 정렬되고, 나중에 끌어서 순서를 바꿀 수 있어요. pixiv 시리즈는 이미 한 권이라 여기에 없어요.';
  }

  @override
  String addToBookNote(String title) {
    return '고른 편들은 게시일 순으로 “$title” 뒤에 붙어요.';
  }

  @override
  String inOtherBook(String title) {
    return '“$title”에 있어요. 함께 합쳐져요';
  }

  @override
  String get pickAtLeastTwo => '두 편 이상 골라 주세요';

  @override
  String mergeN(int count) {
    return '$count편 묶기';
  }

  @override
  String get pickToAdd => '추가할 편을 골라 주세요';

  @override
  String addN(int count) {
    return '$count편 추가';
  }

  @override
  String get loginForAuthorNovels => '로그인하면 작가의 모든 소설을 볼 수 있어요';

  @override
  String nothingToMerge(String author) {
    return '$author 작가에게는 묶을 수 있는 다른 단편 소설이 없어요';
  }

  @override
  String nothingToAdd(String author) {
    return '$author 작가에게는 추가할 수 있는 다른 단편 소설이 없어요';
  }

  @override
  String get fontSize => '글자 크기';

  @override
  String get lineSpacing => '줄 간격';

  @override
  String get paragraphSpacing => '문단 간격';

  @override
  String get fontWeight => '글자 굵기';

  @override
  String get weightLight => '가늘게';

  @override
  String get weightRegular => '보통';

  @override
  String get weightMedium => '중간';

  @override
  String get weightSemibold => '약간 굵게';

  @override
  String get weightBold => '굵게';

  @override
  String get background => '배경';

  @override
  String get ruby => '루비';

  @override
  String get autoScroll => '자동 스크롤';

  @override
  String get stop => '정지';

  @override
  String get start => '시작';

  @override
  String get autoNext => '다음 화로 자동 이동';

  @override
  String get off => '끔';

  @override
  String seconds(int count) {
    return '$count초';
  }

  @override
  String get notSet => '없음';

  @override
  String get contents => '목차';

  @override
  String get bgAuto => '자동';

  @override
  String get bgWhite => '흰색';

  @override
  String get bgSepia => '세피아';

  @override
  String get bgGreen => '그린';

  @override
  String get bgDark => '야간';

  @override
  String pageN(int n) {
    return '$n페이지';
  }

  @override
  String get copyParagraph => '이 단락 복사';

  @override
  String get copyAll => '전체 복사';

  @override
  String get loginForText => '로그인하면 본문을 읽을 수 있어요';

  @override
  String get textNotLoaded => '본문을 불러오지 못했어요';

  @override
  String get releaseForNext => '놓으면 다음 화로';

  @override
  String get pullForNext => '위로 당겨 다음 화로';

  @override
  String speedN(int speed) {
    return '속도 $speed';
  }

  @override
  String nextInSeconds(int count) {
    return '$count초 후 다음 화로';
  }

  @override
  String get now => '지금';

  @override
  String bookLabel(String title) {
    return '책 · $title';
  }

  @override
  String chapterOf(int n, int total) {
    return '$n/$total장';
  }

  @override
  String continueReadingPercent(String percent) {
    return '이어 읽기 $percent%';
  }

  @override
  String get theEnd => '끝';

  @override
  String get nextEpisode => '다음 화';

  @override
  String get continueReading => '계속 읽기';

  @override
  String get keepPullingForNext => '계속 당기면 다음 화로 넘어가요';

  @override
  String get prevEpisode => '이전 화';

  @override
  String commentsCount(String count) {
    return '댓글 $count';
  }

  @override
  String jumpToPage(int n) {
    return '$n페이지로 이동';
  }

  @override
  String get illustration => '삽화';

  @override
  String get imageLoadFailed => '이미지를 불러오지 못했어요';

  @override
  String get scopeSingle => '이 작품에만 적용';

  @override
  String get scopeBook => '책의 모든 장에 적용';

  @override
  String scopeBookNamed(String title) {
    return '책 “$title”의 모든 장에 적용';
  }

  @override
  String get scopeSeries => '시리즈의 모든 화에 적용';

  @override
  String scopeSeriesNamed(String title) {
    return '시리즈 “$title”의 모든 화에 적용';
  }

  @override
  String ruleDelete(String from) {
    return '“$from” 지우기';
  }

  @override
  String ruleReplace(String from, String to) {
    return '“$from” → “$to”';
  }

  @override
  String get disable => '끄기';

  @override
  String get enable => '켜기';

  @override
  String get addReplacement => '바꿀 단어 추가';

  @override
  String get rules => '규칙';

  @override
  String get fullTextSearch => '본문 검색';

  @override
  String get countEachWord => '각 단어가 책 전체에 몇 번 나오는지 세기';

  @override
  String get replaceNote =>
      '화면에 보이는 글자만 바꾸고 원문은 그대로예요. 루비와 링크 주소에는 영향이 없어요. 단어가 겹치면 긴 쪽이 우선이고, 바뀐 글자는 다시 바뀌지 않아요. 눌러서 적용된 곳을 보고, 길게 눌러 편집하거나 삭제하세요.';

  @override
  String get disabled => '꺼짐';

  @override
  String get notFoundIn => '없음';

  @override
  String get notFoundLoaded => '없음 (불러온 장 기준)';

  @override
  String hitCount(int count) {
    return '$count곳';
  }

  @override
  String hitCountLoaded(int count) {
    return '$count곳 (불러온 장 기준)';
  }

  @override
  String foundN(int count) {
    return '$count곳 찾았어요';
  }

  @override
  String foundNListed(int count, int listed) {
    return '$count곳 찾았어요. 처음 $listed곳만 보여요';
  }

  @override
  String get nothingFound => '찾지 못했어요';

  @override
  String get searchReplaced => '바뀐 글자로 검색';

  @override
  String get editReplacement => '바꾸기 편집';

  @override
  String get replaceWith => '다른 말로 바꾸기…';

  @override
  String get replacementDetail => '바꾸기 상세';

  @override
  String get ruleGone => '이 바꾸기는 삭제됐어요';

  @override
  String get searching => '찾는 중…';

  @override
  String notFoundInBook(String from) {
    return '“$from”을(를) 찾지 못했어요';
  }

  @override
  String replacedN(int count) {
    return '$count곳을 바꿨어요';
  }

  @override
  String replacedNChapters(int count, int chapters) {
    return '$chapters개 장에서 $count곳을 바꿨어요';
  }

  @override
  String pausedN(int count) {
    return '꺼져 있어요. 켜면 $count곳을 바꿔요';
  }

  @override
  String pausedNChapters(int count, int chapters) {
    return '꺼져 있어요. 켜면 $chapters개 장에서 $count곳을 바꿔요';
  }

  @override
  String get enterWordFirst => '바꿀 단어를 먼저 입력해 주세요';

  @override
  String get wordAlreadyReplaced => '이 단어는 이미 바꾸기가 있어요';

  @override
  String get editReplacementTitle => '바꾸기 편집';

  @override
  String get originalWord => '원문의 단어';

  @override
  String get replaceWithHint => '바꿀 말 (비워 두면 삭제)';

  @override
  String get removedMark => '(삭제)';

  @override
  String get noReplacements => '아직 바꿀 단어가 없어요';

  @override
  String get replaceEmptyNote =>
      '번역명, 호칭, 오타를 익숙한 표기로 바꿔서 읽을 수 있어요. ‘본문 검색’에서 먼저 찾은 뒤 바꿀 수도 있어요.';

  @override
  String get searchBookText => '책 전체에서 검색';

  @override
  String get chapterListNotLoaded => '장 목록을 불러오지 못했어요. 눌러서 다시 시도';

  @override
  String get fetchingChapters => '장 목록을 가져오는 중…';

  @override
  String loadingChapterN(int n, int total) {
    return '$n/$total장 불러오는 중';
  }

  @override
  String chaptersFailed(int count) {
    return '$count개 장을 불러오지 못했어요. 눌러서 다시 시도';
  }

  @override
  String allChaptersLoaded(int count) {
    return '$count개 장을 모두 불러왔어요';
  }

  @override
  String chapterNTitle(int n, String title) {
    return '$n장 · $title';
  }

  @override
  String get checkForUpdates => '업데이트 확인';

  @override
  String get autoCheckUpdates => '자동으로 업데이트 확인';

  @override
  String get updateChecking => '확인 중…';

  @override
  String get updateUpToDate => '최신 버전';

  @override
  String updateAvailable(String version) {
    return '새 버전 $version';
  }

  @override
  String get updateCheckFailed => '확인 실패';

  @override
  String get updateLatestToast => '최신 버전이에요';

  @override
  String get updateUnreachable => 'GitHub에 연결하지 못했어요. 잠시 후 다시 시도해 주세요';

  @override
  String updateSkipped(String version) {
    return '$version 알림을 더 이상 표시하지 않아요. 설정에서 직접 확인할 수 있어요';
  }

  @override
  String currentVersion(String version) {
    return '현재 $version';
  }

  @override
  String releasedOn(String date) {
    return '$date 출시';
  }

  @override
  String get newVersionFound => '새 버전';

  @override
  String get downloadUpdate => '다운로드';

  @override
  String get downloadOnGitHub => 'GitHub에서 다운로드';

  @override
  String get skipThisVersion => '이 버전 건너뛰기';

  @override
  String get updateLater => '나중에';

  @override
  String updateDownloading(int percent) {
    return '다운로드 중 $percent%';
  }

  @override
  String get updateDownloadingPlain => '다운로드 중…';

  @override
  String get updateVerifying => '확인 중…';

  @override
  String get installUpdate => '설치';

  @override
  String get cancelDownload => '다운로드 취소';

  @override
  String get retryDownload => '다시 다운로드';

  @override
  String get updateDownloadFailed => '다운로드하지 못했어요. 다시 시도하거나 GitHub에서 다운로드해 주세요';

  @override
  String get updateFileBroken => '다운로드한 파일이 검증을 통과하지 못했어요. 다시 다운로드해 주세요';

  @override
  String get updateInstallFailed => '설치 프로그램을 열 수 없어요';

  @override
  String get filter => '필터';

  @override
  String get novelFilterTitle => '소설 필터';

  @override
  String get filterMinChars => '최소 글자 수';

  @override
  String get filterMinBookmarks => '최소 북마크 수';

  @override
  String get filterAny => '제한 없음';

  @override
  String get filterReset => '초기화';

  @override
  String get filterNote =>
      'pixiv 검색은 글자 수나 북마크 수로 거를 수 없어서 불러오면서 거릅니다. 조건이 엄격할수록 오래 걸립니다.';

  @override
  String get allHiddenFilter => '조건에 맞는 소설이 없습니다';

  @override
  String get keepLooking => '조건에 맞지 않는 작품이 많아 멈췄습니다. 탭해서 계속 찾기';

  @override
  String get play => '재생';

  @override
  String get playFromHere => '여기서부터 재생';

  @override
  String get pause => '일시정지';

  @override
  String get playback => '이미지 재생';

  @override
  String get playerInterval => '한 장당 표시 시간';

  @override
  String get playerWaitForLoad => '로딩을 기다린 뒤 넘기기';

  @override
  String get playbackNote =>
      '목록 위의 재생 버튼을 누르거나 작품을 길게 눌러 “여기서부터 재생”을 고르면 일러스트를 전체 화면으로 이어서 볼 수 있습니다. 기다리지 않으면 제시간에 로딩되지 않은 이미지는 건너뜁니다.';

  @override
  String get playerEnded => '모두 재생했습니다';

  @override
  String get playFromStart => '처음부터 재생';

  @override
  String get playerLoadMoreFailed => '더 불러오지 못했습니다';

  @override
  String get playerNothingPlayable => '수십 장 연속으로 로딩되지 않았습니다';

  @override
  String get zoomIn => '확대해서 보기';

  @override
  String get workDetails => '작품 상세';

  @override
  String episodeN(int n) {
    return '$n화';
  }

  @override
  String episodesCount(int count) {
    return '총 $count화';
  }

  @override
  String pagesCount(int count) {
    return '$count페이지';
  }

  @override
  String get isFirstEpisode => '첫 화예요';

  @override
  String get isLatestEpisode => '최신 화예요';

  @override
  String get readFromFirst => '1화부터 보기';

  @override
  String get blockMenu => '차단…';

  @override
  String get block => '차단';

  @override
  String get unblock => '차단 해제';

  @override
  String blockThing(String what) {
    return '$what 차단';
  }

  @override
  String unblockThing(String what) {
    return '$what 차단 해제';
  }

  @override
  String get thisWork => '이 작품';

  @override
  String authorNamed(String name) {
    return '작가 $name';
  }

  @override
  String get blockNote => '차단하면 홈, 검색, 관련 작품에 더 이상 나오지 않아요';

  @override
  String get blockedToast => '차단했어요. 설정에서 해제할 수 있어요';

  @override
  String get unblocked => '차단을 해제했어요';

  @override
  String get blockManage => '차단 관리';

  @override
  String get blockManageNote =>
      '이 태그가 붙은 작품, 이 작가들의 작품, 따로 차단한 작품은 홈, 검색, 랭킹, 관련 작품에 나오지 않아요. 마이의 북마크와 열람 기록에는 영향이 없어요.';

  @override
  String get blockedTags => '태그';

  @override
  String get blockedAuthors => '작가';

  @override
  String get blockedWorks => '작품';

  @override
  String get blockAddTag => '태그 추가';

  @override
  String get blockTagHint => '태그 이름 (# 없이)';

  @override
  String get allHiddenBlocked => '이곳의 작품은 모두 설정에 따라 숨겨졌어요';

  @override
  String get publicOnes => '공개';

  @override
  String get privateOnes => '비공개';

  @override
  String get saveOriginal => '원본 저장';

  @override
  String get saveGif => 'GIF로 저장';

  @override
  String get saveThisPage => '이 장의 원본 저장';

  @override
  String savePagesOf(int count) {
    return '여러 장 저장 (총 $count장)';
  }

  @override
  String saveAllPages(int count) {
    return '$count장 모두 저장';
  }

  @override
  String saveSomePages(int count) {
    return '$count장 저장';
  }

  @override
  String get selectAll => '전체 선택';

  @override
  String get selectNone => '선택 해제';

  @override
  String get sharePicture => '이미지 공유';

  @override
  String get shareGif => 'GIF 공유';

  @override
  String get saveTo => '저장 위치';

  @override
  String get saving => '저장 중…';

  @override
  String savingProgress(int done, int total) {
    return '저장 중 $done/$total';
  }

  @override
  String get saveFailed => '저장하지 못했어요. 다시 시도해 주세요';

  @override
  String savedToPhotos(int count) {
    return '사진에 $count장을 저장했어요';
  }

  @override
  String savedToFolder(int count) {
    return '$count장을 저장했어요';
  }

  @override
  String savedBeforeCancel(int count) {
    return '중지했어요. $count장은 저장됐어요';
  }

  @override
  String savedSome(int saved, int failed) {
    return '$saved장 저장, $failed장 실패';
  }

  @override
  String get photosDenied => '사진 권한이 없어요. 시스템 설정에서 PixNote의 사진 추가를 허용해 주세요';

  @override
  String get noSpaceLeft => '저장 공간이 부족해요';

  @override
  String get makingGifPlain => 'GIF 만드는 중…';

  @override
  String makingGif(int percent) {
    return 'GIF 만드는 중 $percent%';
  }

  @override
  String get preparingShare => '이미지 준비 중…';

  @override
  String get shareFailed => '공유하지 못했어요. 다시 시도해 주세요';

  @override
  String get offlineNovels => '오프라인 소설';

  @override
  String get offlineSave => '오프라인 저장';

  @override
  String get offlineSaveSeries => '시리즈 전체 오프라인 저장';

  @override
  String get offlineStarted => '오프라인 저장을 시작했어요. 진행 상황은 설정 → 오프라인 소설에서 볼 수 있어요';

  @override
  String get offlineStop => '오프라인 저장 중지';

  @override
  String get offlineWaiting => '대기 중';

  @override
  String offlineProgress(int done, int total) {
    return '저장 중 $done/$total장';
  }

  @override
  String get offlineSaved => '오프라인 저장됨';

  @override
  String offlinePartly(int saved, int total) {
    return '$saved/$total장 저장됨';
  }

  @override
  String offlineDone(String title) {
    return '‘$title’ 오프라인 저장 완료';
  }

  @override
  String offlineSomeFailed(int count) {
    return '$count장을 저장하지 못했어요. 나중에 이어서 할 수 있어요';
  }

  @override
  String get offlineFailed => '오프라인 저장에 실패했어요. 다시 시도해 주세요';

  @override
  String get offlineUpdate => '새 장 확인하고 저장';

  @override
  String get offlineContinue => '이어서 저장';

  @override
  String get offlineRemove => '오프라인 데이터 삭제';

  @override
  String get offlineRemoved => '오프라인 데이터를 삭제했어요';

  @override
  String get offlineEmpty =>
      '오프라인으로 저장한 소설이 아직 없어요.\n소설을 길게 누르거나 시리즈·책 페이지에서 ‘오프라인 저장’을 선택하세요';

  @override
  String get offlineNote =>
      '본문, 삽화, 표지를 기기에 저장해요. 이미지 캐시 한도에 포함되지 않고, 네트워크 없이도 읽을 수 있어요.';

  @override
  String get backupAndRestore => '백업 및 복원';

  @override
  String get backUp => '백업 내보내기';

  @override
  String get restoreBackup => '백업에서 복원';

  @override
  String get backupNote =>
      '설정, 책, 단어 바꾸기, 읽은 위치, 차단 목록, 열람 기록, 검색 기록이 포함돼요. 로그인 정보와 오프라인 소설은 포함되지 않아요.';

  @override
  String get backupDone => '백업을 저장했어요';

  @override
  String get backupFailed => '백업을 내보내지 못했어요';

  @override
  String get backupInvalid => 'PixNote 백업 파일이 아니에요';

  @override
  String get backupTooNew => '더 새로운 버전의 백업이에요. 먼저 PixNote를 업데이트해 주세요';

  @override
  String get restoreConfirm =>
      '이 기기의 설정, 책, 읽은 위치, 기록을 백업 내용으로 바꿀까요? 되돌릴 수 없어요.';

  @override
  String get restore => '복원';

  @override
  String get restoreDone => '백업에서 복원했어요';

  @override
  String get restoreFailed => '백업을 복원하지 못했어요';

  @override
  String tagNamed(String name) {
    return '태그 $name';
  }
}
