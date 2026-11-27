import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:esme26/data/database/key_value_store.dart';
import 'package:esme26/data/models/user.dart';

/// Gère les comptes utilisateurs dans la base clé-valeur.
///
/// Organisation des clés :
/// ```
/// user:{email}      -> l'utilisateur en JSON
/// password:{email}  -> "{sel}:{hash SHA-256}" (jamais le mot de passe en clair)
/// session           -> email de l'utilisateur connecté
/// ```
class UserRepository {
  static const _userPrefix = 'user:';
  static const _passwordPrefix = 'password:';
  static const _sessionKey = 'session';

  /// Identifiant du compte administrateur.
  static const adminId = 'admin';

  /// Empreinte "sel:SHA-256" du mot de passe admin.
  /// Le mot de passe lui-même n'apparaît jamais dans le code.
  static const _adminPasswordHash =
      '6foVIJWMNOzkF3GYHSN0cg==:478757327253ca26b5fc576202297f0110a1c270c86a5ad192897bb20ae21842';

  final KeyValueStore _store;

  UserRepository(this._store);

  static Future<UserRepository> open() async {
    final repository = UserRepository(await KeyValueStore.open());
    await repository._ensureAdmin();
    return repository;
  }

  /// Crée le compte admin dans la base s'il n'existe pas encore.
  Future<void> _ensureAdmin() async {
    await _store.set('$_passwordPrefix$adminId', _adminPasswordHash);
    if (!_store.containsKey('$_userPrefix$adminId')) {
      await _store.setJson(
        '$_userPrefix$adminId',
        User(
          firstName: 'Administrateur',
          lastName: '',
          email: adminId,
          birthDateInMillisFromEpoch: 0,
        ).toJson(),
      );
    }
  }

  bool isAdmin(User user) => _normalize(user.email) == adminId;

  String _normalize(String email) => email.trim().toLowerCase();

  // ----- Mots de passe -----

  String _generateSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64UrlEncode(bytes);
  }

  String _hash(String salt, String password) {
    return sha256.convert(utf8.encode('$salt$password')).toString();
  }

  bool _checkPassword(String email, String password) {
    final stored = _store.get('$_passwordPrefix$email');
    if (stored == null) return false;
    final separator = stored.indexOf(':');
    final salt = stored.substring(0, separator);
    final hash = stored.substring(separator + 1);
    return _hash(salt, password) == hash;
  }

  // ----- Comptes -----

  bool exists(String email) {
    return _store.containsKey('$_userPrefix${_normalize(email)}');
  }

  /// Crée le compte et ouvre la session.
  /// Renvoie false si un compte existe déjà avec cet email.
  Future<bool> register(User user, String password) async {
    final email = _normalize(user.email);
    if (exists(email)) return false;

    final salt = _generateSalt();
    await _store.setJson('$_userPrefix$email', user.toJson());
    await _store.set('$_passwordPrefix$email', '$salt:${_hash(salt, password)}');
    await _store.set(_sessionKey, email);
    return true;
  }

  /// Vérifie l'email et le mot de passe, puis ouvre la session.
  /// Renvoie null si les identifiants sont incorrects.
  Future<User?> login(String email, String password) async {
    final key = _normalize(email);
    final json = _store.getJson('$_userPrefix$key');
    if (json == null || !_checkPassword(key, password)) return null;

    await _store.set(_sessionKey, key);
    return User.fromJson(json);
  }

  /// Utilisateur resté connecté depuis la dernière ouverture de l'app.
  User? currentUser() {
    final email = _store.get(_sessionKey);
    if (email == null) return null;
    final json = _store.getJson('$_userPrefix$email');
    return json == null ? null : User.fromJson(json);
  }

  Future<void> logout() => _store.remove(_sessionKey);

  /// Tous les comptes utilisateurs (sans le compte admin), triés par nom.
  List<User> allUsers() {
    final users = _store
        .keysWithPrefix(_userPrefix)
        .where((key) => key != '$_userPrefix$adminId')
        .map((key) => _store.getJson(key))
        .whereType<Map<String, dynamic>>()
        .map(User.fromJson)
        .toList();
    users.sort((a, b) =>
        '${a.lastName} ${a.firstName}'.toLowerCase()
            .compareTo('${b.lastName} ${b.firstName}'.toLowerCase()));
    return users;
  }

  /// Supprime un compte (et sa session s'il était connecté).
  /// Le compte admin ne peut pas être supprimé : renvoie false.
  Future<bool> deleteUser(String email) async {
    final key = _normalize(email);
    if (key == adminId || !exists(key)) return false;

    await _store.remove('$_userPrefix$key');
    await _store.remove('$_passwordPrefix$key');
    if (_store.get(_sessionKey) == key) await logout();
    return true;
  }

  /// Supprime tous les comptes utilisateurs (le compte admin est conservé).
  Future<int> deleteAllUsers() async {
    final users = allUsers();
    for (final user in users) {
      await deleteUser(user.email);
    }
    return users.length;
  }
}
