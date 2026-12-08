import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/app_api.dart';
import '../api/source.dart';
import '../app/physics.dart';
import '../app/routes.dart';
import '../app/theme.dart';
import '../state/bookmarks.dart';
import '../state/session.dart';
import 'ui.dart';
import '../l10n/l10n.dart';

/// Opens the login page; resolves true when the user ended up signed in.
Future<bool> openLogin(BuildContext context) async {
  if (Session.instance.signedIn) return true;
  await pushPage<bool>(context, (_) => const LoginPage());
  return Session.instance.signedIn;
}

/// The PKCE pair of the last login attempt. Kept outside the page so a
/// callback URL pasted later (desktop, or after leaving the page) still
/// matches the browser session it came from.
({String verifier, String url})? _pending;

({String verifier, String url}) _newRequest() =>
    _pending = PixivAuth.loginRequest();

/// The `code` from a pasted `pixiv://account/login?code=…` URL, or a code
/// pasted on its own. Null when there is none.
@visibleForTesting
String? parseLoginCode(String input) {
  final s = input.trim();
  if (s.isEmpty) return null;
  final uri = Uri.tryParse(s);
  final code = uri?.queryParameters['code'];
  if (code != null && code.isNotEmpty) return code;
  if (s.length >= 16 && !RegExp(r'[\s/?=&:]').hasMatch(s)) return s;
  return null;
}

/// Short Chinese message for a failed sign-in. Never includes a token.
String _describe(Object e) {
  if (e is ApiError) return e.message;
  if (e is DioException) return l10n.cantReachPixiv;
  return l10n.loginFailedRetry;
}

enum _Busy { none, browser, callback, token }

/// Sign in with Pixiv: the system web-auth sheet
/// (ASWebAuthenticationSession / Custom Tabs / a desktop web view) catches
/// the `pixiv://` redirect, so the app is never switched away. Fallbacks
/// behind 其他方式: paste the callback URL, or a refresh token.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _callback = TextEditingController();
  final _token = TextEditingController();
  _Busy _busy = _Busy.none;
  bool _more = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _callback.addListener(_onText);
    _token.addListener(_onText);
  }

  @override
  void dispose() {
    _callback.dispose();
    _token.dispose();
    super.dispose();
  }

  void _onText() => setState(() {});

  void _setBusy(_Busy b) {
    if (!mounted) return;
    setState(() {
      _busy = b;
      if (b != _Busy.none) _error = null;
    });
  }

  void _fail(Object e) {
    if (!mounted) return;
    setState(() {
      _busy = _Busy.none;
      _error = _describe(e);
    });
  }

  Future<void> _done() async {
    Toggles.instance.clear(); // bookmark states from the signed-out preview
    _pending = null;
    _callback.clear();
    _token.clear();
    if (!mounted) return;
    setState(() => _busy = _Busy.none);
    Navigator.of(context).pop(true);
  }

  Future<void> _loginInBrowser() async {
    FocusScope.of(context).unfocus();
    final req = _newRequest();
    _setBusy(_Busy.browser);
    String result;
    try {
      result = await FlutterWebAuth2.authenticate(
        url: req.url,
        callbackUrlScheme: 'pixiv',
      );
    } on PlatformException catch (e) {
      if (!mounted) return;
      if (e.code == 'CANCELED') {
        // Closed by the user: no message.
        setState(() => _busy = _Busy.none);
        return;
      }
      setState(() {
        _busy = _Busy.none;
        _error = l10n.loginPageNotOpened;
        _more = true;
      });
      return;
    } on MissingPluginException {
      if (!mounted) return;
      setState(() {
        _busy = _Busy.none;
        _error = l10n.loginPageUnsupported;
        _more = true;
      });
      return;
    }
    final code = parseLoginCode(result);
    if (code == null) {
      _fail(ApiError(l10n.noLoginResult));
      return;
    }
    await _exchange(code, req.verifier);
  }

  Future<void> _exchange(String code, String verifier) async {
    try {
      final account = await PixivAuth.exchangeCode(code, verifier);
      await Session.instance.signIn(account);
      await _done();
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> _openLoginWeb() async {
    final req = _pending ?? _newRequest();
    try {
      final ok = await launchUrl(Uri.parse(req.url),
          mode: LaunchMode.externalApplication);
      if (!ok) _fail(ApiError(l10n.browserNotOpened));
    } catch (_) {
      _fail(ApiError(l10n.browserNotOpened));
    }
  }

  Future<void> _submitCallback() async {
    final code = parseLoginCode(_callback.text);
    if (code == null) {
      setState(() => _error = l10n.codeNotFound);
      return;
    }
    final req = _pending;
    if (req == null) {
      setState(() => _error = l10n.openLoginPageFirst);
      return;
    }
    FocusScope.of(context).unfocus();
    _setBusy(_Busy.callback);
    await _exchange(code, req.verifier);
  }

  Future<void> _submitToken() async {
    final token = _token.text.trim();
    if (token.isEmpty) return;
    FocusScope.of(context).unfocus();
    _setBusy(_Busy.token);
    try {
      await Session.instance.signInWithRefreshToken(token);
      await _done();
    } catch (e) {
      _fail(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _busy != _Busy.none;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyleFor(context),
      child: Scaffold(
        backgroundColor: Palette.card(context),
        body: Column(
          children: [
            const PageBar(),
            Expanded(
              child: ListView(
                physics: pixAlwaysScroll,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(28, 24, 28, bottom + 24),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: _content(context, busy),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, bool busy) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.loginPixiv,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: Palette.text(context, 0),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.loginIntro,
          style: TextStyle(
              fontSize: 14, height: 1.5, color: Palette.text(context, 1)),
        ),
        const SizedBox(height: 36),
        PillButton(
          label: switch (_busy) {
            _Busy.browser => l10n.loggingIn,
            _ => l10n.loginWithPixiv,
          },
          height: 48,
          busy: _busy == _Busy.browser,
          onPressed: busy ? null : _loginInBrowser,
        ),
        _ErrorLine(message: _error),
        Center(
          child: CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            minimumSize: const Size(0, 36),
            onPressed: () => setState(() => _more = !_more),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.otherWays,
                    style: TextStyle(
                        fontSize: 14, color: Palette.text(context, 1))),
                const SizedBox(width: 2),
                AnimatedRotation(
                  turns: _more ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOut,
                  child: Icon(Icons.keyboard_arrow_down_rounded,
                      size: 13, color: Palette.text(context, 1)),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: _more ? _others(context, busy) : const SizedBox(width: double.infinity),
        ),
        const SizedBox(height: 40),
        Text(
          l10n.loginPrivacy,
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: 12, height: 1.5, color: Palette.text(context, 3)),
        ),
      ],
    );
  }

  Widget _others(BuildContext context, bool busy) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionTitle(l10n.pasteCallback),
          const SizedBox(height: 4),
          _Hint(l10n.pasteCallbackHint),
          const SizedBox(height: 10),
          _Field(
            controller: _callback,
            hint: 'pixiv://account/login?code=…',
            keyboardType: TextInputType.url,
            enabled: !busy,
            onSubmitted: (_) => _submitCallback(),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: PillButton(
                  label: l10n.openLoginPage,
                  filled: false,
                  height: 40,
                  fontSize: 14,
                  horizontalPadding: 12,
                  onPressed: busy ? null : _openLoginWeb,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PillButton(
                  label: l10n.continueAction,
                  height: 40,
                  fontSize: 14,
                  horizontalPadding: 12,
                  busy: _busy == _Busy.callback,
                  onPressed: busy || _callback.text.trim().isEmpty
                      ? null
                      : _submitCallback,
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          _SectionTitle(l10n.loginWithToken),
          const SizedBox(height: 4),
          _Hint(l10n.tokenHint),
          const SizedBox(height: 10),
          _Field(
            controller: _token,
            hint: 'refresh token',
            obscure: true,
            enabled: !busy,
            onSubmitted: (_) => _submitToken(),
          ),
          const SizedBox(height: 10),
          PillButton(
            label: l10n.login,
            height: 40,
            fontSize: 14,
            busy: _busy == _Busy.token,
            onPressed: busy || _token.text.trim().isEmpty ? null : _submitToken,
          ),
        ],
      ),
    );
  }
}

/// One line under the main button; keeps its height so nothing jumps when a
/// message appears.
class _ErrorLine extends StatelessWidget {
  const _ErrorLine({this.message});
  final String? message;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Center(
        child: AnimatedOpacity(
          opacity: message == null ? 0 : 1,
          duration: const Duration(milliseconds: 150),
          child: Text(
            message ?? '',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 13, height: 1.35, color: Color(0xFFE5484D)),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: Palette.text(context, 0),
        ),
      );
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(
            fontSize: 12.5, height: 1.45, color: Palette.text(context, 2)),
      );
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.hint,
    this.obscure = false,
    this.enabled = true,
    this.keyboardType,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final bool obscure;
  final bool enabled;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      obscureText: obscure,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      keyboardType: keyboardType,
      textInputAction: TextInputAction.go,
      onSubmitted: onSubmitted,
      style: TextStyle(fontSize: 14, color: Palette.text(context, 0)),
      decoration: InputDecoration(
        isDense: true,
        hintText: hint,
        hintStyle: TextStyle(fontSize: 14, color: Palette.text(context, 3)),
        filled: true,
        fillColor: Palette.feed(context),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
