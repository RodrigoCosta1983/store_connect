import 'dart:convert';
import 'package:cloud_functions/cloud_functions.dart';
import '../data/local/sale_mutation_store.dart';
import '../firebase/app_environment.dart';
import 'commercial_operation_service.dart';
import 'cash_management.dart';
import 'sale_mutation_command.dart';

const cashTimezonePolicy = 'sao-paulo-iana-v1';
typedef CashCheckCall = Future<Map<String,dynamic>> Function(String endpoint, Map<String,dynamic> command);

/// Existing durable CAS store, distinct namespace. Never sends a stored command
/// on lookup, timeout, restart or not-recorded; only a fresh explicit action sends.
class CashCheckLedger {
  final SaleMutationStore store;
  final CashCheckCall call;
  CashCheckLedger(this.store, this.call);
  String _key(Map<String,dynamic> scope) => 'cash-check-v1:${saleHash(scope)}:active';
  String _seal(Map<String,dynamic> value) => jsonEncode({...value,'integrity':saleHash(value)});
  Map<String,dynamic> _read(String raw, Map<String,dynamic> scope) {
    final record=saleObject(jsonDecode(raw)), seal=record.remove('integrity');
    if (seal!=saleHash(record) || saleJson(record['scope'])!=saleJson(scope)) {
      throw const FormatException('Conferência local incompatível. Nada foi enviado.');
    }
    return record;
  }
  Future<Map<String,dynamic>?> pending(Map<String,dynamic> scope) async {
    final raw=await store.read(_key(scope));return raw==null?null:_read(raw,scope);
  }
  Future<Map<String,dynamic>> record(Map<String,dynamic> scope, Map<String,dynamic> fields, bool Function() current) async {
    void check(){if(!current())throw StateError('Sessão substituída. Conferência preservada na origem.');}
    check();final key=_key(scope),old=await store.read(key);check();
    if(old!=null){
      final previous=_read(old,scope),status=saleObject(previous['result']??{})['status'];
      if(!['confirmed','rejected'].contains(status))throw StateError('Há conferência aguardando resultado. Use Consultar conferência; não registre novamente.');
      final history='$key:history:${saleObject(previous['command'])['requestId']}';
      final saved=await store.read(history);check();
      if(saved!=null&&saved!=old)throw const FormatException('Histórico local incompatível.');
      if(saved==null&&!await store.compareAndSet(history,null,old))throw StateError('Conferência alterada em outra janela.');
    }
    final revision=fields['expectedRevision'];
    if(revision is! num||!revision.isFinite||revision<0||revision>9007199254740991||revision%1!=0)throw ArgumentError('Revisão de referência inválida.');
    final command=<String,dynamic>{...fields,'expectedRevision':revision.toInt(),'schemaVersion':1,'scope':scope,'requestId':SaleMutationCommand.newIdentity()};
    final raw=_seal({'scope':scope,'command':command});check();
    if(!await store.compareAndSet(key,old,raw))throw StateError('Outra conferência foi preparada. Consulte o resultado.');
    check();
    Map<String,dynamic> response;
    try { response=await call('recordCashCheckV1',command); }
    on FirebaseFunctionsException catch(e) {
      final reason=e.details is Map?(e.details as Map)['reason']:null;
      if(e.code=='failed-precondition'&&['cash-reference-changed','opening-already-declared','opening-movement-inconsistent'].contains(reason)){
        response={'status':'rejected','requestId':command['requestId'],'reason':reason};
      }else{rethrow;}
    }
    check();
    if(response['requestId']!=command['requestId'])throw const FormatException('Resultado de outra conferência.');
    if(response['status']=='committed')return lookup(scope,current);
    if(response['status']=='rejected'){
      await store.compareAndSet(key,raw,_seal({'scope':scope,'command':command,'result':response}));check();return response;
    }
    throw const FormatException('Confirmação não comprovada. Consulte a conferência original.');
  }
  Future<Map<String,dynamic>> lookup(Map<String,dynamic> scope, bool Function() current) async {
    void check(){if(!current())throw StateError('Sessão substituída. Consulte na sessão original.');}
    check();final key=_key(scope),raw=await store.read(key);check();
    if(raw==null)throw StateError('Não há conferência original neste dispositivo.');
    final record=_read(raw,scope),command=saleObject(record['command']);
    final result=await call('getCashDayStateV1',{'schemaVersion':1,'scope':scope,
      'businessDate':command['businessDate'],'timezonePolicy':cashTimezonePolicy,'requestId':command['requestId']});
    check();
    if(result['requestId']!=command['requestId'])throw const FormatException('Identidade da conferência incompatível.');
    if(result['status']=='confirmed'){
      if(result['commandHash']!=saleHash(command)||result['storeId']!=scope['storeId']||result['actorUid']!=scope['uid']||
          result['businessDate']!=command['businessDate']||result['timezonePolicy']!=cashTimezonePolicy||result['kind']!=command['kind']||
          result['referenceHash']!=command['expectedReferenceHash']||result['revision']!=(command['expectedRevision'] as num)+1||
          result['countedCents']!=command['countedCents']||result['declaredOpeningCents']!=command['declaredOpeningCents']||
          result['recordedAtMs'] is! num||!(result['recordedAtMs'] as num).isFinite||(result['recordedAtMs'] as num)<=0) {
        throw const FormatException('Comprovante de conferência incompatível.');
      }
      await store.compareAndSet(key,raw,_seal({...record,'result':result}));check();
    }else if(result['status']!='not-recorded'){
      throw const FormatException('Resultado incerto. Nenhum reenvio foi realizado.');
    }
    return result;
  }
}

/// Session wrapper reuses commercial Auth/current-scope and the existing store.
class CashCheckSession {
  final String storeId;
  CashCheckSession(this.storeId);
  Future<T> _run<T>(Future<T> Function(CashCheckLedger,Map<String,dynamic>,bool Function()) action) {
    if(AppConfiguration.environment!=AppEnvironment.hml)throw StateError('Conferência disponível somente na candidata HML.');
    return withCommercialOperationSession(storeId:storeId,action:(service,scope,current) async {
      if(scope['projectId']!='store-connect-hml')throw StateError('Projeto incompatível com HML.');
      return action(CashCheckLedger(service.store,service.call),scope,current);
    });
  }
  Future<Map<String,dynamic>> load(CashPeriod period,{String? cursor}) => _run((ledger,scope,current) async {
    if(!period.singleDay)throw StateError('Escolha um único dia para conferir.');
    final result=await ledger.call('getCashDayStateV1',{'schemaVersion':1,'scope':scope,
      'businessDate':period.first.toIso8601String().substring(0,10),'timezonePolicy':cashTimezonePolicy,if(cursor!=null)'cursor':cursor});
    if(!current())throw StateError('Sessão substituída.');
    if(result['status']!='ready'||result['businessDate']!=period.first.toIso8601String().substring(0,10)||result['timezonePolicy']!=cashTimezonePolicy||
      result['revision'] is! num||result['referenceHash'] is! String||result['summary'] is! Map)throw const FormatException('Referência financeira não confirmada.');
    return result;
  });
  Future<Map<String,dynamic>?> pending() => _run((ledger,scope,current) async {
    final value=await ledger.pending(scope);if(!current())throw StateError('Sessão substituída.');return value;
  });
  Future<Map<String,dynamic>> record(Map<String,dynamic> fields) => _run((ledger,scope,current)=>ledger.record(scope,fields,current));
  Future<Map<String,dynamic>> lookup() => _run((ledger,scope,current)=>ledger.lookup(scope,current));
}
