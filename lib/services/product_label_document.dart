import 'dart:math' as math;
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'product_label_data.dart';

enum ProductLabelFormat {
  mm50x30(50),
  mm40x30(40),
  mm60x30(60),
  mm70x30(70);

  const ProductLabelFormat(this.widthMm);
  final double widthMm;
  PdfPageFormat get page =>
      PdfPageFormat(widthMm * PdfPageFormat.mm, 30 * PdfPageFormat.mm);
  String get title => '${widthMm.toInt()} × 30 mm';
}

enum ProductLabelIdentification {
  automatic('Automático'),
  code128('Código de barras — Code 128'),
  qrCode('QR Code');

  const ProductLabelIdentification(this.title);
  final String title;
}

class ProductLabelOptions {
  final ProductLabelFormat format;
  final int quantity;
  final bool showPrice;
  final ProductLabelIdentification identification;
  const ProductLabelOptions({
    this.format = ProductLabelFormat.mm50x30,
    this.quantity = 1,
    this.showPrice = true,
    this.identification = ProductLabelIdentification.automatic,
  });
  void validate() {
    if (quantity < 1 || quantity > 100)
      throw const FormatException(
        'Informe entre 1 e 100 etiquetas por documento.',
      );
  }
}

/// Pure fixed-size PDF. No Firebase, intents, stock or sale dependency.
class ProductLabelDocument {
  static const modulePoints =
      2 * 72 / 203; // 2-dot module at 203 dpi, physical acceptance pending.
  static const marginMm = 1.3;
  static const qrModulePoints = 3 * 72 / 203;
  static const qrQuietModules = 4;
  static pw.Barcode qrBarcode() =>
      pw.Barcode.qrCode(errorCorrectLevel: pw.BarcodeQRCorrectionLevel.medium);
  static int qrModules(String cod) {
    labelQrCod(cod);
    final bars = qrBarcode()
        .make(cod, width: 1000, height: 1000, drawText: false)
        .whereType<pw.BarcodeBar>();
    return (1000 / bars.first.height).round();
  }

  static double qrSidePoints(String cod) =>
      (qrModules(cod) + 2 * qrQuietModules) * qrModulePoints;
  static bool qrFits(ProductLabelData data, ProductLabelFormat format) {
    try {
      final side = qrSidePoints(data.cod) / PdfPageFormat.mm;
      return side <= 30 - 2 * marginMm &&
          side + 1.5 + 18 <= format.widthMm - 2 * marginMm;
    } on FormatException {
      return false;
    }
  }

  static ProductLabelIdentification resolvedIdentification(
    ProductLabelData data,
    ProductLabelOptions options,
  ) {
    if (options.identification == ProductLabelIdentification.code128)
      return ProductLabelIdentification.code128;
    if (options.identification == ProductLabelIdentification.automatic &&
        compatibleFormats(data.cod).contains(options.format))
      return ProductLabelIdentification.code128;
    if (!qrFits(data, options.format)) {
      throw const FormatException(
        'Não foi possível gerar uma identificação legível neste formato. Use somente um COD interno válido e um formato compatível. O COD foi preservado.',
      );
    }
    return ProductLabelIdentification.qrCode;
  }

  static int modules(String cod) {
    final barcode = pw.Barcode.code128();
    try {
      barcode.verify(cod);
      final bars = barcode
          .make(cod, width: 1000, height: 20, drawText: false)
          .whereType<pw.BarcodeBar>()
          .toList();
      final smallest = bars.map((b) => b.width).reduce(math.min);
      return (1000 / smallest).round();
    } catch (_) {
      throw const FormatException('O COD não pode ser codificado em Code 128.');
    }
  }

  static double barcodeWidth(ProductLabelData data) =>
      (modules(data.cod) + 20) * modulePoints;
  static double minimumWidthMm(String cod) =>
      (modules(cod) + 20) * modulePoints / PdfPageFormat.mm + 2 * marginMm;
  static List<ProductLabelFormat> compatibleFormats(String cod) {
    final minimum = minimumWidthMm(cod);
    return ProductLabelFormat.values.where((f) => f.widthMm >= minimum).toList()
      ..sort((a, b) => a.widthMm.compareTo(b.widthMm));
  }

  static ProductLabelFormat? suggestedFormat(String cod) {
    final formats = compatibleFormats(cod);
    return formats.isEmpty ? null : formats.first;
  }

  static void validate(ProductLabelData data, ProductLabelOptions options) {
    options.validate();
    if (resolvedIdentification(data, options) ==
        ProductLabelIdentification.qrCode)
      return;
    if (barcodeWidth(data) >
        (options.format.widthMm - 2 * marginMm) * PdfPageFormat.mm) {
      final suggestion = suggestedFormat(data.cod);
      final minimum = (minimumWidthMm(data.cod) * 10).ceil() / 10;
      throw FormatException(
        'Este COD precisa de pelo menos ${minimum.toStringAsFixed(1)} mm de largura, '
        'incluindo margens e áreas livres para leitura. '
        '${suggestion == null ? 'Nenhum dos formatos disponíveis comporta este código com barras legíveis.' : 'Use o formato ${suggestion.title} ou um formato compatível maior.'} '
        '${qrFits(data, options.format) ? 'Também é possível usar QR Code neste mesmo tamanho. ' : ''}O COD foi preservado.',
      );
    }
  }

  static String _short(String s, int max) =>
      s.length <= max ? s : '${s.substring(0, max - 3)}...';

  /// Visual sizing only; compatibility and automatic mode keep their minimums.
  static double qrLayoutModulePoints(String cod, ProductLabelFormat format) {
    final availableWidth =
        (format.widthMm - 2 * marginMm - 1.5 - 22) * PdfPageFormat.mm;
    final availableHeight = (30 - 2 * marginMm) * PdfPageFormat.mm;
    final maximumSide = math.min(availableWidth, availableHeight);
    final dotPoints = 72 / 203;
    final dots =
        (maximumSide / (qrModules(cod) + 2 * qrQuietModules) / dotPoints)
            .floor();
    return math.max(3, dots) * dotPoints;
  }

  static pw.Widget _qrLabel(
    ProductLabelData data,
    ProductLabelOptions options,
    double width,
  ) {
    final layoutModule = qrLayoutModulePoints(data.cod, options.format);
    final side = (qrModules(data.cod) + 2 * qrQuietModules) * layoutModule,
        gap = 1.5 * PdfPageFormat.mm;
    final textWidth = width - side - gap;
    final compact = options.format == ProductLabelFormat.mm50x30;
    final codSize = compact ? 7.0 : 6.0;
    final perLine = (textWidth / codSize).floor();
    final codLines = <String>[];
    for (var start = 0; start < data.cod.length; start += perLine) {
      codLines.add(
        data.cod.substring(start, math.min(start + perLine, data.cod.length)),
      );
    }
    pw.Widget text(
      String value,
      double size, {
      bool bold = false,
      int lines = 1,
    }) => pw.Text(
      value,
      textAlign: pw.TextAlign.center,
      maxLines: compact ? null : lines,
      style: pw.TextStyle(
        font: bold ? pw.Font.helveticaBold() : pw.Font.helvetica(),
        fontSize: size,
      ),
    );
    final textColumn = pw.Column(
      mainAxisSize: compact ? pw.MainAxisSize.min : pw.MainAxisSize.max,
      mainAxisAlignment: compact
          ? pw.MainAxisAlignment.center
          : pw.MainAxisAlignment.spaceBetween,
      children: [
        text(
          compact
              ? data.storeName
              : _short(data.storeName, (textWidth / 3.2).floor() * 2),
          compact ? 10 : 6.2,
          lines: 2,
        ),
        if (compact) pw.SizedBox(height: 1.5),
        text(
          compact
              ? data.name
              : _short(data.name, (textWidth / 3.6).floor() * 2),
          compact ? 9 : 7.2,
          bold: true,
          lines: 2,
        ),
        if (data.attributes.isNotEmpty)
          text(
            compact
                ? data.attributes
                : _short(data.attributes, (textWidth / 3.1).floor() * 2),
            6.2,
            lines: 2,
          ),
        if (compact) pw.SizedBox(height: 1.5),
        pw.Text(
          codLines.join('\n'),
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(font: pw.Font.helvetica(), fontSize: codSize),
        ),
        if (compact && options.showPrice) pw.SizedBox(height: 1.5),
        if (options.showPrice)
          text(labelMoney(data.priceCents), 8.5, bold: true),
      ],
    );
    return pw.SizedBox(
      height: (30 - 2 * marginMm) * PdfPageFormat.mm,
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.SizedBox(
            width: side,
            height: side,
            child: pw.Padding(
              padding: pw.EdgeInsets.all(qrQuietModules * layoutModule),
              child: pw.BarcodeWidget(
                data: data.cod,
                barcode: qrBarcode(),
                drawText: false,
              ),
            ),
          ),
          pw.SizedBox(width: gap),
          pw.SizedBox(
            width: textWidth,
            child: compact
                ? pw.FittedBox(
                    fit: pw.BoxFit.scaleDown,
                    child: pw.SizedBox(width: textWidth, child: textColumn),
                  )
                : textColumn,
          ),
        ],
      ),
    );
  }

  static Future<Uint8List> generate(
    ProductLabelData data,
    ProductLabelOptions options,
  ) async {
    validate(data, options);
    final doc = pw.Document(
      compress: true,
      title: 'Etiqueta de produto',
      author: data.storeName,
    );
    final width = (options.format.widthMm - 2 * marginMm) * PdfPageFormat.mm;
    final barsWidth = modules(data.cod) * modulePoints;
    final resolved = resolvedIdentification(data, options);
    final font = pw.Font.helvetica(), bold = pw.Font.helveticaBold();
    pw.Widget text(
      String s,
      double size, {
      bool strong = false,
      int? lines = 1,
    }) => pw.Text(
      s,
      textAlign: pw.TextAlign.center,
      maxLines: lines,
      overflow: pw.TextOverflow.clip,
      style: pw.TextStyle(font: strong ? bold : font, fontSize: size),
    );
    for (var i = 0; i < options.quantity; i++) {
      doc.addPage(
        pw.Page(
          pageFormat: options.format.page,
          margin: pw.EdgeInsets.all(marginMm * PdfPageFormat.mm),
          build: (_) => resolved == ProductLabelIdentification.qrCode
              ? _qrLabel(data, options, width)
              : pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  mainAxisAlignment: options.format == ProductLabelFormat.mm50x30
                      ? pw.MainAxisAlignment.center
                      : pw.MainAxisAlignment.spaceBetween,
                  children: [
                    if (options.format == ProductLabelFormat.mm50x30)
                      pw.SizedBox(
                        width: width,
                        height: 9,
                        child: pw.FittedBox(
                          fit: pw.BoxFit.scaleDown,
                          child: text(data.storeName, 10),
                        ),
                      )
                    else
                      text(_short(data.storeName, (width / 6.5).floor()), 6.5),
                    pw.SizedBox(
                      height: options.format == ProductLabelFormat.mm50x30
                          ? 14
                          : 16,
                      child: pw.Center(
                        child: options.format != ProductLabelFormat.mm50x30
                            ? text(
                                _short(data.name, (width / 3.7).floor() * 2),
                                7.2,
                                strong: true,
                                lines: 2,
                              )
                            : pw.FittedBox(
                                fit: pw.BoxFit.scaleDown,
                                child: pw.SizedBox(
                                  width: width,
                                  child: text(
                                    options.format == ProductLabelFormat.mm50x30
                                        ? data.name
                                        : _short(
                                            data.name,
                                            (width / 3.7).floor() * 2,
                                          ),
                                    options.format == ProductLabelFormat.mm50x30
                                        ? 9
                                        : 7.2,
                                    strong: true,
                                    lines:
                                        options.format ==
                                            ProductLabelFormat.mm50x30
                                        ? null
                                        : 2,
                                  ),
                                ),
                              ),
                      ),
                    ),
                    if (data.attributes.isNotEmpty)
                      text(_short(data.attributes, (width / 3.5).floor()), 6.5),
                    pw.SizedBox(
                      width: barsWidth + 20 * modulePoints,
                      height: 8 * PdfPageFormat.mm,
                      child: pw.Padding(
                        padding: pw.EdgeInsets.symmetric(
                          horizontal: 10 * modulePoints,
                        ),
                        child: pw.BarcodeWidget(
                          data: data.cod,
                          barcode: pw.Barcode.code128(),
                          width: barsWidth,
                          height: 8 * PdfPageFormat.mm,
                          drawText: false,
                        ),
                      ),
                    ),
                    text(data.cod, 7),
                    if (options.showPrice)
                      text(labelMoney(data.priceCents), 9, strong: true),
                  ],
                ),
        ),
      );
    }
    return doc.save();
  }
}
