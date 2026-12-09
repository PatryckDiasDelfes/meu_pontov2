import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/domain/enums.dart';
import '../../core/domain/models.dart';
import '../../core/providers/app_providers.dart';
import '../home/punch_confirm_sheet.dart';
import '../home/quick_punch.dart';

class WidgetPunchScreen extends ConsumerStatefulWidget {
  const WidgetPunchScreen({super.key});

  static const location = '/widget-punch';

  @override
  ConsumerState<WidgetPunchScreen> createState() => _WidgetPunchScreenState();
}

class _WidgetPunchScreenState extends ConsumerState<WidgetPunchScreen> {
  bool _saving = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => setState(() {}));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _confirm(WorkDay? displayed, TimeEntryType type) async {
    if (_saving) return;
    final db = ref.read(databaseProvider).valueOrNull;
    if (db == null) return;
    final now = DateTime.now();
    final latest = punchDayFor(
      db.dayByDate,
      now,
      allowOvernight: db.readSettings().allowOvernight,
    );
    if (latest?.id != displayed?.id ||
        (latest?.phase ?? PunchPhase.needClockIn).entryType != type) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('A próxima batida mudou. Confira a ação atual.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    final saved = await submitPunch(context, ref, type: type, at: now);
    if (!mounted) return;
    if (saved) {
      context.go('/home');
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final days = ref.watch(workDaysProvider);
    final db = ref.watch(databaseProvider);
    final loading = settings.isLoading || db.isLoading || days.isLoading;
    final allowOvernight = settings.valueOrNull?.allowOvernight ?? false;
    final database = db.valueOrNull;
    final day = database == null
        ? null
        : punchDayFor(
            database.dayByDate,
            DateTime.now(),
            allowOvernight: allowOvernight,
          );
    final type = (day?.phase ?? PunchPhase.needClockIn).entryType;

    final Widget content;
    if (loading) {
      content = const Center(child: CircularProgressIndicator());
    } else if (settings.hasError || db.hasError || days.hasError) {
      content = const Center(
        child: Text('Não foi possível carregar a jornada.'),
      );
    } else if (type == null) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('A jornada já está concluída.'),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => context.go('/home'),
            child: const Text('Ir para Hoje'),
          ),
        ],
      );
    } else {
      content = PunchConfirmation(
        type: type,
        saving: _saving,
        onConfirm: _saving ? null : () => _confirm(day, type),
        onCancel: _saving ? null : () => context.go('/home'),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Registrar ponto')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
