import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Desktop ways back for a pushed page (§18): Esc, Alt+← and the mouse back
/// button. Keys are left alone while a text field has focus, and on the root
/// route, which has nowhere to go back to. [PixPageRoute] wraps every pushed
/// page in it.
class BackKeys extends StatelessWidget {
  const BackKeys({super.key, required this.child});

  final Widget child;

  static bool _typing() {
    final ctx = FocusManager.instance.primaryFocus?.context;
    return ctx != null &&
        ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  static bool _canPop(BuildContext context) =>
      ModalRoute.of(context)?.canPop ?? false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (e) {
        if (e.buttons & kBackMouseButton != 0 && _canPop(context)) {
          Navigator.maybePop(context);
        }
      },
      child: Focus(
        autofocus: true,
        onKeyEvent: (node, event) {
          if (event is! KeyDownEvent) return KeyEventResult.ignored;
          final key = event.logicalKey;
          final back =
              key == LogicalKeyboardKey.escape ||
              (key == LogicalKeyboardKey.arrowLeft &&
                  HardwareKeyboard.instance.isAltPressed);
          if (!back || _typing() || !_canPop(context)) {
            return KeyEventResult.ignored;
          }
          Navigator.maybePop(context);
          return KeyEventResult.handled;
        },
        child: child,
      ),
    );
  }
}
