import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/services/variant_sale.dart';
import 'package:store_connect/services/pilot_simple_writer.dart';
import 'package:store_connect/models/sale_payment_allocation.dart';
import 'package:store_connect/services/sale_mutation_command.dart';
import 'pilot_web_transport_test.dart' show MemoryIntents, Harness, fields;

void main() {
  const scope={'projectId':'demo-consolidated','uid':'synthetic-owner','storeId':'synthetic-store'};
  VariantSaleChoice choice()=>VariantSaleChoice(scope:scope,productId:'parent',variantId:'m',name:'Camiseta M',unitPriceCents:2000,availableQuantity:5,epoch:2,admissionContract:'f10-independent-online-1');
  for(final count in [2,4]) {
    test('variant split $count allocations freezes identity and uncertain recovery queries only',() async {
      final store=MemoryIntents(), calls=<String>[];
      Map<String,dynamic>? committed;
      final access=VariantSaleAccess(store:store,scope:scope,currentScope:()async=>scope,
        call:(name,command)async {calls.add(name);if(name=='confirmVariantSaleV1'){committed={'status':'confirmed','saleId':command['saleId'],'totalCents':2000};throw TimeoutException('response lost');}return committed??{'status':'not-recorded','saleId':command['saleId']};});
      final parts=count==2?[const SalePaymentAllocation('Dinheiro',700),const SalePaymentAllocation('PIX',1300)]:instantPaymentMethods.map((m)=>SalePaymentAllocation(m,500)).toList();
      await access.prepare([VariantSaleLine(choice(),1)],splitPaymentMethod,'teste',payments:parts);
      final original=saleJson((await access.pending())!['command']);
      await expectLater(access.recover(allowSend:true),throwsA(isA<TimeoutException>()));
      expect(saleJson((await access.pending())!['command']),original);
      expect((await access.recover(allowSend:true))['status'],'confirmed');
      expect(calls.where((n)=>n=='confirmVariantSaleV1').length,1);
      expect(calls.last,'getVariantSaleResultV1');
      expect((await access.pending())!['command']['payments'].length,count);
    });
    test('protected instant $count allocations retain existing envelope without split endpoint',() async {
      final h=Harness();Map<String,dynamic>? receipt;
      h.effect=(name,envelope)async {final c=envelope['command'];if(name=='pilotInstantV1'){receipt={'status':'confirmed','saleId':c['saleId'],'totalCents':1000};return receipt!;}return receipt??{'status':'not-recorded','saleId':c['saleId']};};
      final parts=count==2?[{'method':'Dinheiro','amountCents':400},{'method':'PIX','amountCents':600}]:instantPaymentMethods.map((m)=>{'method':m,'amountCents':250}).toList();
      final result=await h.open().submit('instant',{...fields(),'paymentMethod':'Misto','payments':parts},acknowledgeConfirmed:false);
      expect(result!['status'],'confirmed');expect(h.calls.map((c)=>c['name']),['getPilotInstantResultV1','pilotInstantV1']);
      expect((await h.open().writer.pending())!['envelope']['command']['payments'],parts);
    });
  }
  test('variant invalid payment total creates no command or commercial identity',() async {
    final store=MemoryIntents();final access=VariantSaleAccess(store:store,scope:scope,currentScope:()async=>scope,call:(_,__)async=>throw StateError('must not send'));
    await expectLater(access.prepare([VariantSaleLine(choice(),1)],splitPaymentMethod,'',payments:[const SalePaymentAllocation('Dinheiro',1),const SalePaymentAllocation('PIX',1)]),throwsFormatException);
    expect(store.values,isEmpty);
  });
}
