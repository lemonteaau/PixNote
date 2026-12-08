/// Display helpers shared by cards and pages.
library;

import '../l10n/l10n.dart';

/// One decimal, without a trailing ".0": 1.0 → "1", 1.25 → "1.3".
String _oneDecimal(double v) {
  final s = v.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

/// The ten-thousand unit Chinese, Japanese and Korean count in.
String get _wan => L10n.isKorean ? '만' : (L10n.isTraditional ? '萬' : '万');

/// 999 → "999", 1 234 → "1.2K", 12 345 → "12.3K", 1 234 567 → "1.2M".
String _englishCompact(int n) {
  if (n < 1000) return '$n';
  if (n < 1000000) {
    final k = n / 1000;
    return '${k >= 100 ? k.toStringAsFixed(0) : _oneDecimal(k)}K';
  }
  final m = n / 1000000;
  return '${m >= 100 ? m.toStringAsFixed(0) : _oneDecimal(m)}M';
}

/// 9 999 → "9999", 12 345 → "1.2万", 1 234 567 → "123万" (만 in Korean,
/// 萬 in Traditional Chinese); English: "12.3K", "1.2M".
String compactCount(int? n) {
  if (n == null) return '';
  if (L10n.isEnglish) return _englishCompact(n);
  if (n < 10000) return '$n';
  final w = n / 10000;
  return '${w >= 100 ? w.toStringAsFixed(0) : _oneDecimal(w)}$_wan';
}

/// Character counts the way pixiv shows them: "8421 字", "1.2 万字",
/// "8421文字", "12.3K chars".
String wordCount(int n) {
  if (L10n.isEnglish) return l10n.charCount(_englishCompact(n));
  if (n < 10000) return l10n.charCount('$n');
  return l10n.charCountTenThousand(_oneDecimal(n / 10000));
}

String readingMinutes(int minutes) {
  if (minutes < 1) return l10n.lessThanMinute;
  if (minutes < 60) return l10n.aboutMinutes(minutes);
  return l10n.aboutHours(
    (minutes / 60).toStringAsFixed(minutes % 60 == 0 ? 0 : 1),
  );
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String shortDate(DateTime d) {
  final now = DateTime.now();
  final diff = now.difference(d);
  if (diff.inMinutes < 1) return l10n.justNow;
  if (diff.inHours < 1) return l10n.minutesAgo(diff.inMinutes);
  if (diff.inDays < 1) return l10n.hoursAgo(diff.inHours);
  if (diff.inDays < 7) return l10n.daysAgo(diff.inDays);
  final thisYear = d.year == now.year;
  if (L10n.isEnglish) {
    final md = '${_months[d.month - 1]} ${d.day}';
    return thisYear ? md : '$md, ${d.year}';
  }
  if (L10n.isJapanese) {
    final md = '${d.month}月${d.day}日';
    return thisYear ? md : '${d.year}年$md';
  }
  if (L10n.isKorean) {
    final md = '${d.month}월 ${d.day}일';
    return thisYear ? md : '${d.year}년 $md';
  }
  String two(int v) => v.toString().padLeft(2, '0');
  if (thisYear) return '${two(d.month)}-${two(d.day)}';
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

final _br = RegExp(r'<br\s*/?>', caseSensitive: false);
final _tag = RegExp(r'<[^>]+>');

/// Pixiv captions are HTML: keep line breaks, drop tags, unescape entities.
String plainText(String html) {
  if (html.isEmpty) return html;
  return html
      .replaceAll(_br, '\n')
      .replaceAll(_tag, '')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&#039;', "'")
      .replaceAll('&nbsp;', ' ')
      .trim();
}

/// A calendar date with the year, for release dates: 2026-12-09 in Chinese.
String fullDate(DateTime d) {
  if (L10n.isEnglish) return '${_months[d.month - 1]} ${d.day}, ${d.year}';
  if (L10n.isJapanese) return '${d.year}年${d.month}月${d.day}日';
  if (L10n.isKorean) return '${d.year}년 ${d.month}월 ${d.day}일';
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}
