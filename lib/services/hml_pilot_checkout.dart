import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../data/local/sale_mutation_store.dart';
import '../data/local/sale_mutation_store_factory.dart';
import '../models/cart_item_model.dart';
import 'pharmacy_pending_guard.dart';
export 'pharmacy_pending_guard.dart' show requireNoOldWebIntent;
import '../firebase/app_environment.dart';
import 'package:firebase_core/firebase_core.dart';
import 'pilot_simple_writer.dart';
import 'sale_mutation_command.dart';
import 'variant_product_registration.dart';
import 'prod_f10_target.dart';

const protectedWebEndpoints = {
  'getPilotWriterCapabilitiesV1','pilotInstantV1','getPilotInstantResultV1',
  'pilotDeferredV1','getPilotDeferredResultV1','pilotCashV1','getPilotCashResultV1',
  'pilotDebtV1','getPilotDebtResultV1','pilotProductCreateV1','getPilotProductCreateResultV1',
  'pilotProductUpdateV1','getPilotProductUpdateResultV1',
};

int pilotCents(num value) {
  if(!value.isFinite||value<0)throw const FormatException('Valor inválido.');
  final cents=(value*100).round();
  if(cents>9007199254740991||(value-cents/100).abs()>0.00000001) {
    throw const FormatException('Informe valores com centavos exatos.');
  }
  return cents;
}
List<Map<String,dynamic>> pilotItems(Iterable<CartItem> items) => items.map((i) {
  if(i.variantId!=null||i.quantity<=0)throw StateError('Use o carrinho separado de variantes.');
  return {'productId':i.productId,'quantity':i.quantity,'expectedUnitPriceCents':pilotCents(i.price)};
}).toList();

/// Actual UI composition, injectable at the I/O boundary for directed tests.
/// Null means legacy BEFORE protection only; any failure after observing the
/// permanent marker throws. An unknown operation is queried, never resubmitted.
class PilotWebRouter {
  final PilotSimpleWriter writer;
  final Future<Map<String,dynamic>> Function() readStore;
  final Future<Map<String,dynamic>> Function() capabilities;
  final Future<void> Function() close;

  PilotWebRouter({required this.writer,required this.readStore,
    required this.capabilities,required this.close});
  String get markerKey=>'pharmacy-routing:${saleHash({'projectId':writer.scope['projectId'],'storeId':writer.scope['storeId']})}';
  Future<bool> protected({bool verifyLegacy=false}) async {
    await writer.check();
    final sticky=await writer.store.read(markerKey);
    if(sticky!=null&&sticky!=pilotSimpleContract)throw StateError('Observação local de proteção inválida.');
    final store=await readStore();await writer.check();
    if(!store.containsKey('pilotSimpleWriterContract')) {
      if(sticky!=null)throw StateError('Controle indisponível; não voltar ao escritor direto.');
      if(verifyLegacy){
        final c=await capabilities();
        await writer.check();
        if(!mapEquals(saleObject(c['scope']),writer.scope)||c['backendRequired']!=false||
            pilotWriterRoute(c,previouslyProtected:false)!='legacy'){
          throw StateError('Não foi possível provar que o escritor direto ainda está autorizado.');
        }
      }
      return false;
    }
    if(sticky==null&&!await writer.store.compareAndSet(markerKey,null,pilotSimpleContract)) {
      if(await writer.store.read(markerKey)!=pilotSimpleContract)throw StateError('Proteção local concorrente.');
    }
    if(store['pilotSimpleWriterContract']!=pilotSimpleContract)throw StateError('Contrato de loja não reconhecido.');
    return true;
  }
  Future<Map<String,dynamic>?> submit(String kind,Map<String,dynamic> fields,{String? preferredSaleId,bool requireProtected=false,bool acknowledgeConfirmed=true}) async {
    if (!await protected()) {
      if (requireProtected) throw StateError('Proteção indisponível. Intenção preservada.');
      return null;
    }
    final old=await writer.pending();
    final command={'scope':writer.scope,...fields};
    if(old!=null) {
      final saved=saleObject(saleObject(old['envelope'])['command']);
      Map<String,dynamic> business(Map<String,dynamic> v) {
        final value={...v}..remove('requestId')..remove('saleId')..remove('occurredAtMs')..remove('createdAtMs');
        if(kind.startsWith('product')) {
          final payload=saleObject(jsonDecode(value['payloadJson'] as String))..remove('requestId');
          dynamic ordered(dynamic x) {
            if(x is Map){final keys=x.keys.cast<String>().toList()..sort();return {for(final key in keys)key:ordered(x[key])};}
            if(x is List){return x.map(ordered).toList();}return x;
          }
          value['payloadJson']=jsonEncode(ordered(payload));
        }
        return value;
      }
      // saleId is a target (not generated identity) for debt payments.
      if(old['kind']!=kind||saleJson(business(saved))!=saleJson(business(command))||
          (kind=='debt'&&saved['saleId']!=command['saleId'])) {
        throw StateError('Outra operação original está pendente. Consulte-a antes de iniciar esta.');
      }
      final result=await writer.recover(expectedKind:kind,expectedEnvelope:saleObject(old['envelope']));
      return _finish(result,acknowledge:acknowledgeConfirmed);
    }

    final c=await capabilities();await writer.check();
    final id=kind.startsWith('product')?saleObject(jsonDecode(command['payloadJson'] as String))['requestId'] as String:preferredSaleId??newVariantRegistrationId();
    final frozen={...command,'requestId':id,if(['instant','deferred','offline','split'].contains(kind))'saleId':id};
    await writer.prepare(kind,frozen,c);
    return _finish(await writer.recover(allowFirstSend:true,expectedKind:kind,expectedEnvelope:{
      'contract':pilotSimpleContract,'policyEpoch':c['epoch'],'command':frozen,
    }),acknowledge:acknowledgeConfirmed);
  }
  Future<Map<String,dynamic>> _finish(Map<String,dynamic> result,{bool acknowledge=true}) async {
    final expected = (result['requestId'] ?? result['saleId']) as String?;
    if(result['status']=='confirmed') {
      if (acknowledge) await writer.acknowledge(expectedRequestId:expected);
      return result;
    }
    if(result['status']=='rejected') {
      // A sealed rejection has no effect to retry. Archive its original receipt
      // and release only the local lock; another user action is still required.
      await writer.acknowledge(expectedRequestId:expected);
      throw StateError('Operação recusada. Revise os dados; comprovante original preservado.');
    }
    // Unknown/conflict remains locked. Never create another identity to retry.
    throw StateError('Operação não confirmada (${result['status']}). Intenção original preservada; nenhuma repetição automática.');
  }
  Future<Map<String,dynamic>> recoverOnly({String? expectedKind,bool acknowledge=true}) async {
    final result=await writer.recover(expectedKind:expectedKind);
    return _finish(result,acknowledge:acknowledge);
  }
}


/// Uses the published HML app and existing scoped SDK transport. No new gate,
/// store allowlist, identity, protocol or production activation is created here.
class HmlPilotCheckout {
  static Future<PilotWebRouter?> open(String storeId) async {
    if(!kIsWeb || (AppConfiguration.environment != AppEnvironment.hml && !isProdF10WebStore(storeId))) return null;
    AppConfiguration.environment.validateIdentity(projectId:Firebase.app().options.projectId,
      appId:Firebase.app().options.appId,web:true);
    final transport=await VariantProductRegistration.open(storeId);
    SaleMutationStore? sales;
    try {
      sales=await openSaleMutationStore();final storage=sales;
      final writer=PilotSimpleWriter(store:storage,scope:transport.scope,
        currentScope:transport.currentScope,call:(endpoint,data) {
          if(!protectedWebEndpoints.contains(endpoint)) {
            throw StateError('Operacao fora do checkout imediato homologado.');
          }
          return transport.call(endpoint,data);
        },requireNoLegacyPending:()=>inspectPharmacyBrowserQueues(transport.scope,
          borrowedSales:storage,borrowedVariants:transport.store));
      return PilotWebRouter(writer:writer,readStore:()async {
        await writer.check();
        final snapshot=await FirebaseFirestore.instance.collection('stores').doc(storeId)
          .get(const GetOptions(source:Source.server));
        if(!snapshot.exists||snapshot.metadata.hasPendingWrites||snapshot.metadata.isFromCache) {
          throw StateError('Politica atual da loja indisponivel.');
        }
        return snapshot.data()!;
      },capabilities:()=>writer.call('getPilotWriterCapabilitiesV1',{'scope':writer.scope}),
        close:()async {await storage.close();await transport.close();});
    } catch(_) {await sales?.close();await transport.close();rethrow;}
  }
}
