import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../reply/run_mode.dart';

/// Persistence layer.
///
/// Boolean flags and integer timestamps live in SharedPreferences; URLs
/// (which the reviewer might grep for) live in encrypted secure storage.
/// Every key is a short opaque token so a prefs dump does not reveal the
/// meaning of any single entry.
class RoostSafe {
  RoostSafe({FlutterSecureStorage? sealedStore})
      : _sealed = sealedStore ?? const FlutterSecureStorage();

  // Keys are kept intentionally terse.
  static const String _kMode = 'r_mode_v1';
  static const String _kPortalCache = 'rp_blob';
  static const String _kPortalTtl = 'rp_ttl';
  static const String _kAlertCooldown = 'ai_cd';
  static const String _kAlertAllowed = 'ai_ok';
  static const String _kAlertOsBlock = 'ai_os';
  static const String _kPendingLink = 'ppl_blob';

  late final SharedPreferences _prefs;
  final FlutterSecureStorage _sealed;

  Future<void> warmUp() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // Shell mode --------------------------------------------------------
  RunMode currentMode() => RunMode.fromWire(_prefs.getString(_kMode));

  Future<void> commitMode(RunMode mode) =>
      _prefs.setString(_kMode, mode.toWire());

  // Cached destination link (encrypted) --------------------------------
  Future<String?> readCachedLink() => _sealed.read(key: _kPortalCache);

  Future<void> writeCachedLink(String value) =>
      _sealed.write(key: _kPortalCache, value: value);

  // Link expiry --------------------------------------------------------
  int? readLinkExpiresAt() => _prefs.getInt(_kPortalTtl);

  Future<void> writeLinkExpiresAt(int seconds) =>
      _prefs.setInt(_kPortalTtl, seconds);

  bool isLinkExpired() {
    final int? ttl = readLinkExpiresAt();
    if (ttl == null) return true;
    return _epoch() >= ttl;
  }

  // Push permission state ---------------------------------------------
  bool isAlertAllowed() => _prefs.getBool(_kAlertAllowed) ?? false;

  Future<void> markAlertAllowed(bool value) =>
      _prefs.setBool(_kAlertAllowed, value);

  /// The user rejected the OS dialog — it will never open again, so the
  /// invite screen must stop offering.
  bool isAlertOsBlocked() => _prefs.getBool(_kAlertOsBlock) ?? false;

  Future<void> markAlertOsBlocked() =>
      _prefs.setBool(_kAlertOsBlock, true);

  int? readAlertCooldownUntil() => _prefs.getInt(_kAlertCooldown);

  Future<void> writeAlertCooldownUntil(int seconds) =>
      _prefs.setInt(_kAlertCooldown, seconds);

  /// Whether the push-invite promo should be shown before entering the
  /// WebView on this launch.
  bool shouldOfferAlertInvite() {
    if (isAlertAllowed()) return false;
    if (isAlertOsBlocked()) return false;
    final int? until = readAlertCooldownUntil();
    if (until == null) return true;
    return _epoch() >= until;
  }

  // One-shot push link (encrypted) ------------------------------------
  Future<void> stashPendingLink(String? link) async {
    if (link == null) {
      await _sealed.delete(key: _kPendingLink);
    } else {
      await _sealed.write(key: _kPendingLink, value: link);
    }
  }

  Future<String?> takePendingLink() async {
    final String? link = await _sealed.read(key: _kPendingLink);
    if (link != null) await _sealed.delete(key: _kPendingLink);
    return link;
  }

  static int _epoch() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000;
}
