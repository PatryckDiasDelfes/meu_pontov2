import 'package:flutter_test/flutter_test.dart';
import 'package:quero_que_voc_desenvolva/core/admin/admin_repository.dart';
import 'package:quero_que_voc_desenvolva/core/admin/app_user.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('first account becomes principal admin', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = AdminRepository(prefs);

    final err = await repo.claimPrincipal(
      email: 'chefe@empresa.com',
      displayName: 'Chefe',
      password: 'senha12',
    );
    expect(err, isNull);
    final me = repo.currentUser();
    expect(me?.isPrincipal, isTrue);
    expect(me?.role, AppUserRole.admin);
    expect(me?.status, AppUserStatus.active);
  });

  test('member needs invite and stays pending', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = AdminRepository(prefs);
    await repo.claimPrincipal(
      email: 'chefe@empresa.com',
      displayName: 'Chefe',
      password: 'senha12',
    );
    final code = await repo.ensureInviteCode();
    await repo.signOut();

    final err = await repo.register(
      email: 'membro@empresa.com',
      displayName: 'Membro',
      password: 'senha34',
      inviteCode: code,
    );
    expect(err, isNull);
    final member = repo.currentUser();
    expect(member?.status, AppUserStatus.pending);
    expect(member?.isAdmin, isFalse);
  });
}
