import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/services/product_label_access.dart';
import 'package:store_connect/services/product_label_document.dart';
import 'package:store_connect/widgets/product_label_dialog.dart';
import 'product_label_qr_test.dart' as fixture;

void main(){
 test('QR uses larger integer-dot modules in 50mm without changing compatibility or automatic choices',()async{
  final output=Directory(Platform.environment['F11_QR_LAYOUT_OUTPUT']!);await output.create(recursive:true);final rows=<Map<String,dynamic>>[];
  final codes=[...fixture.codes,List.filled(40,'A').join()];
  expect(ProductLabelDocument.qrModulePoints,3*72/203);expect(ProductLabelDocument.qrQuietModules,4);
  expect(ProductLabelDocument.modulePoints,2*72/203);
  expect(ProductLabelFormat.values.map((f)=>f.widthMm),[50,40,60,70]);
  for(var i=0;i<codes.length;i++)for(final format in ProductLabelFormat.values){
   final cod=codes[i],module=ProductLabelDocument.qrLayoutModulePoints(cod,format),dots=module*203/72,side=(ProductLabelDocument.qrModules(cod)+8)*module;
   expect(dots,(dots.round()).toDouble());expect(dots,greaterThanOrEqualTo(3));
   if(format==ProductLabelFormat.mm50x30)expect(module,greaterThan(ProductLabelDocument.qrModulePoints));
   expect(side,lessThanOrEqualTo((30-2*ProductLabelDocument.marginMm)*72/25.4));
   expect((format.widthMm-2*ProductLabelDocument.marginMm)*72/25.4-side-1.5*72/25.4,greaterThanOrEqualTo(22*72/25.4-.001));
   final data=fixture.label(cod),automatic=ProductLabelDocument.resolvedIdentification(data,ProductLabelOptions(format:format));
   expect(automatic,ProductLabelDocument.compatibleFormats(cod).contains(format)?ProductLabelIdentification.code128:ProductLabelIdentification.qrCode);
   for(final variant in [false,true])for(final price in [false,true]){
    final file='layout-$i-${format.widthMm.toInt()}-${variant?'variant':'simple'}-${price?'price':'no-price'}.pdf';
    await File('${output.path}/$file').writeAsBytes(await ProductLabelDocument.generate(fixture.label(cod,variant:variant),ProductLabelOptions(format:format,identification:ProductLabelIdentification.qrCode,quantity:2,showPrice:price)));
    rows.add({'file':file,'cod':cod,'format':format.widthMm,'height':30,'mode':'qrCode','resolved':'qrCode','qrModules':ProductLabelDocument.qrModules(cod),'moduleDots':dots.round(),'variant':variant,'price':price,'pages':2});
   }
  }
  for(final i in [0,3,4,5]){
   final cod=fixture.codes[i],file='code128-$i.pdf';
   await File('${output.path}/$file').writeAsBytes(await ProductLabelDocument.generate(fixture.label(cod,variant:true),const ProductLabelOptions(quantity:2)));
   rows.add({'file':file,'cod':cod,'format':50,'height':30,'mode':'automatic','resolved':'code128','qrModules':ProductLabelDocument.qrModules(cod),'moduleDots':3,'variant':true,'price':true,'pages':2,'previousFile':'qr-$i-50-automatic-variant-price.pdf'});
  }
  await File('${output.parent.path}/matrix.json').writeAsString(jsonEncode(rows));
 });
 testWidgets('real dialog preview/export/print share the same enlarged QR PDF',(tester)async{
  Uint8List? preview,printed,exported;var verified=0;
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:ProductLabelDialog(load:()async=>ProductLabelBundle(fixture.label('HM-2026-57-01',variant:true),()async{verified++;}),preview:(b){preview=b;return const Text('Prévia QR ampliada');},printDocument:(b,o)async{printed=b;expect(o.format,ProductLabelFormat.mm50x30);},exportDocument:(b,o)async{exported=b;expect(o.format,ProductLabelFormat.mm50x30);} ))));
  await tester.pumpAndSettle();expect(find.text('Identificação utilizada: QR Code'),findsOneWidget);expect(find.text('Prévia QR ampliada'),findsOneWidget);
  await tester.tap(find.byKey(const ValueKey('label-print')));await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('label-export')));await tester.pumpAndSettle();
  expect(identical(preview,printed),true);expect(identical(printed,exported),true);expect(verified,2);expect(tester.takeException(),isNull);
 });
}
