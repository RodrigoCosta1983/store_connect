import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../data/local/sale_mutation_store.dart';
import '../data/local/sale_mutation_store_factory.dart';
import '../data/local/variant_intent_store.dart';
import '../data/local/variant_intent_store_factory.dart';
import 'commercial_checkout_legacy_guard.dart';
import 'sale_mutation_command.dart';
/// Read-only inspection. Never acknowledges, converts, claims or deletes an old
/// intent. Unknown formats fail closed, including records without a provable scope.
Future<void> requireNoOldWebIntent(Map<String,dynamic> scope,
    SaleMutationStore sales, VariantIntentStore variants) async {
  await requireNoActiveCommercialCheckout(scope['projectId'],scope['storeId'],borrowedStore:sales);
  Future<void> inspect(List<String> keys,Future<String?> Function(String) read) async {
    for(final key in keys) {
      if(key.startsWith('pharmacy-routing:') || key.startsWith('checkout-v1:pilot-simple:') ||
          key.contains(':resolved:') || key.contains(':archive:')) { continue; }
      final raw=await read(key);
      if(raw==null)throw StateError('Registro local indisponível; não iniciar operação.');
      final data=saleObject(jsonDecode(raw));
      if(data.containsKey('integrity')) {
        final unsigned={...data}..remove('integrity');
        if(data['integrity']!=saleHash(unsigned))throw StateError('Registro local inválido; preserve a intenção.');
      }
      final candidate=data['scope'] ?? (data['command'] is Map ? data['command']['scope'] : null);
      if(candidate is Map && (candidate['storeId']!=scope['storeId'] || candidate['projectId']!=scope['projectId'])) continue;
      // These exact records are read caches/observations, not active intents.
      // Their separate active pointer/family lock is still inspected above.
      if(key.startsWith('f10-sale-quotes:') && data['integrity']!=null &&
          data.keys.toSet().difference({'scope','quote','integrity'}).isEmpty &&
          data['quote'] is Map && data['quote']['status']=='available') { continue; }
      if(key.startsWith('checkout-v1:f10-variant-sale:') && key.contains(':observation:') &&
          data['integrity']!=null && data.keys.toSet().difference({'scope','command','observation','integrity'}).isEmpty &&
          data['observation'] is Map) { continue; }
      final state=data['status'] ?? data['state'];
      if(!['acknowledged','confirmed','rejected','abandoned','idle'].contains(state)) {
        throw StateError('Há intenção antiga ou não reconhecida neste navegador. Consulte o comprovante original; nada foi reenviado.');
      }
    }
  }
  await inspect(await sales.keys(''),sales.read);
  await inspect(await variants.keys(''),variants.read);
}


Future<void> inspectPharmacyBrowserQueues(Map<String,dynamic> scope,
 {SaleMutationStore? borrowedSales,VariantIntentStore? borrowedVariants,
 Future<bool> Function()? sdkHasPendingWrites}) async {
 final sales=borrowedSales??await openSaleMutationStore();
 VariantIntentStore? variants;
 try {
  variants=borrowedVariants??await openVariantIntentStore();
  await requireNoOldWebIntent(scope,sales,variants);
  if(sdkHasPendingWrites!=null) {
   if(await sdkHasPendingWrites())throw StateError('Há gravação Firestore local pendente. Não reenviar ou trocar de protocolo.');
  } else {
   for(final collection in ['sales','products','cash_flow']) {
    final snapshot=await FirebaseFirestore.instance.collection('stores').doc(scope['storeId']).collection(collection)
      .get(const GetOptions(source:Source.cache));
    if(snapshot.metadata.hasPendingWrites||snapshot.docs.any((d)=>d.metadata.hasPendingWrites)) {
     throw StateError('Há gravação Firestore local pendente. Preserve a operação original.');
    }
   }
  }
 } finally {
  if(borrowedSales==null)await sales.close();
  if(borrowedVariants==null)await variants?.close();
 }
}
