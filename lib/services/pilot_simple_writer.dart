import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../data/local/sale_mutation_store.dart';
import 'sale_mutation_command.dart';
import 'commercial_checkout_legacy_guard.dart';

const pilotSimpleContract = 'pilot-simple-writer-1';
const _labels = {'instant':'Instant','deferred':'Deferred','offline':'Offline',
  'split':'Split','cash':'Cash','debt':'Debt','productCreate':'ProductCreate','productUpdate':'ProductUpdate'};

/// Durable pilot protocol. The Web composition supplies actual scope/queue guards.
class PilotSimpleWriter {
  final SaleMutationStore store;
  final Map<String,dynamic> scope;
  final Future<Map<String,dynamic>> Function() currentScope;
  final Future<void> Function() requireNoLegacyPending;
  final Future<Map<String,dynamic>> Function(String,Map<String,dynamic>) call;
  PilotSimpleWriter({required this.store,required Map<String,dynamic> scope,
    required this.currentScope,required this.requireNoLegacyPending,required this.call})
    : scope=Map.unmodifiable(scope) { requireAtomicSaleMutationStore(store); }
  // This is a new namespace, not a conversion of the old prototype namespace.
  // Any old unresolved record is blocked by the read-only legacy queue guard.
  String get key=>'checkout-v1:pilot-simple:${saleHash(scope)}:active';
  String get family=>commercialSaleFamilyKey(scope['projectId'],scope['storeId']);
  Future<void> check() async {
    if(!mapEquals(await currentScope(),scope))throw StateError('Sessão alterada; operação preservada na origem.');
  }
  String seal(Map<String,dynamic> value)=>saleJson({...value,'integrity':saleHash(value)});
  Map<String,dynamic> decode(String raw){
    final value=saleObject(jsonDecode(raw)),integrity=value.remove('integrity');
    if(integrity!=saleHash(value)||!mapEquals(saleObject(value['scope']),scope)||
      !['prepared','unknown','confirmed','rejected','identity-conflict','acknowledged'].contains(value['status'])) {
      throw StateError('Intenção piloto inválida; preserve os dados.');
    }
    return value;
  }
  Future<Map<String,dynamic>?> pending() async {
    await check();final raw=await store.read(key);if(raw==null)return null;
    final value=decode(raw);return value['status']=='acknowledged'?null:value;
  }
  Future<void> prepare(String kind,Map<String,dynamic> command,Map<String,dynamic> capability) async {
    await check();await requireNoLegacyPending();await check();
    if(!_labels.containsKey(kind)||capability['contract']!=pilotSimpleContract||capability['state']!='protected'||
      capability['newEffectsAllowed']!=true||capability['epoch'] is! int||capability['epoch']<=0||
      !mapEquals(saleObject(capability['scope']),scope)||!mapEquals(saleObject(command['scope']),scope)) {
      throw StateError('Escritor piloto não habilitado para esta sessão.');
    }
    final frozen=saleObject(jsonDecode(jsonEncode(command)));
    if(utf8.encode(saleJson(frozen)).length>400000)throw StateError('Comando piloto muito grande.');
    final raw=await store.read(key);
    if(raw!=null&&decode(raw)['status']!='acknowledged')throw StateError('Consulte a intenção original antes de outra operação.');
    final value=seal({'scope':scope,'kind':kind,'status':'prepared','envelope':{
      'contract':pilotSimpleContract,'policyEpoch':capability['epoch'],'command':frozen}});
    await requireAtomicSaleMutationStore(store).transact<void>(
      SaleAtomicScope(namespace:'checkout-v1:',keys:[key,family]),(snapshot) {
        if(snapshot.values[key]!=raw||readCommercialSaleFamily(snapshot.values[family])?['state']=='active') {
          throw StateError('Outra operação comercial está ativa; nada enviado.');
        }
        return SaleAtomicPlan(writes:{key:value,family:sealCommercialSaleFamily(scope,
          kind=='deferred'?'deferred':'instant',frozen['requestId'],key,'active')},value:null);
      });
    await check();
  }
  Future<Map<String,dynamic>> recover({bool allowFirstSend=false,String? expectedKind,Map<String,dynamic>? expectedEnvelope}) async {
    await check();final raw=await store.read(key);if(raw==null)throw StateError('Sem intenção piloto.');
    final saved=decode(raw);
    if ((expectedKind!=null&&saved['kind']!=expectedKind)||
        (expectedEnvelope!=null&&saleJson(saved['envelope'])!=saleJson(expectedEnvelope))) {
      throw StateError('A intenção original da operação não está mais ativa.');
    }
    if(['confirmed','rejected','identity-conflict'].contains(saved['status']))return saleObject(saved['result']);
    if(saved['status']=='acknowledged')throw StateError('Resultado já reconhecido.');
    final envelope=saleObject(saved['envelope']),kind=saved['kind'] as String,label=_labels[kind];
    final command=saleObject(envelope['command']);
    void verify(Map<String,dynamic> result){
      if(kind=='instant'&&result['status']=='confirmed'&&
          (result['saleId']!=command['saleId']||result['totalCents']!=command['expectedTotalCents'])){
        throw StateError('Comprovante da venda simples incompatível.');
      }
      if(kind.startsWith('product')&&result['status']=='confirmed'&&
          (result['success']!=true||result['productId'] is! String)) {
        throw StateError('Comprovante de produto incompatível.');
      }
      if(!['confirmed','rejected','identity-conflict','not-recorded'].contains(result['status'])||
        (result['requestId']!=null&&result['requestId']!=command['requestId'])||
        (result['saleId']!=null&&result['saleId']!=command['saleId'])||
        (result['requestId']==null&&result['saleId']==null)||
        (result['status']=='confirmed'&&result['totalCents']!=null&&result['totalCents']!=command['expectedTotalCents'])) {
        throw StateError('Comprovante piloto incompatível.');
      }
    }
    if(label==null)throw StateError('Protocolo piloto desconhecido.');
    final uncertain=seal({...saved,'status':'unknown'});
    if(!await store.compareAndSet(key,raw,uncertain))throw StateError('Operação concorrente.');
    var result=await call('getPilot${label}ResultV1',envelope);await check();
    verify(result);
    if(result['status']=='not-recorded'&&allowFirstSend&&saved['status']=='prepared'){
      result=await call('pilot${label}V1',envelope);await check();
    }
    verify(result);
    if(result['status']!='not-recorded'&&!await store.compareAndSet(key,uncertain,
      seal({...saved,'status':result['status'],'result':result}))) {
      throw StateError('Resultado concorrente; consulte novamente.');
    }
    return result;
  }
  Future<void> acknowledge({String? expectedRequestId}) async {
    await check();final raw=await store.read(key);if(raw==null)throw StateError('Sem intenção piloto.');final value=decode(raw);
    if(!['confirmed','rejected'].contains(value['status']))throw StateError('Unknown/conflito não pode ser encerrado.');
    final archive='$key:resolved:${saleHash(value['envelope'])}';
    final command=saleObject(saleObject(value['envelope'])['command']);
    if (expectedRequestId != null && command['requestId'] != expectedRequestId) {
      throw StateError('A intenção original da operação não está mais ativa.');
    }
    await requireAtomicSaleMutationStore(store).transact<void>(
      SaleAtomicScope(namespace:'checkout-v1:',keys:[key,family,archive]),(snapshot) {
        final lock=readCommercialSaleFamily(snapshot.values[family]);
        if(snapshot.values[key]!=raw||lock?['state']!='active'||
            lock?['reference']!=key||lock?['identity']!=command['requestId']) {
          throw StateError('Operação ou trava concorrente; preserve o comprovante.');
        }
        if(snapshot.values[archive]!=null&&snapshot.values[archive]!=raw)throw StateError('Histórico divergente.');
        return SaleAtomicPlan(writes:{key:seal({...value,'status':'acknowledged'}),archive:raw,
          family:sealCommercialSaleFamily(scope,value['kind']=='deferred'?'deferred':'instant',
            command['requestId'],key,'idle')},value:null);
      });
  }
}

/// A protected/paused observation is sticky. Offline or unknown policy must never
/// make an upgraded pilot client fall back to direct Firestore writes.
String pilotWriterRoute(Map<String,dynamic> capability,{required bool previouslyProtected}){
  if(capability['contract']!=pilotSimpleContract)throw StateError('Política piloto inválida.');
  final state=capability['state'];
  if(state=='protected')return 'pilot';
  if(state=='paused')return 'read-only';
  if(!previouslyProtected&&['legacy','preparing'].contains(state))return 'legacy';
  throw StateError('Não retornar ao escritor direto após proteção.');
}
