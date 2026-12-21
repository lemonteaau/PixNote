import 'dart:io';
import 'dart:math' as math;
import 'dart:isolate';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../app/physics.dart';
import '../app/theme.dart';
import '../image/pixiv_image.dart';
import '../state/bookmarks.dart';
import '../state/history.dart';
import '../state/session.dart';
import '../state/settings.dart';
import '../update/apk_updater.dart';
import '../update/update_check.dart';
import '../update/update_sheet.dart';
import '../widgets/action_menu.dart';
import '../widgets/toast.dart';
import 'ui.dart';
import '../l10n/l10n.dart';

const appVersion = '0.5.3';

/// The image disk cache written by lib/image/pixiv_image.dart.
Future<Directory> _imageCacheDir() async =>
    Directory('${(await getApplicationCacheDirectory()).path}/images');

/// Bytes in the image cache, counted in a background isolate.
Future<int> imageCacheBytes() async {
  final path = (await _imageCacheDir()).path;
  return Isolate.run(() {
    final dir = Directory(path);
    if (!dir.existsSync()) return 0;
    var total = 0;
    for (final e in dir.listSync(followLinks: false)) {
      if (e is File) {
        try {
          total += e.lengthSync();
        } catch (_) {}
      }
    }
    return total;
  });
}

/// Deletes every file in the image cache (the folder stays, so the image
/// pipeline keeps writing to it). Images already on screen stay in memory.
Future<void> clearImageCache() async {
  final path = (await _imageCacheDir()).path;
  await Isolate.run(() {
    final dir = Directory(path);
    if (!dir.existsSync()) return;
    for (final e in dir.listSync(followLinks: false)) {
      try {
        e.deleteSync(recursive: true);
      } catch (_) {}
    }
  });
}

String formatBytes(int bytes) {
  if (bytes < 1024 * 1024) return '${(bytes / 1024).ceil()} KB';
  final mb = bytes / (1024 * 1024);
  if (mb < 1024) return '${mb.toStringAsFixed(mb < 10 ? 1 : 0)} MB';
  return '${(mb / 1024).toStringAsFixed(1)} GB';
}

/// `512 MB`, `1 GB`, `5 GB`.
String formatLimit(int mb) => mb < 1024 ? '$mb MB' : '${mb ~/ 1024} GB';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  int? _cacheBytes;
  bool _clearing = false;

  @override
  void initState() {
    super.initState();
    Session.instance.addListener(_changed);
    History.instance.items.addListener(_changed);
    Settings.instance.themeMode.addListener(_changed);
    Settings.instance.accent.addListener(_changed);
    Settings.instance.cacheLimitMB.addListener(_changed);
    Settings.instance.illustR18Badge.addListener(_changed);
    Settings.instance.novelR18Badge.addListener(_changed);
    Settings.instance.language.addListener(_changed);
    Settings.instance.playerInterval.addListener(_changed);
    Settings.instance.illustCardText.addListener(_changed);
    _measure();
  }

  @override
  void dispose() {
    Session.instance.removeListener(_changed);
    History.instance.items.removeListener(_changed);
    Settings.instance.themeMode.removeListener(_changed);
    Settings.instance.accent.removeListener(_changed);
    Settings.instance.cacheLimitMB.removeListener(_changed);
    Settings.instance.illustR18Badge.removeListener(_changed);
    Settings.instance.novelR18Badge.removeListener(_changed);
    Settings.instance.language.removeListener(_changed);
    Settings.instance.playerInterval.removeListener(_changed);
    Settings.instance.illustCardText.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _measure() async {
    try {
      final b = await imageCacheBytes();
      if (mounted) setState(() => _cacheBytes = b);
    } catch (_) {
      // No cache directory on this platform.
    }
  }

  Future<void> _clearCache() async {
    if (_clearing) return;
    setState(() => _clearing = true);
    try {
      await clearImageCache();
      ImageFetcher.instance.cleared();
      showToast(l10n.cacheCleared);
    } catch (_) {
      showToast(l10n.cacheClearFailed);
    }
    if (!mounted) return;
    setState(() => _clearing = false);
    await _measure();
  }

  String? _updateLabel(UpdateChecker u) {
    final apk = ApkUpdater.instance;
    if (apk.phase == ApkPhase.downloading) {
      final p = apk.progress;
      return p == null
          ? l10n.updateDownloadingPlain
          : l10n.updateDownloading((p * 100).floor());
    }
    if (apk.phase == ApkPhase.verifying) return l10n.updateVerifying;
    return _checkLabel(u);
  }

  String? _checkLabel(UpdateChecker u) => switch (u.status) {
    UpdateStatus.idle => null,
    UpdateStatus.checking => l10n.updateChecking,
    UpdateStatus.upToDate => l10n.updateUpToDate,
    UpdateStatus.available => l10n.updateAvailable(u.available!.version),
    UpdateStatus.failed => l10n.updateCheckFailed,
  };

  /// Always asks GitHub and always offers what it finds, skipped or not.
  Future<void> _checkUpdate() async {
    final u = UpdateChecker.instance;
    if (u.status == UpdateStatus.checking) return;
    try {
      final release = await u.check();
      if (!mounted) return;
      if (release == null) {
        showToast(l10n.updateLatestToast);
      } else {
        await showUpdateSheet(context, release);
      }
    } catch (_) {
      showToast(l10n.updateUnreachable);
    }
  }

  void _pickCacheLimit() {
    final current = Settings.instance.cacheLimitMB.value;
    showActionMenu(
      context,
      title: l10n.cacheLimitNote,
      items: [
        for (final mb in Settings.cacheLimitChoices)
          ActionItem(formatLimit(mb), () async {
            Settings.instance.cacheLimitMB.value = mb;
            // The trim runs in the background; measure once it is done.
            if (mb < current) {
              await Future<void>.delayed(const Duration(seconds: 1));
              await _measure();
            }
          }, icon: mb == current ? Icons.check_rounded : null),
      ],
    );
  }

  void _pickPlayerInterval() {
    final current = Settings.instance.playerInterval.value;
    showActionMenu(
      context,
      title: l10n.playerInterval,
      items: [
        for (final s in Settings.playerIntervalChoices)
          ActionItem(
            l10n.seconds(s),
            () => Settings.instance.playerInterval.value = s,
            icon: s == current ? Icons.check_rounded : null,
          ),
      ],
    );
  }

  void _clearHistory() {
    final n = History.instance.items.value.length;
    if (n == 0) {
      showToast(l10n.noHistory);
      return;
    }
    showActionMenu(
      context,
      title: l10n.clearHistoryConfirm(n),
      items: [
        ActionItem(l10n.clearHistory, () {
          History.instance.clear();
          showToast(l10n.historyCleared);
        }, destructive: true),
      ],
    );
  }

  void _pickLanguage() {
    final current = Settings.instance.language.value;
    showActionMenu(
      context,
      items: [
        for (final lang in AppLanguage.values)
          ActionItem(
            lang.nativeName ?? l10n.languageSystem,
            () => Settings.instance.language.value = lang,
            icon: lang == current ? Icons.check_rounded : null,
            fontFallback: switch (lang.locale) {
              final l? => cjkFallbackFor(l),
              null => null,
            },
          ),
      ],
    );
  }

  Future<void> _customAccent() async {
    final c = await showCupertinoDialog<Color>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _HexDialog(initial: Settings.instance.accent.value),
    );
    if (c != null) Settings.instance.accent.value = c;
  }

  void _signOut() {
    showActionMenu(
      context,
      title: l10n.logoutNote,
      items: [
        ActionItem(l10n.logout, () async {
          final nav = Navigator.of(context);
          await Session.instance.signOut();
          Toggles.instance.clear();
          if (mounted) nav.pop();
        }, destructive: true),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final account = Session.instance.account;
    final historyCount = History.instance.items.value.length;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyleFor(context),
      child: Scaffold(
        backgroundColor: Palette.feed(context),
        body: Column(
          children: [
            PageBar(title: l10n.settings),
            Expanded(
              child: ListView(
                physics: pixAlwaysScroll,
                padding: EdgeInsets.fromLTRB(0, 8, 0, bottom + 24),
                children: [
                  _Group(
                    title: l10n.appearance,
                    children: [
                      _Row(
                        label: l10n.theme,
                        trailing: _ThemePicker(
                          value: Settings.instance.themeMode.value,
                          onChanged: (m) =>
                              Settings.instance.themeMode.value = m,
                        ),
                      ),
                      _AccentPicker(
                        value: Settings.instance.accent.value,
                        onChanged: (c) => Settings.instance.accent.value = c,
                        onCustom: _customAccent,
                      ),
                      _Row(
                        label: l10n.language,
                        value:
                            Settings.instance.language.value.nativeName ??
                            l10n.languageSystem,
                        onTap: _pickLanguage,
                      ),
                      _Row(
                        label: l10n.hideBarsOnScroll,
                        chevron: false,
                        onTap: () => Settings.instance.hideBarsOnScroll.value =
                            !Settings.instance.hideBarsOnScroll.value,
                        trailing: ValueListenableBuilder<bool>(
                          valueListenable: Settings.instance.hideBarsOnScroll,
                          builder: (context, on, _) => CupertinoSwitch(
                            value: on,
                            activeTrackColor: Palette.accent,
                            onChanged: (v) =>
                                Settings.instance.hideBarsOnScroll.value = v,
                          ),
                        ),
                      ),
                    ],
                  ),
                  _Group(
                    title: l10n.browsing,
                    footer: '${l10n.hideAiNote}\n${l10n.hideUnavailableNote}',
                    children: [
                      _Row(
                        label: l10n.hideAi,
                        chevron: false,
                        onTap: () => Settings.instance.hideAi.value =
                            !Settings.instance.hideAi.value,
                        trailing: ValueListenableBuilder<bool>(
                          valueListenable: Settings.instance.hideAi,
                          builder: (context, on, _) => CupertinoSwitch(
                            value: on,
                            activeTrackColor: Palette.accent,
                            onChanged: (v) =>
                                Settings.instance.hideAi.value = v,
                          ),
                        ),
                      ),
                      _Row(
                        label: l10n.hideUnavailable,
                        chevron: false,
                        onTap: () => Settings.instance.hideUnavailable.value =
                            !Settings.instance.hideUnavailable.value,
                        trailing: ValueListenableBuilder<bool>(
                          valueListenable: Settings.instance.hideUnavailable,
                          builder: (context, on, _) => CupertinoSwitch(
                            value: on,
                            activeTrackColor: Palette.accent,
                            onChanged: (v) =>
                                Settings.instance.hideUnavailable.value = v,
                          ),
                        ),
                      ),
                    ],
                  ),
                  _Group(
                    title: l10n.playback,
                    footer: l10n.playbackNote,
                    children: [
                      _Row(
                        label: l10n.playerInterval,
                        value: l10n.seconds(
                          Settings.instance.playerInterval.value,
                        ),
                        onTap: _pickPlayerInterval,
                      ),
                      _Row(
                        label: l10n.playerWaitForLoad,
                        chevron: false,
                        onTap: () => Settings.instance.playerWaitForLoad.value =
                            !Settings.instance.playerWaitForLoad.value,
                        trailing: ValueListenableBuilder<bool>(
                          valueListenable: Settings.instance.playerWaitForLoad,
                          builder: (context, on, _) => CupertinoSwitch(
                            value: on,
                            activeTrackColor: Palette.accent,
                            onChanged: (v) =>
                                Settings.instance.playerWaitForLoad.value = v,
                          ),
                        ),
                      ),
                    ],
                  ),
                  _Group(
                    title: l10n.illustCards,
                    footer: l10n.illustCardsNote,
                    children: [
                      _Row(
                        label: l10n.cardText,
                        trailing: _CardTextPicker(
                          value: Settings.instance.illustCardText.value,
                          onChanged: (c) =>
                              Settings.instance.illustCardText.value = c,
                        ),
                      ),
                    ],
                  ),
                  _Group(
                    title: l10n.ratingBadges,
                    footer: l10n.ratingBadgesNote,
                    children: [
                      _Row(
                        label: l10n.illusts,
                        trailing: _BadgePicker(
                          value: Settings.instance.illustR18Badge.value,
                          onChanged: (b) =>
                              Settings.instance.illustR18Badge.value = b,
                        ),
                      ),
                      _Row(
                        label: l10n.novels,
                        trailing: _BadgePicker(
                          value: Settings.instance.novelR18Badge.value,
                          onChanged: (b) =>
                              Settings.instance.novelR18Badge.value = b,
                        ),
                      ),
                    ],
                  ),
                  _Group(
                    title: l10n.network,
                    footer: l10n.directNote,
                    children: [
                      _Row(
                        label: l10n.directConnect,
                        chevron: false,
                        onTap: () => Settings.instance.directConnect.value =
                            !Settings.instance.directConnect.value,
                        trailing: ValueListenableBuilder<bool>(
                          valueListenable: Settings.instance.directConnect,
                          builder: (context, on, _) => CupertinoSwitch(
                            value: on,
                            activeTrackColor: Palette.accent,
                            onChanged: (v) =>
                                Settings.instance.directConnect.value = v,
                          ),
                        ),
                      ),
                    ],
                  ),
                  _Group(
                    title: l10n.storage,
                    children: [
                      _Row(
                        label: l10n.clearImageCache,
                        value: _clearing
                            ? l10n.clearing
                            : (_cacheBytes == null
                                  ? null
                                  : formatBytes(_cacheBytes!)),
                        onTap: _clearCache,
                      ),
                      _Row(
                        label: l10n.cacheLimit,
                        value: formatLimit(
                          Settings.instance.cacheLimitMB.value,
                        ),
                        onTap: _pickCacheLimit,
                      ),
                      _Row(
                        label: l10n.clearHistory,
                        value: historyCount == 0
                            ? l10n.none
                            : l10n.itemsCount(historyCount),
                        onTap: _clearHistory,
                      ),
                    ],
                  ),
                  if (account != null)
                    _Group(
                      title: l10n.account,
                      children: [
                        _Row(
                          label: account.name.isEmpty
                              ? l10n.pixivAccount
                              : account.name,
                          value: account.account.isEmpty
                              ? null
                              : '@${account.account}',
                        ),
                        _Row(
                          label: l10n.logout,
                          labelColor: const Color(0xFFE5484D),
                          onTap: _signOut,
                          chevron: false,
                        ),
                      ],
                    ),
                  _Group(
                    title: l10n.about,
                    children: [
                      _Row(
                        label: 'PixNote',
                        value: l10n.versionLabel(appVersion),
                      ),
                      _Row(label: l10n.unofficialClient, labelLevel: 2),
                      ListenableBuilder(
                        listenable: Listenable.merge([
                          UpdateChecker.instance,
                          ApkUpdater.instance,
                        ]),
                        builder: (context, _) => _Row(
                          label: l10n.checkForUpdates,
                          value: _updateLabel(UpdateChecker.instance),
                          onTap: _checkUpdate,
                        ),
                      ),
                      _Row(
                        label: l10n.autoCheckUpdates,
                        chevron: false,
                        onTap: () => Settings.instance.autoCheckUpdates.value =
                            !Settings.instance.autoCheckUpdates.value,
                        trailing: ValueListenableBuilder<bool>(
                          valueListenable: Settings.instance.autoCheckUpdates,
                          builder: (context, on, _) => CupertinoSwitch(
                            value: on,
                            activeTrackColor: Palette.accent,
                            onChanged: (v) =>
                                Settings.instance.autoCheckUpdates.value = v,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rounded white group with a small grey title above it.
class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children, this.footer});
  final String title;
  final List<Widget> children;

  /// Small grey note under the group.
  final String? footer;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Sizes.pageMargin,
            12,
            Sizes.pageMargin,
            4,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 6),
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    color: Palette.text(context, 2),
                  ),
                ),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(Sizes.radius),
                child: ColoredBox(
                  color: Palette.card(context),
                  child: Column(
                    children: [
                      for (var i = 0; i < children.length; i++) ...[
                        if (i > 0)
                          Padding(
                            padding: const EdgeInsets.only(left: 16),
                            child: Container(
                              height: 0.5,
                              color: Palette.divider(context),
                            ),
                          ),
                        children[i],
                      ],
                    ],
                  ),
                ),
              ),
              if (footer != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text(
                    footer!,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: Palette.text(context, 2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    this.value,
    this.trailing,
    this.onTap,
    this.labelColor,
    this.labelLevel = 0,
    this.chevron = true,
  });

  final String label;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? labelColor;
  final int labelLevel;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    return PressableRow(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  color: labelColor ?? Palette.text(context, labelLevel),
                ),
              ),
            ),
            if (value != null)
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Text(
                  value!,
                  style: TextStyle(
                    fontSize: 14,
                    color: Palette.text(context, 2),
                    fontFeatures: tabular,
                  ),
                ),
              ),
            ?trailing,
            if (onTap != null && chevron)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 14,
                  color: Palette.text(context, 3),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ThemePicker extends StatelessWidget {
  const _ThemePicker({required this.value, required this.onChanged});
  final ThemeMode value;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    TextStyle style() =>
        TextStyle(fontSize: 13, color: Palette.text(context, 0));
    return CupertinoSlidingSegmentedControl<ThemeMode>(
      groupValue: value,
      onValueChanged: (m) {
        if (m != null) onChanged(m);
      },
      children: {
        ThemeMode.system: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(l10n.followSystem, style: style()),
        ),
        ThemeMode.light: Text(l10n.themeLight, style: style()),
        ThemeMode.dark: Text(l10n.themeDark, style: style()),
      },
    );
  }
}

class _BadgePicker extends StatelessWidget {
  const _BadgePicker({required this.value, required this.onChanged});
  final R18Badge value;
  final ValueChanged<R18Badge> onChanged;

  @override
  Widget build(BuildContext context) {
    TextStyle style() =>
        TextStyle(fontSize: 13, color: Palette.text(context, 0));
    // Proportional, so a long middle label (R-18G only, R-18Gのみ) doesn't
    // widen every segment and push the row's label out.
    return CupertinoSlidingSegmentedControl<R18Badge>(
      proportionalWidth: true,
      groupValue: value,
      onValueChanged: (b) {
        if (b != null) onChanged(b);
      },
      children: {
        R18Badge.all: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(l10n.badgeAll, style: style()),
        ),
        R18Badge.r18gOnly: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(l10n.badgeR18gOnly, style: style()),
        ),
        R18Badge.none: Text(l10n.badgeNone, style: style()),
      },
    );
  }
}

class _CardTextPicker extends StatelessWidget {
  const _CardTextPicker({required this.value, required this.onChanged});
  final CardText value;
  final ValueChanged<CardText> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget label(String t) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Text(
        t,
        style: TextStyle(fontSize: 13, color: Palette.text(context, 0)),
      ),
    );
    return CupertinoSlidingSegmentedControl<CardText>(
      proportionalWidth: true,
      groupValue: value,
      onValueChanged: (c) {
        if (c != null) onChanged(c);
      },
      children: {
        CardText.all: label(l10n.cardTextAll),
        CardText.noTitle: label(l10n.cardTextNoTitle),
        CardText.none: label(l10n.cardTextNone),
      },
    );
  }
}

/// Accent presets for Settings → 外观 → 主题色; the first is the default.
/// Saturated enough for the accent's jobs (hearts, dots, the tab underline,
/// white text on the 关注 pill) on white and on the dark background.
List<(String, Color)> get accentPresets => [
  (l10n.accentOrange, Settings.defaultAccent),
  (l10n.accentCoral, const Color(0xFFFF5A47)),
  (l10n.accentPink, const Color(0xFFFF5C8D)),
  (l10n.accentPurple, const Color(0xFF8B5CF6)),
  (l10n.accentBlue, const Color(0xFF2D8CFF)),
  (l10n.accentTeal, const Color(0xFF13B5A5)),
  (l10n.accentGreen, const Color(0xFF2EB86B)),
];

bool _sameColor(Color a, Color b) => a.toARGB32() == b.toARGB32();

/// 主题色: the presets as swatches, then 自定义 (a hex value).
class _AccentPicker extends StatelessWidget {
  const _AccentPicker({
    required this.value,
    required this.onChanged,
    required this.onCustom,
  });
  final Color value;
  final ValueChanged<Color> onChanged;
  final VoidCallback onCustom;

  @override
  Widget build(BuildContext context) {
    final preset = accentPresets.any((p) => _sameColor(p.$2, value));
    final swatches = [
      for (final (name, c) in accentPresets)
        _Swatch(
          label: name,
          color: c,
          selected: _sameColor(c, value),
          onTap: () => onChanged(c),
        ),
      _Swatch(
        label: l10n.custom,
        color: preset ? null : value,
        selected: !preset,
        onTap: onCustom,
      ),
    ];
    // The group's 16 pt inset less the dots' own margin, so the first dot
    // lines up with the label.
    const inset = 16 - _Swatch.margin;
    return Padding(
      padding: const EdgeInsets.fromLTRB(inset, 15, inset, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: _Swatch.margin),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.accentColor,
                    style: TextStyle(
                      fontSize: 15,
                      color: Palette.text(context, 0),
                    ),
                  ),
                ),
                Text(
                  '#${Settings.hexOf(value)}',
                  style: TextStyle(
                    fontSize: 14,
                    color: Palette.text(context, 2),
                    fontFeatures: tabular,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // One row across the group on a phone; on a wide window the gaps
          // stop growing at 16 and the row sits on the left.
          LayoutBuilder(
            builder: (context, box) {
              final n = swatches.length;
              final spare = box.maxWidth - n * _Swatch.cell;
              // A Row when they fit: a Wrap would break the line on a
              // rounding error when the gaps fill the width exactly.
              if (spare < 0) {
                return Wrap(runSpacing: 6, children: swatches);
              }
              final gap = math.min(spare / (n - 1), 16.0);
              return Row(
                children: [
                  for (var k = 0; k < n; k++) ...[
                    if (k > 0) SizedBox(width: gap),
                    swatches[k],
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// A 30 pt colour dot in a 40 pt cell. Selected: a ring at the cell's edge
/// and a tick. [color] null is the 自定义 dot before a custom colour is
/// chosen: a colour wheel with a plus.
class _Swatch extends StatefulWidget {
  static const cell = 40.0;
  static const margin = 5.0;

  const _Swatch({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final Color? color;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_Swatch> createState() => _SwatchState();
}

class _SwatchState extends State<_Swatch> {
  bool _down = false;

  void _press(bool v) {
    if (v != _down) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.color;
    final fill = BoxDecoration(
      shape: BoxShape.circle,
      color: c,
      gradient: c == null
          ? const SweepGradient(
              colors: [
                Color(0xFFFF5A47),
                Color(0xFFFF8E00),
                Color(0xFFF5C400),
                Color(0xFF2EB86B),
                Color(0xFF13B5A5),
                Color(0xFF2D8CFF),
                Color(0xFF8B5CF6),
                Color(0xFFFF5C8D),
                Color(0xFFFF5A47),
              ],
            )
          : null,
    );
    final onFill = c == null || c.computeLuminance() <= 0.6
        ? Colors.white
        : const Color(0xE6000000);
    final IconData? icon = widget.selected
        ? Icons.check_rounded
        : (c == null ? Icons.add_rounded : null);
    Widget dot = Container(
      decoration: fill,
      alignment: Alignment.center,
      child: icon == null ? null : Icon(icon, size: 18, color: onFill),
    );
    if (widget.selected) {
      dot = Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: c ?? Palette.text(context, 2), width: 2),
        ),
        child: dot,
      );
    } else {
      dot = Padding(padding: const EdgeInsets.all(_Swatch.margin), child: dot);
    }
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _press(true),
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.88 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: SizedBox.square(dimension: _Swatch.cell, child: dot),
        ),
      ),
    );
  }
}

/// 自定义主题色: a hex field with a live preview.
class _HexDialog extends StatefulWidget {
  const _HexDialog({required this.initial});
  final Color initial;

  @override
  State<_HexDialog> createState() => _HexDialogState();
}

class _HexDialogState extends State<_HexDialog> {
  late final _text = TextEditingController(
    text: Settings.hexOf(widget.initial),
  );

  Color? get _color => Settings.parseHex(_text.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    final c = _color;
    if (c != null) Navigator.of(context).pop(c);
  }

  @override
  Widget build(BuildContext context) {
    final c = _color;
    final hint = c == null
        ? l10n.hexHint
        : (c.computeLuminance() > 0.75 ? l10n.colorTooLight : ' ');
    return CupertinoAlertDialog(
      title: Text(l10n.customAccent),
      content: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: c ?? Colors.transparent,
                    border: Border.all(
                      color: Palette.text(context, 3),
                      width: c == null ? 1 : 0,
                      style: c == null ? BorderStyle.solid : BorderStyle.none,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CupertinoTextField(
                    controller: _text,
                    autofocus: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    textCapitalization: TextCapitalization.characters,
                    keyboardType: TextInputType.visiblePassword,
                    prefix: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        '#',
                        style: TextStyle(
                          fontSize: 16,
                          color: Palette.text(context, 2),
                        ),
                      ),
                    ),
                    placeholder: 'FF8E00',
                    style: TextStyle(
                      fontSize: 16,
                      color: Palette.text(context, 0),
                      fontFeatures: tabular,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F]')),
                      TextInputFormatter.withFunction(
                        (_, v) => v.copyWith(text: v.text.toUpperCase()),
                      ),
                      LengthLimitingTextInputFormatter(6),
                    ],
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _done(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              hint,
              style: TextStyle(fontSize: 12, color: Palette.text(context, 2)),
            ),
          ],
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: c == null ? null : _done,
          child: Text(l10n.ok),
        ),
      ],
    );
  }
}
