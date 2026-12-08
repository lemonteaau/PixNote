import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import '../api/app_api.dart';
import '../api/models.dart';
import '../api/source.dart';
import '../api/web_source.dart';
import 'bookmarks.dart';

/// Who is signed in and which data source the UI reads from.
///
/// Tokens go to the platform keychain (flutter_secure_storage). If the
/// keychain is unavailable (e.g. an unsigned macOS debug build), they fall
/// back to a file in the app support directory.
class Session extends ChangeNotifier {
  Session._();
  static final instance = Session._();

  static const _key = 'pixnote.account';
  final _secure = const FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
    mOptions: MacOsOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  Account? _account;
  Account? get account => _account;
  bool get signedIn => _account != null;

  PixivSource _source = WebPreviewSource();
  PixivSource get source => _source;

  /// Lets widget tests that read the global [source] use a fake.
  @visibleForTesting
  set debugSource(PixivSource s) => _source = s;

  /// Bumped whenever the source changes so feeds reload.
  int generation = 0;

  Future<void> load() async {
    final raw = await _read();
    if (raw == null) return;
    try {
      _setAccount(
        Account.fromJson(jsonDecode(raw) as Map<String, dynamic>),
        notify: false,
      );
    } catch (_) {
      await _write(null);
    }
  }

  Future<void> signIn(Account account) async {
    await _write(jsonEncode(account.toJson()));
    // Bookmark states belong to the previous account (or the preview).
    Toggles.instance.clear();
    _setAccount(account);
  }

  /// Fallback sign-in, as in Pixes: sign in with a refresh token
  /// the user pastes themselves.
  Future<void> signInWithRefreshToken(String refreshToken) async {
    final account = await PixivAuth.refresh(refreshToken.trim());
    await signIn(account);
  }

  Future<void> signOut() async {
    await _write(null);
    Toggles.instance.clear();
    _account = null;
    _source = WebPreviewSource();
    generation++;
    notifyListeners();
  }

  void _setAccount(Account account, {bool notify = true}) {
    _account = account;
    _source = AppApiSource(
      account: account,
      onAccountChanged: (a) {
        _account = a;
        _write(jsonEncode(a.toJson()));
      },
      onSignedOut: () => signOut(),
    );
    generation++;
    if (notify) notifyListeners();
  }

  Future<String?> _read() async {
    try {
      final v = await _secure.read(key: _key);
      if (v != null) return v;
    } catch (_) {}
    final f = await _fallbackFile();
    return await f.exists() ? f.readAsString() : null;
  }

  Future<void> _write(String? value) async {
    var stored = false;
    try {
      if (value == null) {
        await _secure.delete(key: _key);
      } else {
        await _secure.write(key: _key, value: value);
      }
      stored = true;
    } catch (_) {}
    final f = await _fallbackFile();
    if (value == null || stored) {
      if (await f.exists()) await f.delete();
    } else {
      await f.writeAsString(value, flush: true);
    }
  }

  Future<File> _fallbackFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/account.json');
  }
}

PixivSource get source => Session.instance.source;
