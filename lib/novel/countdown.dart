import 'dart:async';

import 'package:flutter/foundation.dart';

/// The wait at the end of a chapter before auto-scroll opens the next one.
///
/// [value] is the whole seconds left, or null when not counting. It counts
/// down once a second and calls [onDone] after the last one. While [paused]
/// (the page is covered by another route) the seconds stand still.
class ChapterCountdown extends ValueNotifier<int?> {
  ChapterCountdown({required this.onDone}) : super(null);

  final VoidCallback onDone;
  Timer? _timer;

  bool paused = false;

  bool get running => value != null;

  /// Counts down from [seconds] (at least 1), replacing any count running.
  void start(int seconds) {
    _timer?.cancel();
    value = seconds < 1 ? 1 : seconds;
    _timer = Timer.periodic(const Duration(seconds: 1), _tick);
  }

  void _tick(Timer t) {
    final left = value;
    if (left == null) {
      t.cancel();
      return;
    }
    if (paused) return;
    if (left <= 1) {
      cancel();
      onDone();
    } else {
      value = left - 1;
    }
  }

  /// Stops counting; [onDone] is not called.
  void cancel() {
    _timer?.cancel();
    _timer = null;
    value = null;
  }

  /// Stops counting and calls [onDone] now (the prompt's skip button).
  void finishNow() {
    if (!running) return;
    cancel();
    onDone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
