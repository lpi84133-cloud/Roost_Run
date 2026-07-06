import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight persistent storage wrapper. Everything is stored locally on the
/// device so the game works fully offline.
class Storage {
  Storage._(this._prefs);

  final SharedPreferences _prefs;

  static const String _kBestScore = 'best_score';
  static const String _kCoins = 'coins_total';
  static const String _kSelectedSkin = 'selected_skin';
  static const String _kUnlockedSkins = 'unlocked_skins';

  static Future<Storage> create() async {
    final prefs = await SharedPreferences.getInstance();
    return Storage._(prefs);
  }

  int get bestScore => _prefs.getInt(_kBestScore) ?? 0;

  Future<void> setBestScore(int value) async {
    if (value > bestScore) {
      await _prefs.setInt(_kBestScore, value);
    }
  }

  int get coins => _prefs.getInt(_kCoins) ?? 0;

  Future<void> addCoins(int amount) async {
    await _prefs.setInt(_kCoins, coins + amount);
  }

  Future<void> spendCoins(int amount) async {
    final next = coins - amount;
    await _prefs.setInt(_kCoins, next < 0 ? 0 : next);
  }

  int get selectedSkin => _prefs.getInt(_kSelectedSkin) ?? 0;

  Future<void> setSelectedSkin(int index) async {
    await _prefs.setInt(_kSelectedSkin, index);
  }

  Set<int> get unlockedSkins {
    final list = _prefs.getStringList(_kUnlockedSkins);
    final result = <int>{0}; // The default skin is always unlocked.
    if (list != null) {
      for (final item in list) {
        final parsed = int.tryParse(item);
        if (parsed != null) result.add(parsed);
      }
    }
    return result;
  }

  Future<void> unlockSkin(int index) async {
    final set = unlockedSkins..add(index);
    await _prefs.setStringList(
      _kUnlockedSkins,
      set.map((e) => e.toString()).toList(),
    );
  }
}
