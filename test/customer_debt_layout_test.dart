// Layout only: no payment or protected-receipt action is executed.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:store_connect/providers/sales_provider.dart';
import 'package:store_connect/providers/cash_flow_provider.dart';
import 'package:store_connect/screens/reports/customer_debt_detail_screen.dart';
import 'package:store_connect/widgets/order_item_widget.dart';
import 'pilot_web_checkout_test.dart' show DemoCore;
import 'support/sales_characterization_firestore.dart';

class NoPayments extends SalesProvider {
  int actions=0;
  @override Future<void> beginCustomerDebtPayment(String customerId,{String? expectedStoreId})async {actions++;throw StateError('No payment in layout validation');}
  @override Future<void> recoverCustomerDebtPayment(String customerId,{String? expectedStoreId})async {actions++;throw StateError('No recovery in layout validation');}
  @override Future<void> receiveCustomerDebtPayment({required String customerId,required String customerName,required double amountToPay,String? expectedStoreId})async {actions++;throw StateError('No balance mutation in layout validation');}
}
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  late SalesCharacterizationFirestore db;late NoPayments sales;late CashFlowProvider cash;
  setUpAll(()async{
    TestFirebaseCoreHostApi.setUp(DemoCore());await Firebase.initializeApp();
    db=SalesCharacterizationFirestore();FirebaseFirestorePlatform.instance=db;
    for(final font in {'Roboto':'C:/Windows/Fonts/arial.ttf',
      'MaterialIcons':'C:/Users/rodri/develop/flutter_3.32.6/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'}.entries){
      if(File(font.value).existsSync())await (FontLoader(font.key)..addFont(Future.value(ByteData.sublistView(File(font.value).readAsBytesSync())))).load();
    }
  });
  setUp((){db.docs.clear();db.commits.clear();sales=NoPayments();cash=CashFlowProvider();});
  void seed(int count){
    for(var i=0;i<count;i++)db.docs['stores/layout-store/sales/debt-000$i']={
      'storeId':'layout-store','customerId':'layout-customer','customerName':'Cliente de exemplo',
      'totalAmount':10.0,'paidAmount':0.0,'totalPaidAmount':0.0,'isPaid':false,'paymentMethod':'A prazo',
      'createdAt':Timestamp.fromDate(DateTime(2026,12,1)),'notes':'',
      'products':[{'productId':'shirt','variantId':'blue-small','name':'Camiseta azul P','price':10.0,'quantity':1}],
      'installmentCount':2,'installments':[for(var n=1;n<=2;n++){
        'number':n,'amount':5.0,'paidAmount':0.0,'isPaid':false,'dueDate':Timestamp.fromDate(DateTime(2027,n,1))}],
    };
  }
  Future<void> open(WidgetTester tester,Size size)async{
    await tester.binding.setSurfaceSize(size);
    await tester.pumpWidget(RepaintBoundary(key:const ValueKey('capture'),child:MultiProvider(providers:[
      ChangeNotifierProvider<SalesProvider>.value(value:sales),ChangeNotifierProvider<CashFlowProvider>.value(value:cash)],
      child:const MaterialApp(home:CustomerDebtDetailScreen(storeId:'layout-store',customerId:'layout-customer',customerName:'Cliente de exemplo')))));
    await tester.pumpAndSettle();
  }
  Future<void> capture(WidgetTester tester,String name)async{
    await tester.runAsync(()async{
      final boundary=tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('capture')));
      final image=await boundary.toImage(pixelRatio:1),bytes=await image.toByteData(format:ui.ImageByteFormat.png);
      Directory('../visuals').createSync(recursive:true);File('../visuals/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());image.dispose();
    });
  }
  Future<void> finish(WidgetTester tester,dynamic before)async{
    expect(db.docs,before);expect(db.commits,isEmpty);expect(sales.actions,0);expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox());await tester.binding.setSurfaceSize(null);sales.dispose();cash.dispose();
  }
  for(final spec in {'computador':const Size(1600,1000),'tablet':const Size(900,900),'celular':const Size(390,800)}.entries){
    testWidgets('${spec.key}: uses the published 1100px frame and aligns total, debt card and balance button',(tester)async{
      seed(1);final before=cloneSalesValue(db.docs);await open(tester,spec.value);
      final frame=find.ancestor(of:find.text('Total em Aberto'),matching:find.byWidgetPredicate((w)=>w is ConstrainedBox&&w.constraints.maxWidth==1100));
      final rect=tester.getRect(frame.first),width=spec.value.width>1100?1100.0:spec.value.width;
      expect(rect.width,width);expect(rect.center.dx,spec.value.width/2);
      expect(tester.getCenter(find.text('Total em Aberto')).dx,closeTo(rect.center.dx,1));
      final card=tester.getRect(find.byType(OrderItemWidget));expect(card.center.dx,closeTo(rect.center.dx,1));expect(card.width,width);
      final button=tester.getRect(find.byType(FloatingActionButton));expect(button.right,closeTo(rect.right-15,1));
      expect(find.text('Abater Saldo').hitTestable(),findsOneWidget);expect(find.text('Consultar recebimento').hitTestable(),findsOneWidget);
      expect(tester.widget<TextButton>(find.ancestor(of:find.text('Consultar recebimento'),matching:find.byType(TextButton))).onPressed,isNotNull);
      expect(find.text('R\$ 10.00'),findsNWidgets(2));
      if(spec.key=='computador'){await tester.tap(find.text('Cliente de exemplo'));await tester.pumpAndSettle();}
      await capture(tester,spec.key);await finish(tester,before);
    });
  }
  testWidgets('short mobile viewport keeps the final debt card above the balance action when scrolled',(tester)async{
    seed(8);final before=cloneSalesValue(db.docs);await open(tester,const Size(390,460));
    final scroll=tester.state<ScrollableState>(find.descendant(of:find.byType(ListView),matching:find.byType(Scrollable)).first);
    scroll.position.jumpTo(scroll.position.maxScrollExtent);await tester.pumpAndSettle();
    final last=find.byWidgetPredicate((w)=>w is OrderItemWidget&&w.order.id=='debt-0007');expect(last,findsOneWidget);
    expect(tester.getRect(last).bottom,lessThanOrEqualTo(tester.getRect(find.byType(FloatingActionButton)).top));
    await capture(tester,'celular-curto');await finish(tester,before);
  });
  testWidgets('empty state remains centered and protected consultation stays available',(tester)async{
    final before=cloneSalesValue(db.docs);await open(tester,const Size(1600,900));
    expect(tester.getCenter(find.text('Este cliente não possui dívidas pendentes.')).dx,800);
    expect(find.text('Consultar recebimento'),findsOneWidget);await finish(tester,before);
  });
}
