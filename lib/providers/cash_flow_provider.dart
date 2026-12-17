import '../services/protected_web_operations.dart';
import 'package:flutter/material.dart';
import '../services/commercial_operation_service.dart';
import '../models/sale_payment_allocation.dart';
import '../services/hml_pilot_checkout.dart';

class CashFlowProvider with ChangeNotifier {
  final CommercialOperationService? operations;
  CashFlowProvider({this.operations});
  // HML Web only: observe the existing permanent pilot marker before any legacy
  // financial command. Errors fail closed; PROD and Android remain unchanged.
  Future<void> _requireLegacyCashAllowed(String storeId, bool Function() current) async {
    if (!current()) throw StateError('Sessão comercial substituída.');
    final router = await HmlPilotCheckout.open(storeId);
    if (router == null) return;
    try {
      if (await router.protected()) {
        throw StateError('Caixa manual indisponível nesta loja protegida.');
      }
    } finally {
      await router.close();
    }
    if (!current()) throw StateError('Sessão comercial substituída.');
  }

  CommercialOperationService _guardedOperations(CommercialOperationService service,
      Map<String, dynamic> scope, bool Function() current) => CommercialOperationService(
    store: service.store,
    call: (endpoint, command) async {
      // A lookup may return not-recorded after protection changed. Recheck at
      // each transport boundary, preserving the original service and its slot.
      await _requireLegacyCashAllowed(scope['storeId'] as String, current);
      if (!current()) throw StateError('Sessão comercial substituída.');
      return service.call(endpoint, command);
    },
  );

  Future<Map<String,dynamic>> addCashFlowEntry({required String description,required double amount,
    required String type,required String storeId,String category='Outros',DateTime? occurredAt,String? paymentMethod}) async {
    if(paymentMethod!=null&&!instantPaymentMethods.contains(paymentMethod))throw ArgumentError('Meio de pagamento inválido.');
    if(!amount.isFinite || amount<=0 || amount>1000000000 ||
      (amount*100-(amount*100).round()).abs()>0.00001 || !{'Entrada','Saída'}.contains(type) ||
      description.trim().isEmpty || description.length>2048 || category.trim().isEmpty || category.length>120 ||
      occurredAt!=null && (occurredAt.year<2000 || occurredAt.year>2101)) {
      throw ArgumentError('Revise valor, tipo, categoria e motivo.');
    }
    final result=await withCommercialOperationSession(storeId:storeId,service:operations,
      action:(service,scope,current) async {
        final protected=await ProtectedWebOperations().run(storeId,'cash',
          expectedScope:scope,isCurrent:current,fields:{'schemaVersion':1,
            'amountCents':(amount*100).round(),'type':type,'category':category.trim(),
            'reason':description.trim(),'occurredAtMs':(occurredAt??DateTime.now()).millisecondsSinceEpoch,if(paymentMethod!=null)'paymentMethod':paymentMethod});
        if(protected!=null)return protected;
        await _requireLegacyCashAllowed(scope['storeId'] as String, current);
        return _guardedOperations(service, scope, current).execute(operation:CommercialOperation.manualCash,
        scope:scope,isCurrent:current,intent:{'amountCents':(amount*100).round(),'type':type,
          'category':category.trim(),'reason':description.trim(),if(occurredAt!=null)'occurredAtMs':occurredAt.millisecondsSinceEpoch,if(paymentMethod!=null)'paymentMethod':paymentMethod});
      });
    if(result['status']!='confirmed')throw StateError('Movimentação não confirmada: ${result['status']}');
    notifyListeners();return result;
  }
  Future<Map<String,dynamic>?> inspectManualCash(String storeId) =>
      withCommercialOperationSession(
        storeId:storeId,service:operations,
        action:(service,scope,current) async {
          final routed = await ProtectedWebOperations().cashConsult(
            storeId,expectedScope:scope,isCurrent:current,lookup:false);
          if (routed != null) {
            return routed['pending'] as Map<String,dynamic>?;
          }
          await _requireLegacyCashAllowed(storeId,current);
          return service.inspectManualCash(scope,current);
        });

  Future<Map<String,dynamic>> lookupManualCashOnly(String storeId) =>
      withCommercialOperationSession(
        storeId:storeId,service:operations,
        action:(service,scope,current) async {
          final routed = await ProtectedWebOperations().cashConsult(
            storeId,expectedScope:scope,isCurrent:current,lookup:true);
          if (routed != null) {
            return routed['pending'] as Map<String,dynamic>;
          }
          await _requireLegacyCashAllowed(storeId,current);
          return _guardedOperations(service,scope,current)
              .lookupManualCashOnly(scope,current);
        });

  Future<Map<String,dynamic>> recover(String storeId) => withCommercialOperationSession(
    storeId:storeId,service:operations,action:(service,scope,current) async {
      final protected=await ProtectedWebOperations().run(storeId,'cash',
        expectedScope:scope,isCurrent:current,recoverOnly:true);
      if(protected!=null)return protected;
      // The existing recoverOnly implementation can send a frozen command after
      // not-recorded. Never invoke that legacy path for a protected store.
      await _requireLegacyCashAllowed(scope['storeId'] as String, current);
      return _guardedOperations(service, scope, current).execute(operation:CommercialOperation.manualCash,
        scope:scope,isCurrent:current,recoverOnly:true);
    });
  Future<void> beginNew(String storeId) => withCommercialOperationSession(storeId:storeId,service:operations,
    action:(service,scope,current) async {
      if(await ProtectedWebOperations().acknowledge(storeId,'cash',isCurrent:current))return;
      return service.acknowledge(CommercialOperation.manualCash,scope,current);
    });
}
