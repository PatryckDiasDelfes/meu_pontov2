import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quero_que_voc_desenvolva/core/domain/enums.dart';
import 'package:quero_que_voc_desenvolva/core/domain/models.dart';
import 'package:quero_que_voc_desenvolva/core/providers/app_providers.dart';
import 'package:quero_que_voc_desenvolva/features/punch_widget/punch_widget_sync.dart';
import 'package:quero_que_voc_desenvolva/features/punch_widget/widget_punch_screen.dart';
import 'package:quero_que_voc_desenvolva/features/security/app_lock.dart';
import 'package:quero_que_voc_desenvolva/main.dart';
import 'package:quero_que_voc_desenvolva/motion/app_motion.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'o widget respeita a privacidade e expira o estado de um turno noturno',
    () {
      final start = DateTime(2026, 12, 8, 22);
      final now = DateTime(2026, 12, 9, 6);
      final day = WorkDay(
        id: 'day',
        date: start,
        status: DayStatusKind.normal,
        entries: [
          TimeEntry(
            id: 'punch',
            workDayId: 'day',
            type: TimeEntryType.clockIn,
            dateTime: start,
            createdAt: start,
            updatedAt: start,
          ),
        ],
      );

      expect(punchWidgetSnapshot(day, now, showDetails: false), isEmpty);
      final snapshot = punchWidgetSnapshot(day, now, showDetails: true);
      expect(snapshot, {
        'label': PunchPhase.needBreakStart.buttonLabel,
        'lastPunch': '22:00',
        'validUntil': DateTime(2026, 12, 9, 22).millisecondsSinceEpoch,
      });
    },
  );

  testWidgets('atalho abre sob o PIN e só registra depois de confirmar', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'mp_schema_version': 1,
      'mp_settings': jsonEncode({
        'onboardingDone': true,
        'securityEnabled': true,
        'notificationsEnabled': false,
      }),
    });
    FlutterSecureStorage.setMockInitialValues({appPinKey: '1234'});
    final previousMotion = AppMotion.appReduceMotion;
    AppMotion.appReduceMotion = true;
    addTearDown(() => AppMotion.appReduceMotion = previousMotion);
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.defaultRouteNameTestValue = WidgetPunchScreen.location;
    addTearDown(dispatcher.clearDefaultRouteNameTestValue);
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const FlutterGoApp(),
      ),
    );
    await tester.pumpAndSettle();
    final db = await container.read(databaseProvider.future);
    final confirm = find.widgetWithText(FilledButton, 'Confirmar');
    expect(find.text('Desbloquear Meu Ponto'), findsOneWidget);
    expect(confirm, findsNothing);
    expect(db.readAllDays(), isEmpty);

    await tester.enterText(find.byType(TextField), '1234');
    await tester.tap(find.text('Desbloquear'));
    await tester.pumpAndSettle();
    expect(confirm, findsOneWidget);
    expect(db.readAllDays(), isEmpty);

    await tester.tap(confirm);
    await tester.pumpAndSettle();
    final entry = db.readAllDays().single.entries.single;
    expect(entry.type, TimeEntryType.clockIn);
    expect(find.text('Desfazer'), findsOneWidget);
    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();
    expect(db.readAllDays().single.entries, isEmpty);

    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.navigation.name,
      SystemChannels.navigation.codec.encodeMethodCall(
        const MethodCall('pushRouteInformation', {
          'location': WidgetPunchScreen.location,
        }),
      ),
      (_) {},
    );
    await tester.pumpAndSettle();
    expect(find.text('Desbloquear Meu Ponto'), findsOneWidget);
    expect(confirm, findsNothing);
    await tester.enterText(find.byType(TextField), '1234');
    await tester.tap(find.text('Desbloquear'));
    await tester.pumpAndSettle();
    expect(confirm, findsOneWidget);
    expect(db.readAllDays().single.entries, isEmpty);
  });

  testWidgets(
    'primeiro toque retoma a confirmação após a configuração inicial',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final previousMotion = AppMotion.appReduceMotion;
      AppMotion.appReduceMotion = true;
      addTearDown(() => AppMotion.appReduceMotion = previousMotion);
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.defaultRouteNameTestValue = WidgetPunchScreen.location;
      addTearDown(dispatcher.clearDefaultRouteNameTestValue);
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const FlutterGoApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pular'));
      await tester.pumpAndSettle();

      final db = await container.read(databaseProvider.future);
      expect(find.widgetWithText(FilledButton, 'Confirmar'), findsOneWidget);
      expect(db.readAllDays().expand((day) => day.entries), isEmpty);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'Confirmar'), findsNothing);
      expect(db.readAllDays().expand((day) => day.entries), isEmpty);
    },
  );
}
