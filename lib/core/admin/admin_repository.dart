import 'dart:convert';

import 'package:crypto/crypto.dart' show sha256;
import 'package:cryptography/cryptography.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'app_user.dart';

/// Local account registry: principal admin controls who may use the app.
class AdminRepository {
  AdminRepository(this._prefs);

  final SharedPreferences _prefs;
  static const _uuid = Uuid();
  static final _passwordDerivation = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 600000,
    bits: 256,
  );

  static const _kUsers = 'admin_users_v1';
  static const _kSession = 'admin_session_user_id';
  static const _kInvite = 'admin_invite_code';

  List<AppUser> readUsers() {
    final raw = _prefs.getString(_kUsers);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) => AppUser.fromJson(e as Map<String, dynamic>)).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  Future<void> _saveUsers(List<AppUser> users) async {
    await _prefs.setString(
      _kUsers,
      jsonEncode(users.map((e) => e.toJson()).toList()),
    );
  }

  AppUser? userById(String id) {
    for (final u in readUsers()) {
      if (u.id == id) return u;
    }
    return null;
  }

  AppUser? userByEmail(String email) {
    final key = email.trim().toLowerCase();
    for (final u in readUsers()) {
      if (u.email == key) return u;
    }
    return null;
  }

  AppUser? currentUser() {
    final id = _prefs.getString(_kSession);
    if (id == null) return null;
    return userById(id);
  }

  bool get hasPrincipal {
    return readUsers().any((u) => u.isPrincipal && u.isAdmin);
  }

  String? get inviteCode => _prefs.getString(_kInvite);

  Future<String> rotateInviteCode() async {
    final code = _uuid.v4().substring(0, 8).toUpperCase();
    await _prefs.setString(_kInvite, code);
    return code;
  }

  Future<String> ensureInviteCode() async {
    final existing = inviteCode;
    if (existing != null && existing.isNotEmpty) return existing;
    return rotateInviteCode();
  }

  Future<List<int>> _derivePassword(String password, String salt) async {
    final key = await _passwordDerivation.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: utf8.encode(salt),
    );
    return key.extractBytes();
  }

  Future<void> _storePassword(String userId, String password) async {
    final salt = _uuid.v4();
    final hash = await _derivePassword(password, salt);
    final saved = await _prefs.setString(
      'pwd_pbkdf2_v1_$userId',
      jsonEncode({'salt': salt, 'hash': base64Encode(hash)}),
    );
    if (!saved) throw StateError('Não foi possível salvar a senha.');
  }

  Future<bool> _checkPassword(String userId, String password) async {
    final stored = _prefs.getString('pwd_pbkdf2_v1_$userId');
    if (stored != null) {
      final record = jsonDecode(stored) as Map<String, dynamic>;
      final derived = await _derivePassword(password, record['salt'] as String);
      return Mac(derived) == Mac(base64Decode(record['hash'] as String));
    }

    final salt = _prefs.getString('pwd_salt_$userId');
    final hash = _prefs.getString('pwd_hash_$userId');
    if (salt == null || hash == null) return false;
    final legacy = sha256.convert(utf8.encode('$salt::$password')).toString();
    if (Mac(utf8.encode(legacy)) != Mac(utf8.encode(hash))) return false;

    await _storePassword(userId, password);
    await _prefs.remove('pwd_salt_$userId');
    await _prefs.remove('pwd_hash_$userId');
    return true;
  }

  Future<String?> claimPrincipal({
    required String email,
    required String displayName,
    required String password,
  }) async {
    if (password.length < 6) {
      return 'Use uma senha com pelo menos 6 caracteres.';
    }
    final key = email.trim().toLowerCase();
    if (key.isEmpty || !key.contains('@')) return 'Informe um e-mail válido.';
    if (hasPrincipal) {
      return 'Já existe um administrador principal neste aparelho.';
    }
    if (userByEmail(key) != null) return 'Este e-mail já está cadastrado.';

    final user = AppUser(
      id: _uuid.v4(),
      email: key,
      displayName: displayName.trim().isEmpty
          ? 'Administrador'
          : displayName.trim(),
      role: AppUserRole.admin,
      status: AppUserStatus.active,
      createdAt: DateTime.now(),
      isPrincipal: true,
    );
    await _storePassword(user.id, password);
    await _saveUsers([user]);
    await ensureInviteCode();
    await _prefs.setString(_kSession, user.id);
    await touchLastSeen(user.id);
    return null;
  }

  Future<String?> register({
    required String email,
    required String displayName,
    required String password,
    required String inviteCode,
  }) async {
    if (password.length < 6) {
      return 'Use uma senha com pelo menos 6 caracteres.';
    }
    final key = email.trim().toLowerCase();
    if (key.isEmpty || !key.contains('@')) return 'Informe um e-mail válido.';
    if (userByEmail(key) != null) return 'Este e-mail já está cadastrado.';

    if (!hasPrincipal) {
      return claimPrincipal(
        email: key,
        displayName: displayName,
        password: password,
      );
    }

    final expected = await ensureInviteCode();
    if (inviteCode.trim().toUpperCase() != expected) {
      return 'Código de convite inválido. Peça ao administrador.';
    }

    final user = AppUser(
      id: _uuid.v4(),
      email: key,
      displayName: displayName.trim().isEmpty
          ? key.split('@').first
          : displayName.trim(),
      role: AppUserRole.member,
      status: AppUserStatus.pending,
      createdAt: DateTime.now(),
    );
    await _storePassword(user.id, password);
    final users = readUsers()..add(user);
    await _saveUsers(users);
    await _prefs.setString(_kSession, user.id);
    await touchLastSeen(user.id);
    return null;
  }

  Future<String?> signIn({
    required String email,
    required String password,
  }) async {
    final user = userByEmail(email);
    if (user == null) return 'Conta não encontrada.';
    final ok = await _checkPassword(user.id, password);
    if (!ok) return 'E-mail ou senha incorretos.';
    if (user.status == AppUserStatus.blocked) {
      return 'Esta conta foi bloqueada pelo administrador.';
    }
    await _prefs.setString(_kSession, user.id);
    await touchLastSeen(user.id);
    return null;
  }

  Future<void> signOut() async {
    await _prefs.remove(_kSession);
  }

  Future<void> touchLastSeen([String? userId]) async {
    final id = userId ?? _prefs.getString(_kSession);
    if (id == null) return;
    final users = readUsers();
    final idx = users.indexWhere((u) => u.id == id);
    if (idx < 0) return;
    users[idx] = users[idx].copyWith(lastSeenAt: DateTime.now());
    await _saveUsers(users);
  }

  Future<String?> setStatus(String userId, AppUserStatus status) async {
    final me = currentUser();
    if (me == null || !me.isAdmin || !me.canUseApp) {
      return 'Apenas o administrador pode alterar contas.';
    }
    final users = readUsers();
    final idx = users.indexWhere((u) => u.id == userId);
    if (idx < 0) return 'Conta não encontrada.';
    final target = users[idx];
    if (target.isPrincipal && status != AppUserStatus.active) {
      return 'A conta principal não pode ser bloqueada.';
    }
    if (target.id == me.id && status != AppUserStatus.active) {
      return 'Você não pode bloquear a própria conta.';
    }
    users[idx] = target.copyWith(status: status);
    await _saveUsers(users);
    return null;
  }

  Future<String?> setRole(String userId, AppUserRole role) async {
    final me = currentUser();
    if (me == null || !me.isPrincipal) {
      return 'Só o administrador principal pode mudar funções.';
    }
    final users = readUsers();
    final idx = users.indexWhere((u) => u.id == userId);
    if (idx < 0) return 'Conta não encontrada.';
    final target = users[idx];
    if (target.isPrincipal) return 'A conta principal permanece administrador.';
    users[idx] = target.copyWith(role: role);
    await _saveUsers(users);
    return null;
  }

  Future<String?> removeUser(String userId) async {
    final me = currentUser();
    if (me == null || !me.isAdmin) {
      return 'Apenas o administrador pode remover contas.';
    }
    final users = readUsers();
    AppUser? target;
    for (final u in users) {
      if (u.id == userId) {
        target = u;
        break;
      }
    }
    if (target == null) return 'Conta não encontrada.';
    if (target.isPrincipal) return 'A conta principal não pode ser removida.';
    if (target.id == me.id) return 'Você não pode remover a própria conta.';
    users.removeWhere((u) => u.id == userId);
    await _saveUsers(users);
    await _prefs.remove('pwd_salt_$userId');
    await _prefs.remove('pwd_hash_$userId');
    await _prefs.remove('pwd_pbkdf2_v1_$userId');
    return null;
  }
}
