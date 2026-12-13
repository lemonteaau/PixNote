import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'reader_settings.dart';
import 'sheet.dart';
import '../l10n/l10n.dart';

/// Name of a [ReaderPrefs.weights] entry, e.g. 常规 for 400.
String weightLabel(int w) => switch (w) {
  <= 300 => l10n.weightLight,
  400 => l10n.weightRegular,
  500 => l10n.weightMedium,
  600 => l10n.weightSemibold,
  _ => l10n.weightBold,
};

/// Reading settings (§12): font size, line height, font weight, background, furigana,
/// auto-scroll and how long it waits before the next chapter. Changes apply
/// to the page behind at once and are saved.
Future<void> showReaderSettings(
  BuildContext context, {
  required bool autoScrolling,
  required VoidCallback onToggleAuto,
  VoidCallback? onReplace,
  int replaceCount = 0,
}) {
  return showReaderSheet<void>(
    context,
    builder: (_) => _SettingsPanel(
      autoScrolling: autoScrolling,
      onToggleAuto: onToggleAuto,
      onReplace: onReplace,
      replaceCount: replaceCount,
    ),
  );
}

class _SettingsPanel extends StatelessWidget {
  const _SettingsPanel({
    required this.autoScrolling,
    required this.onToggleAuto,
    this.onReplace,
    this.replaceCount = 0,
  });
  final bool autoScrolling;
  final VoidCallback onToggleAuto;

  /// Opens 替换词 (lib/novel/replace_page.dart) once the sheet is closed.
  final VoidCallback? onReplace;
  final int replaceCount;

  @override
  Widget build(BuildContext context) {
    final settings = ReaderSettings.instance;
    final app = Theme.of(context).brightness;
    return ValueListenableBuilder<ReaderPrefs>(
      valueListenable: settings.prefs,
      builder: (context, prefs, _) {
        final p = ReaderPalette.of(prefs.bg, app);
        void set(ReaderPrefs next) => settings.update(next);
        // Scrolls when the rows don't fit (a phone held sideways).
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Row(
                label: l10n.fontSize,
                palette: p,
                child: _Stepper(
                  palette: p,
                  value: prefs.fontSize.round().toString(),
                  onMinus: prefs.fontSize > ReaderPrefs.minFont
                      ? () => set(prefs.copyWith(fontSize: prefs.fontSize - 1))
                      : null,
                  onPlus: prefs.fontSize < ReaderPrefs.maxFont
                      ? () => set(prefs.copyWith(fontSize: prefs.fontSize + 1))
                      : null,
                ),
              ),
              _Row(
                label: l10n.lineSpacing,
                palette: p,
                child: _Stepper(
                  palette: p,
                  value: prefs.lineHeight.toStringAsFixed(1),
                  onMinus: prefs.lineHeight > ReaderPrefs.minLine + 0.01
                      ? () => set(
                          prefs.copyWith(lineHeight: prefs.lineHeight - 0.1),
                        )
                      : null,
                  onPlus: prefs.lineHeight < ReaderPrefs.maxLine - 0.01
                      ? () => set(
                          prefs.copyWith(lineHeight: prefs.lineHeight + 0.1),
                        )
                      : null,
                ),
              ),
              _Row(
                label: l10n.paragraphSpacing,
                palette: p,
                child: _Stepper(
                  palette: p,
                  value: prefs.paragraphSpacing.toStringAsFixed(1),
                  onMinus: prefs.paragraphSpacing > ReaderPrefs.minPara + 0.01
                      ? () => set(
                          prefs.copyWith(
                            paragraphSpacing: prefs.paragraphSpacing - 0.1,
                          ),
                        )
                      : null,
                  onPlus: prefs.paragraphSpacing < ReaderPrefs.maxPara - 0.01
                      ? () => set(
                          prefs.copyWith(
                            paragraphSpacing: prefs.paragraphSpacing + 0.1,
                          ),
                        )
                      : null,
                ),
              ),
              _Row(
                label: l10n.fontWeight,
                palette: p,
                child: _Stepper(
                  palette: p,
                  valueWidth: 56,
                  value: weightLabel(prefs.fontWeight),
                  valueWeight: prefs.weight,
                  onMinus: prefs.fontWeight > ReaderPrefs.weights.first
                      ? () => set(
                          prefs.copyWith(
                            fontWeight: ReaderPrefs.stepWeight(
                              prefs.fontWeight,
                              -1,
                            ),
                          ),
                        )
                      : null,
                  onPlus: prefs.fontWeight < ReaderPrefs.weights.last
                      ? () => set(
                          prefs.copyWith(
                            fontWeight: ReaderPrefs.stepWeight(
                              prefs.fontWeight,
                              1,
                            ),
                          ),
                        )
                      : null,
                ),
              ),
              _Row(
                label: l10n.background,
                palette: p,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final bg in ReaderBg.values)
                      _Swatch(
                        bg: bg,
                        selected: prefs.bg == bg,
                        palette: p,
                        onTap: () => set(prefs.copyWith(bg: bg)),
                      ),
                  ],
                ),
              ),
              _Row(
                label: l10n.ruby,
                palette: p,
                child: CupertinoSwitch(
                  value: prefs.ruby,
                  activeTrackColor: Palette.accent,
                  onChanged: (v) => set(prefs.copyWith(ruby: v)),
                ),
              ),
              _Row(
                label: l10n.autoScroll,
                palette: p,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Stepper(
                      palette: p,
                      value: '${prefs.autoSpeed}',
                      onMinus: prefs.autoSpeed > ReaderPrefs.minSpeed
                          ? () => set(
                              prefs.copyWith(autoSpeed: prefs.autoSpeed - 1),
                            )
                          : null,
                      onPlus: prefs.autoSpeed < ReaderPrefs.maxSpeed
                          ? () => set(
                              prefs.copyWith(autoSpeed: prefs.autoSpeed + 1),
                            )
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Pressable(
                      onTap: () {
                        Navigator.of(context).pop();
                        onToggleAuto();
                      },
                      child: Container(
                        height: 32,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: autoScrolling ? p.surface : Palette.accent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          autoScrolling ? l10n.stop : l10n.start,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: autoScrolling ? p.text(0) : Palette.onAccent,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _Row(
                label: l10n.autoNext,
                palette: p,
                child: _Stepper(
                  palette: p,
                  valueWidth: 48,
                  value: prefs.autoNextDelay <= 0
                      ? l10n.off
                      : l10n.seconds(prefs.autoNextDelay),
                  onMinus: prefs.autoNextDelay > ReaderPrefs.nextDelays.first
                      ? () => set(
                          prefs.copyWith(
                            autoNextDelay: ReaderPrefs.stepNextDelay(
                              prefs.autoNextDelay,
                              -1,
                            ),
                          ),
                        )
                      : null,
                  onPlus: prefs.autoNextDelay < ReaderPrefs.nextDelays.last
                      ? () => set(
                          prefs.copyWith(
                            autoNextDelay: ReaderPrefs.stepNextDelay(
                              prefs.autoNextDelay,
                              1,
                            ),
                          ),
                        )
                      : null,
                ),
              ),
              if (onReplace != null)
                Pressable(
                  onTap: () {
                    Navigator.of(context).pop();
                    onReplace!();
                  },
                  child: _Row(
                    label: l10n.replacements,
                    palette: p,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          replaceCount > 0
                              ? l10n.itemsCount(replaceCount)
                              : l10n.notSet,
                          style: TextStyle(
                            fontSize: 14,
                            color: p.text(2),
                            fontFeatures: tabular,
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: p.text(3),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.palette, required this.child});
  final String label;
  final ReaderPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: palette.text(0),
            ),
          ),
          const Spacer(),
          child,
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.palette,
    required this.value,
    required this.onMinus,
    required this.onPlus,
    this.valueWidth = 34,
    this.valueWeight = FontWeight.w600,
  });

  final ReaderPalette palette;
  final String value;
  final double valueWidth;

  /// Weight of [value]; the font-weight row previews its own setting.
  final FontWeight valueWeight;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, VoidCallback? onTap) => Pressable(
      onTap: onTap,
      child: SizedBox(
        width: 40,
        height: 32,
        child: Icon(
          icon,
          size: 18,
          color: onTap == null ? palette.text(3) : palette.text(0),
        ),
      ),
    );
    return Container(
      height: 32,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(Icons.remove_rounded, onMinus),
          SizedBox(
            width: valueWidth,
            child: Text(
              value,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: valueWeight,
                color: palette.text(0),
                fontFeatures: tabular,
              ),
            ),
          ),
          button(Icons.add_rounded, onPlus),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.bg,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final ReaderBg bg;
  final bool selected;
  final ReaderPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = ReaderPalette.swatch(bg);
    return Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Tooltip(
          message: ReaderPalette.label(bg),
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? Palette.accent : palette.text(3),
                width: selected ? 2 : 0.5,
              ),
            ),
            padding: EdgeInsets.all(selected ? 2.5 : 0),
            child: DecoratedBox(
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: bg == ReaderBg.auto
                  ? Center(
                      child: Text(
                        'A',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.black.withValues(alpha: 0.6),
                        ),
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ toc

/// A table-of-contents row: a chapter heading or a page.
class TocEntry {
  const TocEntry(this.title, this.block);
  final String title;

  /// Block index to jump to; -1 is the top of the text.
  final int block;
}

Future<void> showReaderToc(
  BuildContext context, {
  required List<TocEntry> entries,
  required int current,
  required void Function(TocEntry entry) onSelect,
}) {
  return showReaderSheet<void>(
    context,
    builder: (_) =>
        _TocPanel(entries: entries, current: current, onSelect: onSelect),
  );
}

class _TocPanel extends StatefulWidget {
  const _TocPanel({
    required this.entries,
    required this.current,
    required this.onSelect,
  });

  final List<TocEntry> entries;
  final int current;
  final void Function(TocEntry entry) onSelect;

  @override
  State<_TocPanel> createState() => _TocPanelState();
}

class _TocPanelState extends State<_TocPanel> {
  static const _rowHeight = 48.0;
  late final _scroll = ScrollController(
    initialScrollOffset: math.max(0, (widget.current - 2) * _rowHeight),
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ReaderSettings.instance.prefs.value;
    final p = ReaderPalette.of(prefs.bg, Theme.of(context).brightness);
    final maxH = MediaQuery.sizeOf(context).height * 0.6;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
          child: Text(
            l10n.contents,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: p.text(0),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: ListView.builder(
            controller: _scroll,
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 8),
            itemExtent: _rowHeight,
            itemCount: widget.entries.length,
            itemBuilder: (context, i) {
              final e = widget.entries[i];
              final on = i == widget.current;
              return Pressable(
                onTap: () {
                  Navigator.of(context).pop();
                  widget.onSelect(e);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      e.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                        color: on ? Palette.accent : p.text(0),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// --------------------------------------------------------------- shared

/// Tap target that dims while pressed (no ripple, §4). Disabled when
/// [onTap] is null.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.onTap, required this.child});
  final VoidCallback? onTap;
  final Widget child;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        child: Opacity(opacity: _down ? 0.5 : 1, child: widget.child),
      ),
    );
  }
}
