import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:store_connect/services/variant_catalog_summary.dart';
import 'package:store_connect/widgets/variant_catalog_summary_builder.dart';
import 'package:store_connect/widgets/variant_sale_widgets.dart';

Map<String,dynamic> fixture() => jsonDecode(File('test/fixtures/variant_display_synthetic.json').readAsStringSync()) as Map<String,dynamic>;
Map<String,Map<String,dynamic>> rows(dynamic raw) => (raw as Map).map((key,value) => MapEntry(key as String,Map<String,dynamic>.from(value as Map)));
VariantCatalogSummary summary(Map<String,dynamic> f) => VariantCatalogSummary.fromRows(
  storeId:f['storeId'], productId:f['productId'], projectId:'demo-f10-ui', parentProfile:Map<String,dynamic>.from(f['parentProfile']),
  variants:rows(f['variants']), profiles:rows(f['profiles']));

class NoDeviceImageCache implements BaseCacheManager {
  @override Stream<FileResponse> getFileStream(String url, {String? key, Map<String,String>? headers, bool withProgress=false}) =>
    Stream<FileResponse>.error(StateError('Synthetic image placeholder; no device or network access.'));
  @override dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() { CachedNetworkImageProvider.defaultCacheManager=NoDeviceImageCache(); });
  test('synthetic catalog displays parent image, base price and 5+3 without changing source', () {
    final f=fixture(), before=jsonEncode(f), result=summary(f);
    expect(result.quantity,8);expect(result.minimumPriceCents,1000);expect(result.maximumPriceCents,1000);
    expect(result.imageUrl,f['parentProfile']['configuration']['imageUrl']);
    expect(result.priceLabel.replaceAll('\u00a0',' '),'R\$ 10,00');
    expect(result.stockLabel,'8 un. nas variantes');expect(jsonEncode(f),before);
  });
  test('active leaf prices form a range; archived leaves contribute neither price nor stock', () {
    final f=fixture(), ids=(f['variants'] as Map).keys.toList();
    f['profiles'][ids.last]['configuration']['priceCents']={'mode':'override','value':1500};
    f['profiles'][ids.last]['configuration']['imageUrl']={'mode':'override','value':'https://example.com/own.webp'};
    final range=summary(f);expect(range.minimumPriceCents,1000);expect(range.maximumPriceCents,1500);
    expect(range.priceLabel.replaceAll('\u00a0',' '),'R\$ 10,00 – R\$ 15,00');
    expect(range.imageUrl,f['parentProfile']['configuration']['imageUrl']);
    f['variants'][ids.last]['isArchived']=true;
    expect(summary(f).quantity,5);expect(summary(f).maximumPriceCents,1000);
    f['variants'][ids.first]['quantidade']=0;expect(summary(f).quantity,0);
    expect(f['profiles'][ids.last]['configuration']['imageUrl']['value'],'https://example.com/own.webp');
  });
  test('cross-store profiles and invalid stock are rejected; missing data never means zero', () {
    var f=fixture();f['parentProfile']['identity']['storeId']='other-store';
    expect(()=>summary(f),throwsFormatException);
    f=fixture();f['variants'][(f['variants'] as Map).keys.first]['quantidade']=-1;
    expect(()=>summary(f),throwsFormatException);
    f=fixture();f['profiles'][(f['profiles'] as Map).keys.first]['configuration']['priceCents']=null;
    expect(()=>summary(f),throwsFormatException);
    expect(const VariantCatalogSummary().quantity,isNull);
    expect(const VariantCatalogSummary(unavailable:true).stockLabel,'Estoque indisponível');
  });
  testWidgets('sale card shows persisted photo and aggregate and retains mandatory variant selector', (tester) async {
    final f=fixture(), controller=StreamController<VariantCatalogSummary>();
    var selected=0;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Center(child:SizedBox(width:210,height:235,
      child:VariantParentSaleCard(storeId:f['storeId'],productId:f['productId'],name:'Camiseta',
        summaryWatcher:(_,__)=>controller.stream,onSelected:(_)=>selected++))))));
    expect(find.text('Consultando estoque…'),findsOneWidget);
    controller.add(summary(f));await tester.pump();
    final image=tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage));
    expect(image.imageUrl,f['parentProfile']['configuration']['imageUrl']);
    expect(find.text('8 un. nas variantes'),findsOneWidget);
    expect(find.textContaining('10,00'),findsOneWidget);
    expect(find.text('Selecionar variante'),findsOneWidget);
    expect(tester.widget<ElevatedButton>(find.byKey(ValueKey('select-variants-${f['productId']}'))).onPressed,isNotNull);
    expect(find.text('Esgotado'),findsNothing);expect(selected,0);expect(tester.takeException(),isNull);
    controller.add(const VariantCatalogSummary(imageUrl:'https://example.com/replaced.webp',quantity:3,minimumPriceCents:1200,maximumPriceCents:1400));
    await tester.pump();expect(find.text('3 un. nas variantes'),findsOneWidget);
    expect(tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage)).imageUrl,'https://example.com/replaced.webp');
    await tester.pumpWidget(const SizedBox());unawaited(controller.close());
  });
  testWidgets('summary subscriptions clear on store change and errors do not display exhausted stock', (tester) async {
    final first=StreamController<VariantCatalogSummary>(), second=StreamController<VariantCatalogSummary>();
    Stream<VariantCatalogSummary> watch(String store,String product)=>store=='first'?first.stream:second.stream;
    Widget host(String store)=>MaterialApp(home:VariantCatalogSummaryBuilder(storeId:store,productIds:const ['p'],watcher:watch,
      builder:(_,values)=>Text((values['p']??const VariantCatalogSummary()).stockLabel)));
    await tester.pumpWidget(host('first'));first.add(const VariantCatalogSummary(quantity:8));await tester.pump();
    expect(find.text('8 un. nas variantes'),findsOneWidget);
    await tester.pumpWidget(host('second'));expect(find.text('8 un. nas variantes'),findsNothing);
    expect(find.text('Consultando estoque…'),findsOneWidget);
    second.addError(StateError('denied'));await tester.pump();await tester.pump();
    expect(find.text('Estoque indisponível'),findsOneWidget);expect(find.textContaining('0 un.'),findsNothing);
    await tester.pumpWidget(const SizedBox());unawaited(first.close());unawaited(second.close());
  });
}
