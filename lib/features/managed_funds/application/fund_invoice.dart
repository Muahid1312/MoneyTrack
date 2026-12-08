import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../core/utils/money.dart';
import '../../../data/repositories/managed_fund_repository.dart';
import '../domain/managed_fund.dart';

/// Read-only export of the existing ledger; never recalculates cash balances.
abstract final class FundInvoice {
  static Future<Uint8List> pdf(ManagedFundDetail detail, {bool mini = false}) async {
    final ledger = detail.ledger;
    final fund = ledger.fund;
    final regular = pw.Font.ttf(await rootBundle.load('assets/report_fonts/DejaVuSans.ttf'));
    final bold = pw.Font.ttf(await rootBundle.load('assets/report_fonts/DejaVuSans-Bold.ttf'));
    final arabic = pw.Font.ttf(await rootBundle.load('assets/report_fonts/NotoSansArabic-Regular.ttf'));
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: regular, bold: bold, fontFallback: [arabic]));
    final green = PdfColor.fromHex('#183D32');
    String money(int n) => '${Money.plain(n, fund.currency)} ${fund.currency.code}';
    pw.Widget label(String name, String value) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(children: [
        pw.Expanded(child: pw.Text(name)),
        pw.Text(value, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
      ]),
    );
    final purchases = ledger.events.where((e) => e.kind == FundEventKind.purchase && !ledger.reversed(e.id));
    final rows = <List<String>>[
      for (final event in purchases)
        for (final item in detail.items[event.id] ?? const <PurchaseLine>[])
          [if (!mini) event.date.toIso8601String().split('T').first, item.name, money(item.total)],
      for (final event in ledger.events.where((e) => e.kind == FundEventKind.refund && !ledger.reversed(e.id)))
        [if (!mini) event.date.toIso8601String().split('T').first, 'Refund #${event.target}', money(-event.total)],
    ];
    doc.addPage(pw.MultiPage(
      pageFormat: mini ? PdfPageFormat(80 * PdfPageFormat.mm, 220 * PdfPageFormat.mm) : PdfPageFormat.a4,
      margin: pw.EdgeInsets.all(mini ? 10 : 32),
      maxPages: 1000,
      header: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Text('MoneyTrack', textAlign: pw.TextAlign.center, style: pw.TextStyle(color: green, fontSize: mini ? 17 : 26, fontWeight: pw.FontWeight.bold)),
        pw.Text(mini ? 'EXPENSE TICKET' : 'MANAGED FUND STATEMENT', textAlign: pw.TextAlign.center, style: pw.TextStyle(color: green, fontSize: mini ? 9 : 12)),
        pw.Text('Your Money. Your Control.', textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 8)),
        pw.Divider(color: green),
      ]),
      footer: (c) => pw.Text('MoneyTrack | ${c.pageNumber} / ${c.pagesCount}', textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 8)),
      build: (_) => [
        pw.Text(fund.name, style: pw.TextStyle(fontSize: mini ? 12 : 19, fontWeight: pw.FontWeight.bold)),
        if (!mini) ...[
          label('Fund reference', 'MT-FND-${fund.id}'),
          label('Provided by', fund.provider),
          label('Status', fund.status.name),
          label('Opened', fund.opened.toIso8601String().split('T').first),
          pw.SizedBox(height: 10),
          pw.Container(decoration: pw.BoxDecoration(color: PdfColor.fromHex('#EFF5F1'), borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8))), padding: const pw.EdgeInsets.all(12), child: pw.Column(children: [
            label('Total received', money(ledger.received)),
            label('Net purchase expenses', money(ledger.expenses)),
            label('Outstanding reimbursement', money(ledger.outstanding)),
            label('Available to return', money(ledger.netReturnable)),
            pw.Divider(),
            label('Entrusted cash', money(ledger.cash)),
          ])),
        ],
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          headers: [if (!mini) 'Date', 'Item', 'Amount'],
          data: rows,
          headerDecoration: pw.BoxDecoration(color: green),
          headerStyle: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: mini ? 8 : 10),
          cellStyle: pw.TextStyle(fontSize: mini ? 8 : 10),
          cellAlignments: {mini ? 1 : 2: pw.Alignment.centerRight},
          columnWidths: mini ? {0: const pw.FlexColumnWidth(3), 1: const pw.FlexColumnWidth(2)} : {0: const pw.FlexColumnWidth(2), 1: const pw.FlexColumnWidth(5), 2: const pw.FlexColumnWidth(2)},
        ),
        pw.Divider(color: green),
        pw.Container(padding: const pw.EdgeInsets.all(8), decoration: pw.BoxDecoration(color: PdfColor.fromHex('#E4F1E8'), borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5))), child: label('TOTAL EXPENSE', money(ledger.expenses))),
        if (!mini) pw.Text('Generated ${DateTime.now().toIso8601String().split('T').first}. Expenses are net of merchant refunds; reimbursements are not additional expenses.', style: const pw.TextStyle(fontSize: 8)),
      ],
    ));
    return doc.save();
  }
}
