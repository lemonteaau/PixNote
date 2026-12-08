/// Display helpers shared by cards and pages.
library;

/// 9 999 → "9999", 12 345 → "1.2万", 1 234 567 → "123万".
String compactCount(int? n) {
  if (n == null) return '';
  if (n < 10000) return '$n';
  final w = n / 10000;
  final s = w >= 100 ? w.toStringAsFixed(0) : w.toStringAsFixed(1);
  return '${s.endsWith('.0') ? s.substring(0, s.length - 2) : s}万';
}

/// Character counts the way Chinese readers expect: "8,421 字", "1.2 万字".
String wordCount(int n) {
  if (n < 10000) return '$n 字';
  final w = (n / 10000).toStringAsFixed(1);
  return '${w.endsWith('.0') ? w.substring(0, w.length - 2) : w} 万字';
}

String readingMinutes(int minutes) =>
    minutes < 1 ? '不到 1 分钟' : (minutes >= 60 ? '约 ${(minutes / 60).toStringAsFixed(minutes % 60 == 0 ? 0 : 1)} 小时' : '约 $minutes 分钟');

String shortDate(DateTime d) {
  final now = DateTime.now();
  final diff = now.difference(d);
  if (diff.inMinutes < 1) return '刚刚';
  if (diff.inHours < 1) return '${diff.inMinutes} 分钟前';
  if (diff.inDays < 1) return '${diff.inHours} 小时前';
  if (diff.inDays < 7) return '${diff.inDays} 天前';
  String two(int v) => v.toString().padLeft(2, '0');
  if (d.year == now.year) return '${two(d.month)}-${two(d.day)}';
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
