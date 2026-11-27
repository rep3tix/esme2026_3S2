import 'package:esme26/data/database/key_value_store.dart';

/// Enregistre l'adresse de la Raspberry Pi dans la base clé-valeur.
///
/// Clé : `camera:address` -> "http://192.168.1.42:8000"
class CameraSettingsRepository {
  static const _addressKey = 'camera:address';

  final KeyValueStore _store;

  CameraSettingsRepository(this._store);

  static Future<CameraSettingsRepository> open() async {
    return CameraSettingsRepository(await KeyValueStore.open());
  }

  String? get address => _store.get(_addressKey);

  Future<void> setAddress(String address) => _store.set(_addressKey, address);

  Future<void> clearAddress() => _store.remove(_addressKey);
}
