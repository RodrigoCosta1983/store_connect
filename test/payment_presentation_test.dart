// Presentation only. Never taps payment, lookup, acknowledgement or send.
// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_connect/providers/cart_provider.dart';
import 'package:store_connect/services/variant_sale.dart';
import 'package:store_connect/widgets/payment_options_sheet.dart';
import 'fixtures/sales_characterization_fixtures.dart';
import 'pilot_web_checkout_test.dart' show DemoCore,SyntheticAuth;
import 'pilot_web_transport_test.dart' show Harness,MemoryIntents;
import 'support/sales_characterization_firestore.dart';

const scope={'projectId':'demo-pilot-web','storeId':'synthetic-store','uid':'synthetic-owner'};
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  late SalesCharacterizationFirestore db;
  setUpAll(()async{
    TestFirebaseCoreHostApi.setUp(DemoCore());await Firebase.initializeApp();
    FirebaseAuthPlatform.instance=SyntheticAuth();db=SalesCharacterizationFirestore();FirebaseFirestorePlatform.instance=db;
    final loader=FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(File('C:/Windows/Fonts/arial.ttf').readAsBytesSync())));
    await loader.load();
  });
  setUp((){SharedPreferences.setMockInitialValues({'fiado_enabled':true});db.docs.clear();db.commits.clear();
    db.docs['stores/synthetic-store']={'subscriptionStatus':'active','subscriptionType':'pro'};});
  Future<void> open(WidgetTester tester,CartProvider cart,Harness h,{Size size=const Size(1000,900)})async{
    await tester.binding.setSurfaceSize(size);
    final access=VariantSaleAccess(store:MemoryIntents(),scope:scope,currentScope:()async=>scope,
      call:(_,__)async=>throw StateError('Presentation must not invoke a sale'));
    await tester.pumpWidget(RepaintBoundary(key:const ValueKey('capture'),child:ChangeNotifierProvider.value(value:cart,
      child:MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(child:const Text('Abrir'),
        onPressed:()=>showModalBottomSheet<void>(context:context,isScrollControlled:true,
          builder:(_)=>PaymentOptionsSheet(storeId:'synthetic-store',notes:'',
            protectedCheckoutFactory:(_)async=>h.open(),variantSaleFactory:(_)async=>access)))))))));
    await tester.tap(find.text('Abrir'));await tester.pumpAndSettle();
  }
  Future<void> capture(WidgetTester tester,String name)async{
    await tester.runAsync(()async{
      final boundary=tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('capture')));
      final image=await boundary.toImage(pixelRatio:1),data=await image.toByteData(format:ui.ImageByteFormat.png);
      Directory('../visuals').createSync(recursive:true);File('../visuals/$name.png').writeAsBytesSync(data!.buffer.asUint8List());image.dispose();
    });
  }
  Future<void> finish(WidgetTester tester,CartProvider cart,Harness h)async{
    expect(h.calls,isEmpty);expect(db.commits,isEmpty);expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox());await tester.binding.setSurfaceSize(null);cart.dispose();
  }
  for(final variants in [false,true]){
    testWidgets('${variants?'variant':'simple'} payment opens with all methods visible and centered without scrolling',(tester)async{
      final h=Harness(),cart=CartProvider();
      if(variants){cart.addVariant(VariantSaleChoice(scope:scope,productId:'shirt',variantId:'blue-small',name:'Camiseta Azul P',
        unitPriceCents:1000,availableQuantity:5,epoch:3,admissionContract:'f10-independent-online-1',saleSchemaVersion:5,features:const ['mixed','split','deferred']));}
      else{cart.addItem(characterizationProduct(price:10));}
      await open(tester,cart,h);
      final sheet=find.byType(PaymentOptionsSheet),center=tester.getCenter(sheet).dx;
      expect(tester.getCenter(find.text('Escolha a forma de pagamento')).dx,closeTo(center,1));
      expect(tester.getCenter(find.text('Cancelar')).dx,closeTo(center,1));
      for(final label in ['Dinheiro','Cartão de crédito','Cartão de débito','PIX','Dividir pagamento','Crédito / A Prazo']){
        final text=find.text(label),tile=find.ancestor(of:text,matching:find.byType(ListTile));
        expect(text.hitTestable(),findsOneWidget);
        final icon=find.descendant(of:tile,matching:find.byType(Icon));
        final groupLeft=tester.getRect(icon).left,groupRight=tester.getRect(text).right;
        expect((groupLeft+groupRight)/2,closeTo(center,1));
      }
      final scroll=tester.state<ScrollableState>(find.descendant(of:find.byKey(const ValueKey('payment-options-scroll')),matching:find.byType(Scrollable)).first);
      expect(scroll.position.maxScrollExtent,0);
      expect(find.text('Consultar venda protegida (sem reenviar)'),findsNothing);
      await capture(tester,variants?'variantes-desktop':'simples-desktop');
      await tester.tap(find.text('Cancelar'));await tester.pumpAndSettle();expect(find.byType(PaymentOptionsSheet),findsNothing);
      expect(cart.itemCount,1);await finish(tester,cart,h);
    });
  }
  testWidgets('short screen scrolls only as needed and keeps credit and cancel reachable',(tester)async{
    final h=Harness(),cart=CartProvider()..addItem(characterizationProduct(price:10));
    await open(tester,cart,h,size:const Size(390,360));
    final scroll=tester.state<ScrollableState>(find.descendant(of:find.byKey(const ValueKey('payment-options-scroll')),matching:find.byType(Scrollable)).first);
    expect(scroll.position.maxScrollExtent,greaterThan(0));
    await tester.drag(find.byKey(const ValueKey('payment-options-scroll')),const Offset(0,-500));await tester.pumpAndSettle();
    expect(find.text('Crédito / A Prazo').hitTestable(),findsOneWidget);expect(find.text('Cancelar').hitTestable(),findsOneWidget);
    await capture(tester,'tela-pequena');await finish(tester,cart,h);
  });
  for(final status in ['unknown','prepared','identity-conflict','confirmed','acknowledged']){
    testWidgets('protected consultation presentation follows the existing $status pointer without writes',(tester)async{
      final h=Harness(),router=h.open(),cart=CartProvider()..addItem(characterizationProduct(price:10));
      h.store.values[router.writer.key]=router.writer.seal({'scope':scope,'kind':'instant','status':status,
        'envelope':{'command':{'requestId':'original','saleId':'original'}}});
      final before=jsonEncode(h.store.values);await open(tester,cart,h);
      expect(find.text('Consultar venda protegida (sem reenviar)'),['unknown','prepared','identity-conflict'].contains(status)?findsOneWidget:findsNothing);
      expect(find.text('Revisar resultado da venda protegida'),status=='confirmed'?findsOneWidget:findsNothing);
      expect(find.textContaining('Operação protegida pendente:'),status=='acknowledged'?findsNothing:findsOneWidget);
      expect(jsonEncode(h.store.values),before);await finish(tester,cart,h);
    });
  }
  testWidgets('unreadable pointer shows a legitimate warning without inventing an unresolved sale',(tester)async{
    final h=Harness(),router=h.open(),cart=CartProvider()..addItem(characterizationProduct(price:10));
    h.store.values[router.writer.key]='preserve-original-bytes';final before=jsonEncode(h.store.values);
    await open(tester,cart,h);
    expect(find.textContaining('Não foi possível verificar a pendência protegida'),findsOneWidget);
    expect(find.text('Consultar venda protegida (sem reenviar)'),findsNothing);expect(jsonEncode(h.store.values),before);
    await finish(tester,cart,h);
  });
}
