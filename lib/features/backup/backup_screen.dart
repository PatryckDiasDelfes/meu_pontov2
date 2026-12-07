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

class BackupScreen extends ConsumerWidget {
  const BackupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                      onPressed: () async {
                        final db = await ref.read(databaseProvider.future);
                        final data = db.exportBackup();
                        final bytes = utf8.encode(
                          const JsonEncoder.withIndent('  ').convert(data),
                        );
                        final file = XFile.fromData(
                          bytes,
                          mimeType: 'application/json',
                          name:
                              'meu-ponto-backup-${DateTime.now().asBrDate.replaceAll('/', '-')}.json',
                        );
                        await Share.shareXFiles([
                          file,
                        ], subject: 'Backup Meu Ponto');
                        await db.addAudit('backup_exported');
                      },
                      child: const Text('Exportar backup'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () async {
                        final result = await FilePicker.platform.pickFiles(
                          type: FileType.custom,
                          allowedExtensions: const ['json'],
                          withData: true,
                        );
                        if (result == null || result.files.isEmpty) return;
                        final bytes = result.files.first.bytes;
                        if (bytes == null) return;
                        final data =
                            jsonDecode(utf8.decode(bytes))
                                as Map<String, dynamic>;
                        final db = await ref.read(databaseProvider.future);
                        final preview = await db.previewBackup(data);
                        if (!context.mounted) return;
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Restaurar backup?'),
                            content: Text(
                              'Backup encontrado:\n'
                              '${preview.months} meses\n'
                              '${preview.records} registros\n'
                              'Último registro: ${preview.lastRecord?.asBrDate ?? '—'}\n\n'
                              'Os dados atuais poderão ser substituídos.',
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
                        if (ok != true) return;
                        await db.restoreBackup(data);
                        await ref.read(settingsProvider.notifier).reload();
                        await ref.read(workDaysProvider.notifier).refresh();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Backup restaurado.')),
                        );
                      },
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
