import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ui/meu_ponto_app_bar.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/extensions/duration_format.dart';
import '../../core/providers/app_providers.dart';
import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';
import '../../ui/outlined_tile.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String failure) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on FormatException catch (error) {
      _message(
        error.source == null
            ? error.message
            : 'O arquivo não contém um backup JSON válido.',
      );
    } catch (_) {
      _message(failure);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _export() async {
    final db = await ref.read(databaseProvider.future);
    final data = db.exportBackup();
    final bytes = utf8.encode(const JsonEncoder.withIndent('  ').convert(data));
    final date = DateTime.now().asBrDate.replaceAll('/', '-');
    final fileName = 'meu-ponto-backup-$date.json';
    final file = XFile.fromData(bytes, mimeType: 'application/json');
    if (!mounted) return;
    final result = await Share.shareXFiles(
      [file],
      fileNameOverrides: [fileName],
      subject: 'Backup Meu Ponto',
    );
    if (result.status != ShareResultStatus.dismissed) {
      await db.addAudit('backup_exported');
    }
  }

  Future<void> _import() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json'],
      withData: true,
    );
    if (result == null || result.files.isEmpty || !mounted) return;
    final bytes = result.files.first.bytes;
    if (bytes == null)
      throw const FormatException('Não foi possível ler o arquivo.');
    final data = jsonDecode(utf8.decode(bytes));
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Selecione um backup JSON do Meu Ponto.');
    }
    final db = await ref.read(databaseProvider.future);
    final preview = await db.previewBackup(data);
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restaurar backup?'),
        content: Text(
          '${preview.months} meses · ${preview.records} dias\n'
          'Último registro: ${preview.lastRecord?.asBrDate ?? '—'}\n\n'
          'A restauração substituirá os dados atuais deste aparelho.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await db.restoreBackup(data);
    if (!mounted) return;
    await ref.read(settingsProvider.notifier).reload();
    if (!mounted) return;
    await ref.read(workDaysProvider.notifier).refresh();
    _message('Backup restaurado.');
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ChromeScope(
      top: colors.background,
      bottom: colors.background,
      child: Scaffold(
        appBar: meuPontoAppBar(context, title: 'Backup'),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            AppReveal(
              index: 0,
              child: Text(
                'Tudo fica no aparelho. Exporte um arquivo para guardar ou transferir.',
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(color: colors.muted),
              ),
            ),
            const SizedBox(height: 16),
            AppReveal(
              index: 1,
              child: OutlinedTile(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                              _export,
                              'Não foi possível exportar o backup.',
                            ),
                      child: const Text('Exportar backup'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                              _import,
                              'Não foi possível restaurar o backup.',
                            ),
                      child: const Text('Importar backup'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
