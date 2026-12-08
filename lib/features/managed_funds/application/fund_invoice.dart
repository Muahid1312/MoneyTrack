import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:intl/intl.dart';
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
    String money(int n) => '${NumberFormat('#,##0.00', 'en_US').format(num.parse(Money.plain(n, fund.currency)))} ${fund.currency.code}';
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
    pw.Widget metric(String title, int amount, String bg, String ink) => pw.Expanded(child: pw.Container(
      margin: const pw.EdgeInsets.only(right: 5), padding: const pw.EdgeInsets.all(9),
      decoration: pw.BoxDecoration(color: PdfColor.fromHex(bg), borderRadius: const pw.BorderRadius.all(pw.Radius.circular(7))),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(title, style: pw.TextStyle(fontSize: 8, color: PdfColor.fromHex(ink))),
        pw.SizedBox(height: 6),
        pw.Text(money(amount), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex(ink))),
      ]),
    ));
    final ticketHeight = (85.0 + rows.length * 9.0).clamp(110.0, 220.0).toDouble();
    doc.addPage(pw.MultiPage(
      pageFormat: mini ? PdfPageFormat(80 * PdfPageFormat.mm, ticketHeight * PdfPageFormat.mm) : PdfPageFormat.a4,
      margin: pw.EdgeInsets.all(mini ? 10 : 32),
      maxPages: 1000,
      header: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Text('MoneyTrack', textAlign: pw.TextAlign.center, style: pw.TextStyle(color: green, fontSize: mini ? 17 : 26, fontWeight: pw.FontWeight.bold)),
        pw.Text(mini ? 'EXPENSE INVOICE' : 'FINANCIAL INVOICE', textAlign: pw.TextAlign.center, style: pw.TextStyle(color: green, fontSize: mini ? 9 : 12)),
        pw.Text('Your Money. Your Control.', textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 8)),
        pw.Divider(color: green),
      ]),
      footer: (c) => pw.Text('MoneyTrack | ${c.pageNumber} / ${c.pagesCount}', textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 8)),
      build: (_) => [
        if (mini) label('Reference', 'MT-FND-${fund.id}'),
        pw.Text(fund.name, style: pw.TextStyle(fontSize: mini ? 12 : 19, fontWeight: pw.FontWeight.bold)),
        if (!mini) ...[
          label('Fund reference', 'MT-FND-${fund.id}'),
          label('Provided by', fund.provider),
          label('Status', fund.status.name),
          label('Opened', fund.opened.toIso8601String().split('T').first),
          pw.SizedBox(height: 10),
          pw.Row(children: [metric('Total received', ledger.received, '#E8F4ED', '#185B3B'), metric('Total expenses', ledger.expenses, '#FCEDE9', '#963F30'), metric('Available to return', ledger.netReturnable, '#E8EFF9', '#254E80')]),
          pw.SizedBox(height: 8),
          pw.Container(decoration: pw.BoxDecoration(color: PdfColor.fromHex('#EFF5F1'), borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8))), padding: const pw.EdgeInsets.all(12), child: pw.Column(children: [
            label('Outstanding reimbursement', money(ledger.outstanding)),
            pw.Divider(),
            label('Entrusted cash', money(ledger.cash)),
          ])),
        ],
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          headers: [if (!mini) 'Date', 'Item', 'Amount'],
          data: rows,
          border: pw.TableBorder(horizontalInside: pw.BorderSide(color: PdfColor.fromHex('#DDE6E1'), width: 0.5)),
          cellPadding: pw.EdgeInsets.symmetric(horizontal: 7, vertical: mini ? 5 : 8),
          oddRowDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F6F9F7')),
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
