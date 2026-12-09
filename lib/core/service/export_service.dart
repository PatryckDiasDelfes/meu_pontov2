import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../domain/enums.dart';
import '../domain/models.dart';
import '../domain/time_calculation_service.dart';
import '../extensions/duration_format.dart';

class ExportService {
  const ExportService(this.calc);

  final TimeCalculationService calc;

  Future<void> shareCsv({
    required List<WorkDay> days,
    required UserSettings settings,
    required String title,
  }) async {
    final rows = <List<String>>[
      [
        'Data',
        'Entrada',
        'Saída intervalo',
        'Retorno',
        'Saída',
        'Horas trabalhadas',
        'Saldo',
        'Status',
        'Observação',
      ],
    ];
    for (final day in days) {
      final bal = calc.dailyBalance(day, settings);
      rows.add([
        day.date.asBrDate,
        day.entryOf(TimeEntryType.clockIn)?.dateTime.asBrTime ?? '',
        day.entryOf(TimeEntryType.breakStart)?.dateTime.asBrTime ?? '',
        day.entryOf(TimeEntryType.breakEnd)?.dateTime.asBrTime ?? '',
        day.entryOf(TimeEntryType.clockOut)?.dateTime.asBrTime ?? '',
        bal.worked.asHoursMinutes,
        bal.balance.asSignedHoursMinutes,
        day.status.labelPt,
        day.note ?? '',
      ]);
    }
    final csv = const ListToCsvConverter().convert(rows);
    final file = XFile.fromData(
      utf8.encode(csv),
      mimeType: 'text/csv',
      name: '$title.csv',
    );
    await Share.shareXFiles([file], subject: title);
  }

  Future<void> sharePdf({
    required List<WorkDay> days,
    required UserSettings settings,
    required String title,
    required Duration monthBank,
    required Duration totalBank,
  }) async {
    final doc = pw.Document();
    final monthLabel = title;
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Text(
            'Espelho de ponto — $monthLabel',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            'Controle pessoal · dados locais · gerado em ${DateTime.now().asBrDateTime}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headers: const [
              'Data',
              'Ent.',
              'Int.',
              'Ret.',
              'Saí.',
              'Trab.',
              'Saldo',
              'Status',
            ],
            data: [
              for (final day in days)
                [
                  day.date.asBrDate,
                  day.entryOf(TimeEntryType.clockIn)?.dateTime.asBrTime ?? '-',
                  day.entryOf(TimeEntryType.breakStart)?.dateTime.asBrTime ??
                      '-',
                  day.entryOf(TimeEntryType.breakEnd)?.dateTime.asBrTime ?? '-',
                  day.entryOf(TimeEntryType.clockOut)?.dateTime.asBrTime ?? '-',
                  calc.dailyBalance(day, settings).worked.asHoursMinutes,
                  calc.dailyBalance(day, settings).balance.asSignedHoursMinutes,
                  day.status.labelPt,
                ],
            ],
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
            ),
            cellStyle: const pw.TextStyle(fontSize: 8),
            cellAlignment: pw.Alignment.centerLeft,
          ),
          pw.SizedBox(height: 16),
          pw.Text('Banco do mês: ${monthBank.asSignedHoursMinutes}'),
          pw.Text('Banco acumulado: ${totalBank.asSignedHoursMinutes}'),
          pw.SizedBox(height: 24),
          pw.Text('Observações:'),
          for (final day in days.where((d) => (d.note ?? '').isNotEmpty))
            pw.Text('${day.date.asBrDate}: ${day.note}'),
          pw.SizedBox(height: 40),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Assinatura: ________________'),
              pw.Text('Data: ____/____/________'),
            ],
          ),
        ],
      ),
    );
    final bytes = await doc.save();
    final file = XFile.fromData(
      bytes,
      mimeType: 'application/pdf',
      name: '$title.pdf',
    );
    await Share.shareXFiles([file], subject: title);
  }

  String monthTitle(int year, int month) {
    final label = DateFormat(
      'MMMM yyyy',
      'pt_BR',
    ).format(DateTime(year, month));
    return '${label[0].toUpperCase()}${label.substring(1)}';
  }
}
