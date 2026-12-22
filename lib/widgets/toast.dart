import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';

/// The app's navigator, so toasts and errors can find an overlay from
/// anywhere (e.g. [Toggles.onError]).
final appNavigatorKey = GlobalKey<NavigatorState>();

OverlayEntry? _current;

/// A short message in a dark pill near the bottom: 150 ms in, about 1.6 s,
/// 150 ms out. A new toast replaces the old one.
void showToast(String message) {
  final overlay = appNavigatorKey.currentState?.overlay;
  if (overlay == null) return;
  _current?.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => _Toast(
      message: message,
      onDone: () {
        if (_current == entry) _current = null;
        entry.remove();
      },
    ),
  );
  _current = entry;
  overlay.insert(entry);
}

/// A toast that stays until [close]: a spinner and [text] for a job still
/// running. Tapping it runs [onCancel].
class BusyToast {
  BusyToast(String text, {this.onCancel}) : text = ValueNotifier(text) {
    final overlay = appNavigatorKey.currentState?.overlay;
    if (overlay == null) return;
    _entry = OverlayEntry(builder: (_) => _Busy(toast: this));
    overlay.insert(_entry!);
  }

  final ValueNotifier<String> text;
  final VoidCallback? onCancel;
  OverlayEntry? _entry;

  void close() {
    _entry?.remove();
    _entry = null;
  }
}

class _Busy extends StatelessWidget {
  const _Busy({required this.toast});
  final BusyToast toast;

  @override
  Widget build(BuildContext context) {
    final cancel = toast.onCancel;
    const style = TextStyle(
      color: Colors.white,
      fontSize: 14,
      height: 1.35,
      decoration: TextDecoration.none,
      fontWeight: FontWeight.w500,
      fontFeatures: [FontFeature.tabularFigures()],
    );
    return Positioned(
      left: 32,
      right: 32,
      bottom: MediaQuery.paddingOf(context).bottom + 96,
      child: Center(
        child: GestureDetector(
          onTap: cancel,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xE6222226),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox.square(
                  dimension: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: ValueListenableBuilder<String>(
                    valueListenable: toast.text,
                    builder: (context, text, _) => Text(text, style: style),
                  ),
                ),
                if (cancel != null) ...[
                  const SizedBox(width: 14),
                  Text(
                    l10n.cancel,
                    style: style.copyWith(color: Colors.white70),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Toast extends StatefulWidget {
  const _Toast({required this.message, required this.onDone});
  final String message;
  final VoidCallback onDone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 150),
  );
  Timer? _timer;
  bool _removed = false;

  @override
  void initState() {
    super.initState();
    _c.forward();
    _timer = Timer(const Duration(milliseconds: 1600), () async {
      await _c.reverse();
      _done();
    });
  }

  void _done() {
    if (_removed) return;
    _removed = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Positioned(
      left: 32,
      right: 32,
      bottom: bottom + 96,
      child: IgnorePointer(
        child: FadeTransition(
          opacity: _c,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xE6222226),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                widget.message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  height: 1.35,
                  decoration: TextDecoration.none,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
