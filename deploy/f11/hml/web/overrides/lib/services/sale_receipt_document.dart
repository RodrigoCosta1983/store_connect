import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

// Read-only presentation of the historical sale. No Firebase, product lookup,
// sale command, stock mutation, receipt protocol or fiscal-number generation.
String _text(dynamic v) => v is String ? v.trim() : '';
Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : const {};
int? _cents(dynamic v) {
  if (v is! num || !v.isFinite || v < 0 || v * 100 > 9007199254740991) return null;
  final n = (v * 100).round();
  return (v * 100 - n).abs() < 0.00001 ? n : null;
}
int? _integer(dynamic v) => v is num && v.isFinite && v >= 0 && v <= 9007199254740991 && v == v.round() ? v.round() : null;
String receiptMoney(int? cents, {bool symbol = true}) => cents == null ? 'Não informado' :
  NumberFormat.currency(locale: 'pt_BR', symbol: symbol ? r'R$' : '', decimalDigits: 2).format(cents / 100).trim();

class ReceiptItem {
  final String description;
  final int? quantity, unitCents, totalCents;
  const ReceiptItem(this.description, this.quantity, this.unitCents, this.totalCents);
}
class ReceiptPayment {
  final String method;
  final int? amountCents;
  const ReceiptPayment(this.method, this.amountCents);
}
class ReceiptInstallment {
  final int? number, amountCents, paidCents;
  final DateTime? dueDate;
  const ReceiptInstallment(this.number, this.amountCents, this.paidCents, this.dueDate);
}
class SaleReceiptData {
  final String canonicalSaleId, storeName, legalName, phone, whatsapp, cnpj, ie, notes, customer, condition;
  final List<String> address, warnings;
  final List<ReceiptItem> items;
  final List<ReceiptPayment> payments;
  final List<ReceiptInstallment> installments;
  final int? totalCents, receivedCents, outstandingCents;
  final DateTime? saleDate;
  final bool pendingConfirmation;
  const SaleReceiptData._({required this.canonicalSaleId, required this.storeName, required this.legalName, required this.phone, required this.whatsapp, required this.cnpj, required this.ie,
    required this.notes, required this.customer, required this.condition, required this.address, required this.warnings,
    required this.items, required this.payments, required this.installments, required this.totalCents,
    required this.receivedCents, required this.outstandingCents, required this.saleDate, required this.pendingConfirmation});

  factory SaleReceiptData.fromRecords({required String saleId, required Map<String, dynamic> store,
      required Map<String, dynamic> sale, required DateTime? saleDate, bool pendingConfirmation = false}) {
    if (saleId.trim().isEmpty) throw const FormatException('Identificador original da venda ausente.');
    final fiscal = _map(store['perfilFiscal']);
    final registeredName = [_text(store['name']), _text(fiscal['nomeFantasia']), _text(fiscal['razaoSocial'])]
      .where((v) => v.isNotEmpty).toList();
    String cnpj = _text(fiscal['cnpj']);
    if (cnpj.isEmpty) cnpj = _text(store['document']);
    final digits = cnpj.replaceAll(RegExp(r'\D'), '');
    cnpj = digits.length == 14 ? '${digits.substring(0, 2)}.${digits.substring(2, 5)}.${digits.substring(5, 8)}/${digits.substring(8, 12)}-${digits.substring(12)}' : '';
    final street = [_text(fiscal['logradouro']), _text(fiscal['numero']), _text(fiscal['complemento'])].where((v) => v.isNotEmpty).join(', ');
    final city = [_text(fiscal['municipio']), _text(fiscal['uf'])].where((v) => v.isNotEmpty).join(' / ');
    final address = [street, [_text(fiscal['bairro']), city].where((v) => v.isNotEmpty).join(' - '),
      if (_text(fiscal['cep']).isNotEmpty) 'CEP ${_text(fiscal['cep'])}'].where((v) => v.isNotEmpty).toList();
    if (address.isEmpty && _text(store['endereco']).isNotEmpty) address.add(_text(store['endereco']));
    final items = <ReceiptItem>[];
    for (final raw in sale['products'] is List ? sale['products'] as List : const []) {
      final p = _map(raw), variant = _text(p['variantId']).isNotEmpty;
      final title = variant && _text(p['parentName']).isNotEmpty ? _text(p['parentName']) : _text(p['name']);
      final attributes = <String>[];
      if (variant && p['attributes'] is List) {
        for (final a in p['attributes'] as List) {
          final pair = _map(a);
          final label = _text(pair['attributeLabel']).isNotEmpty ? _text(pair['attributeLabel']) : _text(pair['attributeId']);
          final value = _text(pair['valueLabel']).isNotEmpty ? _text(pair['valueLabel']) : _text(pair['valueId']);
          if (label.isNotEmpty || value.isNotEmpty) attributes.add([label, value].where((v) => v.isNotEmpty).join(': '));
        }
      }
      final lines = [title.isEmpty ? 'Descrição não informada' : title,
        if (variant && attributes.isEmpty && _text(p['variantName']).isNotEmpty) _text(p['variantName']),
        ...attributes, if (_text(p['cod']).isNotEmpty) 'COD: ${_text(p['cod'])}'];
      final quantity = _integer(p['quantity']);
      final unit = _integer(p['unitPriceCents']) ?? _cents(p['price']);
      final calculated = quantity != null && unit != null && quantity * unit <= 9007199254740991 ? quantity * unit : null;
      items.add(ReceiptItem(lines.join('\n'), quantity, unit, _integer(p['subtotalCents']) ?? calculated));
    }
    final total = _integer(sale['totalCents']) ?? _cents(sale['totalAmount']);
    final method = _text(sale['paymentMethod']);
    final deferred = ['fiado', 'parcelado', 'a prazo', 'crediário'].contains(method.toLowerCase());
    final mixed = method.toLowerCase() == 'misto';
    final payments = <ReceiptPayment>[], warnings = <String>[];
    int? received = sale.containsKey('totalPaidAmount') ? _cents(sale['totalPaidAmount']) :
      sale.containsKey('paidAmount') ? _cents(sale['paidAmount']) : null;
    if (sale['payments'] is List && (sale['payments'] as List).isNotEmpty) {
      var sum = 0, valid = true;
      for (final raw in sale['payments'] as List) {
        final p = _map(raw), name = _text(p['method']), value = _integer(p['amountCents']);
        if (name.isEmpty || value == null) { valid = false; continue; }
        if (value > 0) { payments.add(ReceiptPayment(name, value)); sum += value; }
      }
      if (valid && sum <= 9007199254740991) {
        received ??= sum;
        if (sale['isPaid'] == true && total != null && sum != total) warnings.add('O detalhamento de pagamento difere do total registrado.');
      } else { warnings.add('Há dados de pagamento incompletos no registro original.'); }
    } else if (mixed) {
      warnings.add('Pagamento misto sem detalhamento dos meios no registro original.');
    } else if (deferred) {
      if (received != null && received > 0) payments.add(ReceiptPayment('Recebido (meio não detalhado)', received));
    } else if (method.isNotEmpty && method.toLowerCase() != 'não informado') {
      // Old fully-paid single-method documents may omit totalPaidAmount.
      // isPaid=true + stored total is the existing complete-payment contract.
      if (!sale.containsKey('totalPaidAmount') && !sale.containsKey('paidAmount') && sale['isPaid'] == true) received = total;
      payments.add(ReceiptPayment(method, received));
    }
    if (payments.isEmpty && !deferred && !mixed) warnings.add('Forma de pagamento não informada no registro original.');
    if (sale['isPaid'] == true && received != null && total != null && received != total) warnings.add('O valor recebido difere da indicação de quitação.');
    final installments = <ReceiptInstallment>[];
    for (final raw in sale['installments'] is List ? sale['installments'] as List : const []) {
      final p = _map(raw);
      installments.add(ReceiptInstallment(_integer(p['number']), _cents(p['amount']), _cents(p['paidAmount']), p['dueDate'] is DateTime ? p['dueDate'] as DateTime : null));
    }
    return SaleReceiptData._(canonicalSaleId: saleId, storeName: registeredName.isEmpty ? 'Nome da loja não informado' : registeredName.first,
      legalName: _text(fiscal['razaoSocial']), phone: _text(store['phone']).isNotEmpty ? _text(store['phone']) : _text(fiscal['telefone']), whatsapp: _text(store['whatsapp']),
      cnpj: cnpj, ie: _text(fiscal['inscricaoEstadual']), address: List.unmodifiable(address), notes: _text(sale['notes']),
      customer: _text(sale['customerName']), condition: deferred || mixed ? method : '', items: List.unmodifiable(items),
      payments: List.unmodifiable(payments), installments: List.unmodifiable(installments), warnings: List.unmodifiable(warnings),
      totalCents: total, receivedCents: received, outstandingCents: total != null && received != null && received <= total ? total - received : null,
      saleDate: saleDate, pendingConfirmation: pendingConfirmation);
  }
}

// A roll uses its measured content height, not a product-count estimate.
// No /UserUnit scaling: keep pages within a conservative 200-inch PDF ceiling.
const _maximumRollHeight = 14400.0;

class _RollNeedsPagination implements Exception {}

class _RollEnd extends pw.Widget {
  final void Function(PdfPage page, double bottom) onPaint;
  _RollEnd(this.onPaint);
  @override
  void layout(pw.Context context, pw.BoxConstraints constraints, {bool parentUsesSize = false}) {
    box = const PdfRect(0, 0, 0, 0);
  }
  @override
  void paint(pw.Context context) { super.paint(context); onPaint(context.page, box!.y); }
}

class _CompactRollPages extends pw.MultiPage {
  final double bottomMargin;
  final PdfPage? Function() endPage;
  final double? Function() endBottom;
  _CompactRollPages({required this.bottomMargin, required this.endPage, required this.endBottom,
    required super.pageFormat, required super.build, super.header,
    super.margin, super.theme, super.maxPages});
  @override
  void postProcess(pw.Document document) {
    super.postProcess(document);
    final page = endPage(), bottom = endBottom();
    if (page == null || bottom == null || page.annotations.isNotEmpty) return;
    final unused = bottom - bottomMargin;
    if (unused <= 0) return;
    // Shift the existing drawing intact, rather than scale fonts or crop text.
    // A leading content stream applies the translation to all following streams.
    final prefix = page.getGraphics();
    prefix.setTransform(prefix.getTransform()..translate(0.0, -unused));
    final stream = page.contents.removeLast();
    page.contents.insert(0, stream);
    page.pageFormat = page.pageFormat.copyWith(height: page.pageFormat.height - unused);
  }
}

class _MeasuredRollPage extends pw.Page {
  final double maximumHeight;
  _MeasuredRollPage({required this.maximumHeight, required super.pageFormat,
    required super.build, required super.margin, required super.theme});

  @override
  PdfPoint layout(pw.Widget child, pw.Context context, pw.BoxConstraints constraints,
      {bool parentUsesSize = false}) {
    final size = super.layout(child, context, constraints, parentUsesSize: parentUsesSize);
    if (!size.y.isFinite || size.y > maximumHeight) throw _RollNeedsPagination();
    return size;
  }
}

class SaleReceiptDocument {
  static Future<Uint8List> generate(SaleReceiptData data,
      {double? thermalWidthMm, PdfPageFormat? pageFormat}) async {
    if (thermalWidthMm != null && ![58, 80].contains(thermalWidthMm)) {
      throw const FormatException('Use bobina de 58 ou 80 mm.');
    }
    // A changed paper selection (e.g. A4 in the print dialog) is not an 80mm roll.
    if (thermalWidthMm != null && pageFormat != null && pageFormat.width.isFinite &&
        (pageFormat.width - thermalWidthMm * PdfPageFormat.mm).abs() > 2 * PdfPageFormat.mm) {
      return generate(data, pageFormat: pageFormat);
    }
    final thermal = thermalWidthMm != null, narrow = thermalWidthMm == 58;
    final fontSize = narrow ? 8.0 : thermal ? 9.0 : 10.5;
    final font = pw.Font.helvetica(), bold = pw.Font.helveticaBold();
    pw.Document document() => pw.Document(title: 'CUPOM DE VENDA', author: data.storeName,
      creator: 'Aplicativo: Store&Connect', subject: 'NÃO É DOCUMENTO FISCAL');
    pw.Widget text(String value, {bool strong = false, double? size,
        pw.TextAlign? align, bool span = false}) => pw.Text(value,
      overflow: span ? pw.TextOverflow.span : null,
      style: pw.TextStyle(font: strong ? bold : font, fontSize: size ?? fontSize,
        color: PdfColors.black), textAlign: align);
    pw.Widget center(String value, {bool strong = false, double? size}) =>
      pw.Center(child: text(value, strong: strong, size: size, align: pw.TextAlign.center));
    pw.Widget rule() => pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 5),
      child: pw.Divider(color: PdfColors.black, thickness: 0.5, borderStyle: pw.BorderStyle.dashed));
    pw.Widget pair(String a, String b, {bool strong = false, double? size}) =>
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Expanded(child: text(a, strong: strong, size: size)), pw.SizedBox(width: 6),
        text(b, strong: strong, size: size)]);
    pw.Widget column(List<pw.Widget> children) => pw.Column(mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: children);
    pw.Widget together(List<pw.Widget> children) => pw.Inseparable(child: column(children));
    pw.Widget header() => column([
      center(data.storeName, strong: true, size: thermal ? 12 : 18), pw.SizedBox(height: 3),
      if (data.legalName.isNotEmpty && data.legalName != data.storeName) center(data.legalName, size: fontSize - 0.5),
      for (final line in data.address) center(line, size: fontSize - 0.5),
      if (data.phone.isNotEmpty) center('Telefone: ${data.phone}', size: fontSize - 0.5),
      if (data.whatsapp.isNotEmpty) center('WhatsApp: ${data.whatsapp}', size: fontSize - 0.5),
      if (data.cnpj.isNotEmpty) center('CNPJ: ${data.cnpj}', size: fontSize - 0.5),
      if (data.ie.isNotEmpty) center('IE: ${data.ie}', size: fontSize - 0.5),
      rule(), center('CUPOM DE VENDA', strong: true, size: thermal ? 12 : 16),
      pw.SizedBox(height: 3), center('NÃO É DOCUMENTO FISCAL', strong: true), rule(),
    ]);
    pw.Widget footer() => together([rule(), center('Aplicativo: Store&Connect', strong: true),
      pw.SizedBox(height: 2), center('Gestão completa para o seu comércio', size: fontSize - 0.5),
      pw.SizedBox(height: 3), center('Obrigado pela preferência!', strong: true)]);
    final rows = <List<String>>[];
    final chunkLength = narrow ? 70 : thermal ? 110 : 300;
    for (final item in data.items) {
      final chunks = <String>[];
      var remaining = item.description;
      while (remaining.length > chunkLength) {
        var end = remaining.lastIndexOf(' ', chunkLength);
        if (end < chunkLength ~/ 2) end = chunkLength;
        chunks.add(remaining.substring(0, end)); remaining = remaining.substring(end).trimLeft();
      }
      chunks.add(remaining);
      for (var i = 0; i < chunks.length; i++) {
        rows.add([i == 0 ? item.quantity?.toString() ?? '-' : '', chunks[i],
          i == 0 ? receiptMoney(item.unitCents, symbol: false) : '',
          i == 0 ? receiptMoney(item.totalCents, symbol: false) : '']);
      }
    }
    List<pw.Widget> products() => [
      text(data.saleDate == null ? 'Data/hora não informada no registro' :
        'Data/hora: ${DateFormat('dd/MM/yyyy HH:mm').format(data.saleDate!.toLocal())}'),
      if (data.customer.isNotEmpty) text('Cliente: ${data.customer}'),
      if (data.pendingConfirmation) text('REGISTRO PENDENTE DE CONFIRMAÇÃO', strong: true), rule(),
      pw.TableHelper.fromTextArray(headers: ['Qtd', 'Descrição', 'Unit. (R\$)', 'Total (R\$)'],
        data: rows, border: null, headerDecoration: const pw.BoxDecoration(),
        headerStyle: pw.TextStyle(font: bold, fontSize: fontSize - 1, color: PdfColors.black),
        cellStyle: pw.TextStyle(font: font, fontSize: fontSize, color: PdfColors.black),
        cellPadding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        columnWidths: {0: const pw.FlexColumnWidth(1.1), 1: const pw.FlexColumnWidth(3.7),
          2: const pw.FlexColumnWidth(2.1), 3: const pw.FlexColumnWidth(2.1)},
        cellAlignments: {0: pw.Alignment.topLeft, 1: pw.Alignment.topLeft, 2: pw.Alignment.topRight, 3: pw.Alignment.topRight},
        headerAlignments: {0: pw.Alignment.topLeft, 1: pw.Alignment.topLeft, 2: pw.Alignment.topRight, 3: pw.Alignment.topRight}),
    ];
    List<pw.Widget> amounts() => [rule(),
      pair('TOTAL', receiptMoney(data.totalCents), strong: true, size: thermal ? 13 : 18), rule(),
      text('PAGAMENTO REGISTRADO', strong: true), pw.SizedBox(height: 4),
      if (data.condition.isNotEmpty) text('Condição: ${data.condition}'),
      for (final p in data.payments) pair(p.method, p.amountCents == null ? 'Valor não detalhado' : receiptMoney(p.amountCents)),
      if (data.receivedCents != null) pair('Recebido registrado', receiptMoney(data.receivedCents)),
      if (data.outstandingCents != null && data.outstandingCents! > 0) pair('Em aberto', receiptMoney(data.outstandingCents), strong: true),
      for (final warning in data.warnings) text(warning, size: fontSize - 0.5),
      if (data.installments.isNotEmpty) ...[rule(), text('PARCELAS REGISTRADAS', strong: true),
        for (final p in data.installments) pw.Padding(padding: const pw.EdgeInsets.only(top: 4), child: text(
          'Parcela ${p.number?.toString() ?? 'não informada'} - ${receiptMoney(p.amountCents)}\n'
          'Vencimento: ${p.dueDate == null ? 'não informado' : DateFormat('dd/MM/yyyy').format(p.dueDate!)}'
          '${p.paidCents == null ? '' : ' - Recebido: ${receiptMoney(p.paidCents)}'}'))],
    ];
    List<pw.Widget> notes(String value, {bool heading = true, bool span = false}) => [
      if (heading) ...[rule(), text('OBSERVAÇÕES', strong: true), pw.SizedBox(height: 3)],
      text(value, span: span)];
    List<pw.Widget> closing() => [...amounts(), if (data.notes.isNotEmpty) ...notes(data.notes), footer()];
    final theme = pw.ThemeData.withFont(base: font, bold: bold);
    final margin = thermal ? 3 * PdfPageFormat.mm : 32.0;
    final width = thermal ? (pageFormat?.width ?? thermalWidthMm * PdfPageFormat.mm)
      : (pageFormat ?? PdfPageFormat.a4).width;
    final selectedHeight = pageFormat?.height;
    final limit = thermal ? (selectedHeight != null && selectedHeight.isFinite
      ? selectedHeight.clamp(0, _maximumRollHeight).toDouble() : _maximumRollHeight)
      : (pageFormat ?? PdfPageFormat.a4).height;
    if (!width.isFinite || !limit.isFinite || width <= margin * 2 || limit < 120) {
      throw const FormatException('Formato de impressão sem área útil suficiente.');
    }
    if (thermal) {
      final roll = document();
      roll.addPage(_MeasuredRollPage(maximumHeight: limit,
        pageFormat: PdfPageFormat(width, double.infinity), margin: pw.EdgeInsets.all(margin), theme: theme,
        build: (_) => column([header(), ...products(), ...closing()])));
      try { return await roll.save(); }
      on _RollNeedsPagination { /* Measured content needs explicit continuation. */ }
    }
    final paged = document();
    PdfPage? lastRollPage;
    double? lastRollBottom;
    pw.Widget pagedHeader(pw.Context context) => context.pageNumber == 1 ? header() : together([
        text('CONTINUAÇÃO DO CUPOM', strong: true),
        text('${data.storeName} - Página ${context.pageNumber}', size: fontSize - 1), rule()]);
    List<pw.Widget> pagedBody(pw.Context context) {
        final constraints = pw.BoxConstraints(maxWidth: width - 2 * margin);
        final firstHeader = header()..layout(context, constraints);
        final close = together(closing())..layout(context, constraints);
        final available = limit - 2 * margin - firstHeader.box!.height - 24;
        if (available < 40) throw const FormatException('Papel muito curto para o cabeçalho. Selecione bobina contínua ou A4.');
        List<pw.Widget> endMarker(List<pw.Widget> widgets) => [...widgets,
          if (thermal) _RollEnd((page, bottom) { lastRollPage = page; lastRollBottom = bottom; })];
        if (close.box!.height <= available) return endMarker([...products(), together(closing())]);
        // Long notes must span pages; keep the heading with its first words and
        // the final words with the commercial footer, not a detached footer page.
        if (data.notes.length > 400) {
          var headEnd = data.notes.lastIndexOf(' ', 200);
          if (headEnd < 1) headEnd = 200;
          var tailStart = data.notes.indexOf(' ', data.notes.length - 200);
          if (tailStart < headEnd) tailStart = data.notes.length - 200;
          return endMarker([...products(), ...amounts(),
            together(notes(data.notes.substring(0, headEnd))),
            text(data.notes.substring(headEnd, tailStart).trim(), span: true),
            together([...notes(data.notes.substring(tailStart).trim(), heading: false), footer()])]);
        }
        return endMarker([...products(), ...amounts(),
          together([if (data.notes.isNotEmpty) ...notes(data.notes), footer()])]);
    }
    paged.addPage(thermal ? _CompactRollPages(pageFormat: PdfPageFormat(width, limit), maxPages: 100,
      bottomMargin: margin, endPage: () => lastRollPage, endBottom: () => lastRollBottom,
      margin: pw.EdgeInsets.all(margin), theme: theme, header: pagedHeader, build: pagedBody)
      : pw.MultiPage(pageFormat: PdfPageFormat(width, limit), maxPages: 100,
        margin: pw.EdgeInsets.all(margin), theme: theme, header: pagedHeader, build: pagedBody,
        footer: (context) => pw.Padding(padding: const pw.EdgeInsets.only(top: 4),
          child: center('Página ${context.pageNumber} - mesmo cupom não fiscal', size: fontSize - 1))));
    return paged.save();
  }
}
