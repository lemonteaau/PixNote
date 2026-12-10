import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/theme.dart';
import '../l10n/l10n.dart';
import '../me/settings_page.dart' show appVersion;
import '../me/ui.dart';
import '../widgets/format.dart';
import '../widgets/sheet.dart';
import '../widgets/toast.dart';
import 'apk_updater.dart';
import 'update_check.dart';

/// "发现新版本": what is new in [release], with download, skip and later.
///
/// On Android the APK downloads inside the app, with its progress on the
/// button, and the installer opens when it is checked.
Future<void> showUpdateSheet(BuildContext context, Release release) {
  return showPixSheet<void>(
    context,
    heightFactor: 0.62,
    builder: (context, scroll) =>
        UpdateSheetBody(release: release, scroll: scroll),
  );
}

@visibleForTesting
class UpdateSheetBody extends StatelessWidget {
  const UpdateSheetBody({super.key, required this.release, this.scroll});
  final Release release;
  final ScrollController? scroll;

  /// The APK, when this platform downloads it in the app.
  ReleaseAsset? get _apk => defaultTargetPlatform == TargetPlatform.android
      ? release.assetFor(TargetPlatform.android)
      : null;

  Future<void> _download(BuildContext context) async {
    final apk = _apk;
    if (apk != null) {
      await ApkUpdater.instance.start(release, apk);
      return;
    }
    await _openInBrowser(context);
  }

  Future<void> _openInBrowser(BuildContext context) async {
    final file = release.downloadFor(defaultTargetPlatform);
    Navigator.of(context).pop();
    final ok = await launchUrl(
      Uri.parse(file ?? release.pageUrl),
      mode: LaunchMode.externalApplication,
    ).catchError((Object _) => false);
    if (!ok) showToast(l10n.cantOpenBrowser);
  }

  Future<void> _skip(BuildContext context) async {
    Navigator.of(context).pop();
    await UpdateChecker.instance.skip(release);
    showToast(l10n.updateSkipped(release.version));
  }

  @override
  Widget build(BuildContext context) {
    final date = release.publishedAt;
    final sub = [
      l10n.currentVersion(appVersion),
      if (date != null) l10n.releasedOn(fullDate(date)),
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            children: [
              Text(
                l10n.newVersionFound,
                style: TextStyle(fontSize: 13, color: Palette.accent),
              ),
              const SizedBox(height: 4),
              Text(
                'PixNote ${release.version}',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: Palette.text(context, 0),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                sub,
                style: TextStyle(fontSize: 13, color: Palette.text(context, 2)),
              ),
              const SizedBox(height: 16),
              ...releaseNoteBlocks(release.notes).map((b) => _Block(b)),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            8 + MediaQuery.paddingOf(context).bottom,
          ),
          child: ListenableBuilder(
            listenable: ApkUpdater.instance,
            builder: (context, _) => _buttons(context),
          ),
        ),
      ],
    );
  }
}

extension on UpdateSheetBody {
  Widget _buttons(BuildContext context) {
    final direct = release.downloadFor(defaultTargetPlatform) != null;
    final inApp = _apk != null;
    final apk = ApkUpdater.instance;
    final phase = inApp ? apk.phaseFor(release) : ApkPhase.idle;
    final busy = phase == ApkPhase.downloading || phase == ApkPhase.verifying;

    final String label;
    switch (phase) {
      case ApkPhase.downloading:
        final p = apk.progress;
        label = p == null
            ? l10n.updateDownloadingPlain
            : l10n.updateDownloading((p * 100).floor());
      case ApkPhase.verifying:
        label = l10n.updateVerifying;
      case ApkPhase.ready:
        label = l10n.installUpdate;
      case ApkPhase.failed:
        label = l10n.retryDownload;
      case ApkPhase.idle:
        label = direct ? l10n.downloadUpdate : l10n.downloadOnGitHub;
    }

    final later = Expanded(
      child: _TextButton(
        label: l10n.updateLater,
        onTap: () => Navigator.of(context).pop(),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PrimaryButton(
          label: label,
          progress: phase == ApkPhase.downloading
              ? apk.progress
              : (phase == ApkPhase.verifying ? 1 : null),
          onTap: busy ? null : () => _download(context),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: switch (phase) {
                ApkPhase.downloading || ApkPhase.verifying => _TextButton(
                  label: l10n.cancelDownload,
                  onTap: apk.cancel,
                ),
                ApkPhase.failed => _TextButton(
                  label: l10n.downloadOnGitHub,
                  onTap: () => _openInBrowser(context),
                ),
                _ => _TextButton(
                  label: l10n.skipThisVersion,
                  onTap: () => _skip(context),
                ),
              },
            ),
            later,
          ],
        ),
      ],
    );
  }
}

/// One piece of the release notes.
@immutable
class NoteBlock {
  const NoteBlock(this.kind, this.text);
  final NoteKind kind;

  /// Inline Markdown already reduced to `**bold**` runs.
  final String text;

  @override
  bool operator ==(Object other) =>
      other is NoteBlock && other.kind == kind && other.text == text;

  @override
  int get hashCode => Object.hash(kind, text);

  @override
  String toString() => '${kind.name}: $text';
}

enum NoteKind { heading, bullet, paragraph }

/// The release body as headings, bullets and paragraphs. Stops at the
/// download section (the sheet has its own button) and drops tables.
List<NoteBlock> releaseNoteBlocks(String markdown) {
  final out = <NoteBlock>[];
  for (final raw in markdown.replaceAll('\r\n', '\n').split('\n')) {
    final line = raw.trim();
    if (line.isEmpty || line.startsWith('|')) continue;
    final heading = RegExp(r'^#{1,6}\s+(.*)$').firstMatch(line);
    if (heading != null) {
      final text = _inline(heading.group(1)!);
      if (text.contains('下载') || text.toLowerCase().contains('download')) {
        break;
      }
      out.add(NoteBlock(NoteKind.heading, text));
      continue;
    }
    final bullet = RegExp(r'^[-*+]\s+(.*)$').firstMatch(line);
    if (bullet != null) {
      out.add(NoteBlock(NoteKind.bullet, _inline(bullet.group(1)!)));
      continue;
    }
    out.add(NoteBlock(NoteKind.paragraph, _inline(line)));
  }
  return out;
}

/// Links keep their text, code loses its backticks; `**bold**` stays.
String _inline(String s) => s
    .replaceAllMapped(RegExp(r'!?\[([^\]]*)\]\([^)]*\)'), (m) => m.group(1)!)
    .replaceAll('`', '')
    .replaceAllMapped(RegExp(r'__(.+?)__'), (m) => '**${m.group(1)}**');

class _Block extends StatelessWidget {
  const _Block(this.block);
  final NoteBlock block;

  List<TextSpan> _spans(String text, TextStyle bold) {
    final spans = <TextSpan>[];
    final parts = text.split('**');
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isEmpty) continue;
      spans.add(TextSpan(text: parts[i], style: i.isOdd ? bold : null));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final body = TextStyle(
      fontSize: 14,
      height: 1.5,
      color: Palette.text(context, 1),
    );
    final bold = TextStyle(
      fontWeight: FontWeight.w600,
      color: Palette.text(context, 0),
    );
    switch (block.kind) {
      case NoteKind.heading:
        return Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 6),
          child: Text(
            block.text.replaceAll('**', ''),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Palette.text(context, 0),
            ),
          ),
        );
      case NoteKind.bullet:
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 14,
                child: Text(
                  '·',
                  style: body.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Expanded(
                child: Text.rich(
                  TextSpan(style: body, children: _spans(block.text, bold)),
                ),
              ),
            ],
          ),
        );
      case NoteKind.paragraph:
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text.rich(
            TextSpan(style: body, children: _spans(block.text, bold)),
          ),
        );
    }
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.onTap,
    this.progress,
  });
  final String label;

  /// Null while the button does nothing (a download is under way).
  final VoidCallback? onTap;

  /// 0–1: the download fills the button from the left, over a lighter
  /// track. Null for a plain button.
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final text = Center(
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: Colors.white,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    );
    final p = progress;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: p == null
          ? ColoredBox(
              color: Palette.accent,
              child: PressableRow(onTap: onTap, height: 44, child: text),
            )
          : SizedBox(
              height: 44,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: Palette.accent.withValues(alpha: 0.45)),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: AnimatedFractionallySizedBox(
                      duration: const Duration(milliseconds: 200),
                      widthFactor: p,
                      heightFactor: 1,
                      child: ColoredBox(color: Palette.accent),
                    ),
                  ),
                  text,
                ],
              ),
            ),
    );
  }
}

class _TextButton extends StatelessWidget {
  const _TextButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: PressableRow(
        onTap: onTap,
        height: 40,
        child: Center(
          child: Text(
            label,
            style: TextStyle(fontSize: 14, color: Palette.text(context, 2)),
          ),
        ),
      ),
    );
  }
}
