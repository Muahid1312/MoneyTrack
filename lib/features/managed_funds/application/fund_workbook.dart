import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import '../../../core/utils/money.dart';
import '../../../data/repositories/managed_fund_repository.dart';
import '../domain/managed_fund.dart';

/// Minimal OOXML workbook with explicit text cells (never user formulas).
class _Formula {
  const _Formula(this.expression, this.cached);
  final String expression;
  final num cached;
}

abstract final class FundWorkbook {
  static String _xml(String s) => s.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '').replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');
  static String _sheet(List<List<Object>> rows, {bool filter = false, bool chart = false}) {
    final body = StringBuffer();
    for (var i = 0; i < rows.length; i++) {
      body.write('<row r="${i+1}"${i == 0 ? ' ht="25" customHeight="1"' : ''}>');
      for (var j = 0; j < rows[i].length; j++) {
        final value = rows[i][j];
        final ref = '${String.fromCharCode(65+j)}${i+1}';
        final style = i == 0 ? 1 : value is int ? 3 : value is num || value is _Formula ? 2 : 0;
        body.write(value is _Formula ? '<c r="$ref" s="$style"><f>${_xml(value.expression)}</f><v>${value.cached}</v></c>' : value is num
          ? '<c r="$ref" s="$style"><v>$value</v></c>'
          : '<c r="$ref" s="$style" t="inlineStr"><is><t xml:space="preserve">${_xml(value.toString())}</t></is></c>');
      }
      body.write('</row>');
    }
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews><cols><col min="1" max="1" width="30" customWidth="1"/><col min="2" max="2" width="38" customWidth="1"/><col min="3" max="9" width="22" customWidth="1"/></cols><sheetData>$body</sheetData>${filter ? '<autoFilter ref="A1:${String.fromCharCode(64+rows.first.length)}${rows.length}"/>' : ''}${chart ? '<drawing xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" r:id="rId1"/>' : ''}</worksheet>';
  }

  static Uint8List build(ManagedFundDetail detail) {
    final l = detail.ledger;
    final f = l.fund;
    num amount(int n) => num.parse(Money.plain(n, f.currency));
    final summary = <List<Object>>[
      ['MoneyTrack | Fund statement', f.currency.code],
      ['Fund', f.name], ['Provider', f.provider], ['Status', f.status.name],
      ['Total received', amount(l.received)], ['Net expenses', amount(l.expenses)],
      ['Entrusted cash', amount(l.cash)], ['Outstanding advances', amount(l.outstanding)],
      ['Available to return', amount(l.netReturnable)], ['Shortfall', amount(l.shortfall)],
    ];
    final transactions = <List<Object>>[['Date','Record','Type','Party','Cash portion','Personal portion','Reversed','Linked record','Running cash']];
    final items = <List<Object>>[['Date','Item','Category','Amount','Record']];
    final categories = <String,int>{};
    final running = ManagedLedger(f);
    for (final e in l.events) {
      running.apply(e);
      final date = e.date.toIso8601String();
      transactions.add([date,e.id,e.kind.name,e.party,amount(e.cash),amount(e.personal),l.reversed(e.id)?'Yes':'No',e.target ?? '',amount(running.cash)]);
      if (l.reversed(e.id)) continue;
      if (e.kind == FundEventKind.purchase) {
        for (final item in detail.items[e.id] ?? const <PurchaseLine>[]) {
          final category = item.category.isEmpty ? 'Uncategorized' : item.category;
          items.add([date,item.name,category,amount(item.total),e.id]);
          categories.update(category,(v)=>v+item.total,ifAbsent:()=>item.total);
        }
      } else if (e.kind == FundEventKind.refund) {
        items.add([date,'Merchant refund','Refund adjustments',amount(-e.total),e.id]);
        categories.update('Refund adjustments',(v)=>v-e.total,ifAbsent:()=>-e.total);
      }
    }
    final breakdown = <List<Object>>[['Category','Net amount'],for(final e in categories.entries)[e.key,amount(e.value)],['Ledger net expense',_Formula(categories.isEmpty ? '0' : 'SUM(B2:B${categories.length+1})',amount(l.expenses))]];
    summary[5][1] = _Formula("SUM('Purchase Items'!D2:D${items.length < 2 ? 2 : items.length})", amount(l.expenses));
    final sheets = [summary,transactions,items,breakdown];
    final names = ['Summary','Transactions','Purchase Items','Category Breakdown'];
    final archive = Archive();
    void add(String path,String data) {final bytes=utf8.encode(data);archive.addFile(ArchiveFile(path,bytes.length,bytes));}
    const ns='http://schemas.openxmlformats.org';
    final hasChart = categories.isNotEmpty;
    add('[Content_Types].xml','<Types xmlns="$ns/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>${List.generate(sheets.length,(i)=>'<Override PartName="/xl/worksheets/sheet${i+1}.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>').join()}${hasChart ? '<Override PartName="/xl/drawings/drawing1.xml" ContentType="application/vnd.openxmlformats-officedocument.drawing+xml"/><Override PartName="/xl/charts/chart1.xml" ContentType="application/vnd.openxmlformats-officedocument.drawingml.chart+xml"/>' : ''}</Types>');
    add('_rels/.rels','<Relationships xmlns="$ns/package/2006/relationships"><Relationship Id="rId1" Type="$ns/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>');
    add('xl/workbook.xml','<workbook xmlns="$ns/spreadsheetml/2006/main" xmlns:r="$ns/officeDocument/2006/relationships"><bookViews><workbookView/></bookViews><sheets>${List.generate(names.length,(i)=>'<sheet name="${names[i]}" sheetId="${i+1}" r:id="rId${i+1}"/>').join()}</sheets></workbook>');
    add('xl/_rels/workbook.xml.rels','<Relationships xmlns="$ns/package/2006/relationships">${List.generate(sheets.length,(i)=>'<Relationship Id="rId${i+1}" Type="$ns/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet${i+1}.xml"/>').join()}<Relationship Id="rId5" Type="$ns/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>');
    add('xl/styles.xml','<styleSheet xmlns="$ns/spreadsheetml/2006/main"><fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><color rgb="FFFFFFFF"/><sz val="11"/><name val="Calibri"/></font></fonts><fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="FF183D32"/><bgColor indexed="64"/></patternFill></fill></fills><borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="4"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFill="1" applyFont="1"/><xf numFmtId="4" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/><xf numFmtId="1" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/></cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>');
    for(var i=0;i<sheets.length;i++){add('xl/worksheets/sheet${i+1}.xml',_sheet(sheets[i], filter: i == 1 || i == 2, chart: i == 3 && hasChart));}
    if (hasChart) {
      final end = categories.length + 1;
      add('xl/worksheets/_rels/sheet4.xml.rels','<Relationships xmlns="$ns/package/2006/relationships"><Relationship Id="rId1" Type="$ns/officeDocument/2006/relationships/drawing" Target="../drawings/drawing1.xml"/></Relationships>');
      add('xl/drawings/_rels/drawing1.xml.rels','<Relationships xmlns="$ns/package/2006/relationships"><Relationship Id="rId1" Type="$ns/officeDocument/2006/relationships/chart" Target="../charts/chart1.xml"/></Relationships>');
      add('xl/drawings/drawing1.xml','<xdr:wsDr xmlns:xdr="$ns/drawingml/2006/spreadsheetDrawing" xmlns:a="$ns/drawingml/2006/main" xmlns:r="$ns/officeDocument/2006/relationships"><xdr:twoCellAnchor><xdr:from><xdr:col>3</xdr:col><xdr:colOff>0</xdr:colOff><xdr:row>1</xdr:row><xdr:rowOff>0</xdr:rowOff></xdr:from><xdr:to><xdr:col>10</xdr:col><xdr:colOff>0</xdr:colOff><xdr:row>20</xdr:row><xdr:rowOff>0</xdr:rowOff></xdr:to><xdr:graphicFrame macro=""><xdr:nvGraphicFramePr><xdr:cNvPr id="2" name="Expense chart"/><xdr:cNvGraphicFramePr/></xdr:nvGraphicFramePr><xdr:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/></xdr:xfrm><a:graphic><a:graphicData uri="$ns/drawingml/2006/chart"><c:chart xmlns:c="$ns/drawingml/2006/chart" r:id="rId1"/></a:graphicData></a:graphic></xdr:graphicFrame><xdr:clientData/></xdr:twoCellAnchor></xdr:wsDr>');
      final labels = categories.keys.toList();
      final values = categories.values.toList();
      add('xl/charts/chart1.xml','<c:chartSpace xmlns:c="$ns/drawingml/2006/chart" xmlns:a="$ns/drawingml/2006/main"><c:chart><c:plotArea><c:layout/><c:barChart><c:barDir val="bar"/><c:grouping val="clustered"/><c:ser><c:idx val="0"/><c:order val="0"/><c:tx><c:v>Net expenses (${f.currency.code})</c:v></c:tx><c:spPr><a:solidFill><a:srgbClr val="183D32"/></a:solidFill></c:spPr><c:cat><c:strRef><c:f>\'Category Breakdown\'!\$A\$2:\$A\$end</c:f><c:strCache><c:ptCount val="${labels.length}"/>${List.generate(labels.length,(i)=>'<c:pt idx="$i"><c:v>${_xml(labels[i])}</c:v></c:pt>').join()}</c:strCache></c:strRef></c:cat><c:val><c:numRef><c:f>\'Category Breakdown\'!\$B\$2:\$B\$end</c:f><c:numCache><c:formatCode>General</c:formatCode><c:ptCount val="${values.length}"/>${List.generate(values.length,(i)=>'<c:pt idx="$i"><c:v>${amount(values[i])}</c:v></c:pt>').join()}</c:numCache></c:numRef></c:val></c:ser><c:axId val="10"/><c:axId val="20"/></c:barChart><c:catAx><c:axId val="10"/><c:scaling><c:orientation val="minMax"/></c:scaling><c:axPos val="l"/><c:crossAx val="20"/><c:crosses val="autoZero"/></c:catAx><c:valAx><c:axId val="20"/><c:scaling><c:orientation val="minMax"/></c:scaling><c:axPos val="b"/><c:crossAx val="10"/><c:crosses val="autoZero"/></c:valAx></c:plotArea><c:plotVisOnly val="1"/></c:chart></c:chartSpace>');
    }
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }
}
