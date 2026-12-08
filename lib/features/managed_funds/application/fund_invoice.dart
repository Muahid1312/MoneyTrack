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
    final muted = PdfColor.fromHex('#63746C');
    final green = PdfColor.fromHex('#183D32');
    final generated = DateTime.now().toIso8601String().split('T').first;
    final reference = 'MT-FND-${fund.id.toString().padLeft(6, '0')}';
    pw.Widget brand() => pw.Row(mainAxisAlignment: mini ? pw.MainAxisAlignment.center : pw.MainAxisAlignment.start, children: [
      pw.Container(width: 32, height: 32, padding: const pw.EdgeInsets.all(5), decoration: pw.BoxDecoration(color: green, borderRadius: const pw.BorderRadius.all(pw.Radius.circular(7))), child: pw.Container(decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.white, width: 1.4), borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4))), alignment: pw.Alignment.centerRight, child: pw.Container(width: 9, height: 7, decoration: pw.BoxDecoration(color: PdfColors.white, borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2)))))),
      pw.SizedBox(width: 8), pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [pw.Text('MoneyTrack', style: pw.TextStyle(color: green, fontSize: mini ? 17 : 23, fontWeight: pw.FontWeight.bold)), pw.Text('Your Money. Your Control.', style: pw.TextStyle(color: muted, fontSize: 7))]),
    ]);
    String money(int n) => '${NumberFormat('#,##0.00', 'en_US').format(num.parse(Money.plain(n, fund.currency)))} ${fund.currency.code}';
    pw.Widget label(String name, String value) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(children: [
        pw.Expanded(child: pw.Text(name)),
        pw.Expanded(child: pw.Text(value, textAlign: pw.TextAlign.right, style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
      ]),
    );
    final purchases = ledger.events.where((e) => e.kind == FundEventKind.purchase && !ledger.reversed(e.id));
    final rows = <List<String>>[
      for (final event in purchases)
        for (final item in detail.items[event.id] ?? const <PurchaseLine>[])
          [if (!mini) event.date.toIso8601String().split('T').first, item.name, if (!mini) item.category, if (!mini) 'Purchase', money(item.total)],
      for (final event in ledger.events.where((e) => e.kind == FundEventKind.refund && !ledger.reversed(e.id)))
        [if (!mini) event.date.toIso8601String().split('T').first, 'Refund #${event.target}', if (!mini) '-', if (!mini) 'Refund', money(-event.total)],
    ];
    pw.Widget metric(String title, int amount, String bg, String ink) => pw.Expanded(child: pw.Container(
      margin: const pw.EdgeInsets.only(right: 5), padding: const pw.EdgeInsets.all(9),
      decoration: pw.BoxDecoration(color: PdfColor.fromHex(bg), borderRadius: const pw.BorderRadius.all(pw.Radius.circular(7))),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(title, style: pw.TextStyle(fontSize: 8, color: PdfColor.fromHex(ink))),
        pw.SizedBox(height: 6),
        pw.Text(money(amount), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex(ink))),
      ]),
    ));
    pw.Widget ticketEdge() => pw.Row(children: List.generate(18, (_) => pw.Expanded(child: pw.Container(height: 3, margin: const pw.EdgeInsets.symmetric(horizontal: 2), decoration: pw.BoxDecoration(color: PdfColor.fromHex('#DDE6E1'), borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2)))))));
    if (mini) {
      // A continuous receipt uses a single page whose height is measured
      // by the PDF layout engine, rather than estimated from row count.
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat(80 * PdfPageFormat.mm, double.infinity),
        margin: const pw.EdgeInsets.all(10),
        build: (_) => pw.Column(
          mainAxisSize: pw.MainAxisSize.min,
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            ticketEdge(), pw.SizedBox(height: 8), brand(),
            pw.SizedBox(height: 12),
            pw.Container(
              color: green, padding: const pw.EdgeInsets.all(8),
              child: pw.Text('EXPENSE INVOICE', textAlign: pw.TextAlign.center,
                style: pw.TextStyle(color: PdfColors.white, fontSize: 11, fontWeight: pw.FontWeight.bold)),
            ),
            pw.SizedBox(height: 8),
            label('Date', generated), label('Reference', reference),
            pw.SizedBox(height: 8),
            pw.TableHelper.fromTextArray(
              headers: ['Item', 'Amount'],
              data: rows,
              border: pw.TableBorder(horizontalInside: pw.BorderSide(color: PdfColor.fromHex('#DDE6E1'), width: 0.5)),
              headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#EFF5F1')),
              headerStyle: pw.TextStyle(color: green, fontWeight: pw.FontWeight.bold, fontSize: 9),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 6),
              cellAlignments: {1: pw.Alignment.centerRight},
              columnWidths: {0: const pw.FlexColumnWidth(3), 1: const pw.FlexColumnWidth(2)},
            ),
            pw.SizedBox(height: 10),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(color: PdfColor.fromHex('#E4F1E8'), borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6))),
              child: pw.Column(children: [
                pw.Text('TOTAL EXPENSE', style: pw.TextStyle(color: green, fontSize: 9, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 5),
                pw.Text(money(ledger.expenses), style: pw.TextStyle(color: green, fontSize: 18, fontWeight: pw.FontWeight.bold)),
              ]),
            ),
            pw.SizedBox(height: 12),
            pw.Text('Generated by MoneyTrack', textAlign: pw.TextAlign.center, style: pw.TextStyle(color: muted, fontSize: 8)),
            pw.SizedBox(height: 8), ticketEdge(),
          ],
        ),
      ));
      return doc.save();
    }
    final ticketHeight = (145.0 + rows.fold<double>(0, (height, row) => height + 9.0 + (row.first.length ~/ 18) * 4.5)).clamp(160.0, 4500.0).toDouble();
    doc.addPage(pw.MultiPage(
      pageFormat: mini ? PdfPageFormat(80 * PdfPageFormat.mm, ticketHeight * PdfPageFormat.mm) : PdfPageFormat.a4,
      margin: pw.EdgeInsets.all(mini ? 10 : 32),
      maxPages: 1000,
      header: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        if (mini) ...[
          ticketEdge(), pw.SizedBox(height: 8), brand(), pw.SizedBox(height: 10),
          pw.Container(color: green, padding: const pw.EdgeInsets.all(7), child: pw.Text('EXPENSE INVOICE', textAlign: pw.TextAlign.center, style: pw.TextStyle(color: PdfColors.white, fontSize: 11, fontWeight: pw.FontWeight.bold))),
        ] else pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          brand(), pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            pw.Text('FINANCIAL INVOICE', style: pw.TextStyle(color: green, fontSize: 15, fontWeight: pw.FontWeight.bold)),
            pw.Text(reference, style: pw.TextStyle(color: muted, fontSize: 9)),
          ]),
        ]),
        pw.SizedBox(height: 10),
        pw.Divider(color: green),
      ]),
      footer: (c) => pw.Column(children: [pw.Divider(color: PdfColor.fromHex('#DDE6E1')), pw.Text('Generated by MoneyTrack', style: pw.TextStyle(color: green, fontSize: 9, fontWeight: pw.FontWeight.bold)), pw.Text('$generated  |  ${c.pageNumber} / ${c.pagesCount}', style: pw.TextStyle(color: muted, fontSize: 7)), if (mini) ...[pw.SizedBox(height: 5), ticketEdge()]]),
      build: (_) => [
        if (mini) ...[label('Reference', reference), label('Date', generated)],
        if (!mini) pw.Text('FUND REPORT / MANAGED FUNDS', style: pw.TextStyle(color: muted, fontSize: 9)),
        pw.Text(fund.name, style: pw.TextStyle(fontSize: mini ? 12 : 19, fontWeight: pw.FontWeight.bold)),
        if (!mini) ...[
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColor.fromHex('#DDE6E1')), borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8))),
            child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Expanded(child: pw.Column(children: [label('Fund reference', reference), label('Provided by', fund.provider), label('Status', fund.status.name)])),
              pw.SizedBox(width: 18),
              pw.Expanded(child: pw.Column(children: [label('Opened', fund.opened.toIso8601String().split('T').first), label('Report through', generated), label('Currency', fund.currency.code)])),
            ]),
          ),
          pw.SizedBox(height: 10),
          pw.Row(children: [metric('Opening balance', 0, '#F0F3F2', '#43564D'), metric('Total received', ledger.received, '#E8F4ED', '#185B3B'), metric('Total expenses', ledger.expenses, '#FCEDE9', '#963F30'), metric('Available to return', ledger.netReturnable, '#E8EFF9', '#254E80')]),
          pw.SizedBox(height: 8),
          pw.Container(decoration: pw.BoxDecoration(color: PdfColor.fromHex('#EFF5F1'), borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8))), padding: const pw.EdgeInsets.all(12), child: pw.Column(children: [
            label('Outstanding reimbursement', money(ledger.outstanding)),
            pw.Divider(),
            label('Entrusted cash', money(ledger.cash)),
          ])),
        ],
        pw.SizedBox(height: 12),
        if (!mini) ...[pw.Text('PURCHASE & REFUND DETAILS', style: pw.TextStyle(color: green, fontSize: 10, fontWeight: pw.FontWeight.bold)), pw.SizedBox(height: 7)],
        pw.TableHelper.fromTextArray(
          headers: [if (!mini) 'Date', 'Item', if (!mini) 'Category', if (!mini) 'Type', 'Amount'],
          data: rows,
          border: pw.TableBorder(horizontalInside: pw.BorderSide(color: PdfColor.fromHex('#DDE6E1'), width: 0.5)),
          cellPadding: pw.EdgeInsets.symmetric(horizontal: 7, vertical: mini ? 5 : 8),
          oddRowDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F6F9F7')),
          headerDecoration: pw.BoxDecoration(color: green),
          headerStyle: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: mini ? 8 : 10),
          cellStyle: pw.TextStyle(fontSize: mini ? 8 : 10),
          cellAlignments: {mini ? 1 : 4: pw.Alignment.centerRight},
          columnWidths: mini ? {0: const pw.FlexColumnWidth(3), 1: const pw.FlexColumnWidth(2)} : {0: const pw.FlexColumnWidth(2), 1: const pw.FlexColumnWidth(3), 2: const pw.FlexColumnWidth(2), 3: const pw.FlexColumnWidth(1.5), 4: const pw.FlexColumnWidth(2.5)},
        ),
        pw.Divider(color: green),
        if (!mini) pw.Text('EXPENSE SUMMARY', style: pw.TextStyle(color: green, fontSize: 10, fontWeight: pw.FontWeight.bold)),
        pw.Container(padding: const pw.EdgeInsets.all(8), decoration: pw.BoxDecoration(color: PdfColor.fromHex('#E4F1E8'), borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5))), child: label('TOTAL EXPENSE', money(ledger.expenses))),
        if (!mini) ...[
          pw.SizedBox(height: 12),
          pw.Text('NOTES', style: pw.TextStyle(color: green, fontSize: 10, fontWeight: pw.FontWeight.bold)),
          if (fund.notes.isNotEmpty) pw.Text(fund.notes, style: const pw.TextStyle(fontSize: 9)),
          if (fund.purpose.isNotEmpty) pw.Text(fund.purpose, style: const pw.TextStyle(fontSize: 9)),
          pw.SizedBox(height: 4),
        ],
        if (!mini) pw.Text('Generated ${DateTime.now().toIso8601String().split('T').first}. Expenses are net of merchant refunds; reimbursements are not additional expenses.', style: const pw.TextStyle(fontSize: 8)),
      ],
    ));
    return doc.save();
  }
}
