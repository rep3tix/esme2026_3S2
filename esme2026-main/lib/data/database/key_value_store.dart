import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Base de données clé-valeur de l'application.
///
/// Les données sont stockées sur l'appareil (SharedPreferences sur Android,
/// localStorage dans le navigateur). Chaque valeur est une chaîne ;
/// les objets sont enregistrés en JSON.
class KeyValueStore {
  final SharedPreferences _prefs;

  KeyValueStore._(this._prefs);

  static Future<KeyValueStore> open() async {
    return KeyValueStore._(await SharedPreferences.getInstance());
  }

  // ----- Chaînes -----

  String? get(String key) => _prefs.getString(key);

  Future<void> set(String key, String value) async {
    await _prefs.setString(key, value);
  }

  // ----- Objets JSON -----

  Map<String, dynamic>? getJson(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> setJson(String key, Map<String, dynamic> value) async {
    await _prefs.setString(key, jsonEncode(value));
  }

  // ----- Gestion des clés -----

  bool containsKey(String key) => _prefs.containsKey(key);

  Future<void> remove(String key) async {
    await _prefs.remove(key);
  }

  /// Toutes les clés qui commencent par [prefix] (ex. "user:").
  Iterable<String> keysWithPrefix(String prefix) {
    return _prefs.getKeys().where((key) => key.startsWith(prefix));
  }
}
