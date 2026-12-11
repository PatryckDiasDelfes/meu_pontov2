import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../admin/app_user.dart';

class FirebaseAccountRepository {
  FirebaseAccountRepository(this._auth, this._firestore);

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _profiles =>
      _firestore.collection('profiles');

  User? get firebaseUser => _auth.currentUser;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  Future<AppUser> register({
    required String email,
    required String displayName,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user;
    if (user == null) throw StateError('O Firebase não retornou o usuário.');
    final name = displayName.trim();
    try {
      await user.updateDisplayName(name.isEmpty ? email.split('@').first : name);
      await _profiles.doc(user.uid).set({
        'uid': user.uid,
        'email': user.email,
        'displayName': name.isEmpty ? email.split('@').first : name,
        'role': 'member',
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
      return await loadProfile(user.uid);
    } catch (_) {
      await user.delete();
      rethrow;
    }
  }

  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user;
    if (user == null) throw StateError('O Firebase não retornou o usuário.');
    try {
      return await loadProfile(user.uid);
    } catch (_) {
      await _auth.signOut();
      rethrow;
    }
  }

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  Future<void> signOut() => _auth.signOut();

  Future<AppUser> loadProfile(String uid) async {
    final snapshot = await _profiles.doc(uid).get(
      const GetOptions(source: Source.serverAndCache),
    );
    final data = snapshot.data();
    if (!snapshot.exists || data == null) {
      throw StateError(
        'A conta existe, mas o perfil ainda não foi provisionado. '
        'Procure o administrador.',
      );
    }
    return _fromDocument(data);
  }

  Stream<AppUser?> watchMyProfile(String uid) {
    return _profiles.doc(uid).snapshots().map((snapshot) {
      final data = snapshot.data();
      if (!snapshot.exists || data == null) return null;
      return _fromDocument(data);
    });
  }

  Stream<List<AppUser>> watchUsers() {
    return _profiles.orderBy('createdAt').snapshots().map(
      (snapshot) => snapshot.docs.map((doc) => _fromDocument(doc.data())).toList(),
    );
  }

  Future<void> setStatus(String uid, AppUserStatus status) =>
      _profiles.doc(uid).update({'status': status.name});

  Future<void> setRole(String uid, AppUserRole role) =>
      _profiles.doc(uid).update({'role': role.name});

  AppUser _fromDocument(Map<String, dynamic> data) {
    final created = data['createdAt'];
    final lastSeen = data['lastSeenAt'];
    return AppUser(
      id: data['uid'] as String,
      email: data['email'] as String? ?? '',
      displayName: data['displayName'] as String? ?? '',
      role: AppUserRole.values.firstWhere(
        (value) => value.name == data['role'],
        orElse: () => AppUserRole.member,
      ),
      status: AppUserStatus.values.firstWhere(
        (value) => value.name == data['status'],
        orElse: () => AppUserStatus.pending,
      ),
      createdAt: created is Timestamp ? created.toDate() : DateTime.now(),
      isPrincipal: data['isPrincipal'] == true,
      lastSeenAt: lastSeen is Timestamp ? lastSeen.toDate() : null,
    );
  }
}
