import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quero_que_voc_desenvolva/features/security/app_lock.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('esconde os dados até validar o PIN e bloqueia ao sair da tela', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'mp_schema_version': 1,
      'mp_settings': '{"securityEnabled":true}',
    });
    FlutterSecureStorage.setMockInitialValues({appPinKey: '1234'});

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: AppLock(child: Scaffold(body: Text('Histórico protegido'))),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Histórico protegido'), findsNothing);
    await tester.enterText(find.byType(TextField), '0000');
    await tester.tap(find.text('Desbloquear'));
    await tester.pumpAndSettle();
    expect(find.text('PIN incorreto.'), findsOneWidget);
    expect(find.text('Histórico protegido'), findsNothing);

    await tester.enterText(find.byType(TextField), '1234');
    await tester.tap(find.text('Desbloquear'));
    await tester.pumpAndSettle();
    expect(find.text('Histórico protegido'), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Histórico protegido'), findsNothing);
    expect(find.text('Desbloquear Meu Ponto'), findsOneWidget);
  });
}
