import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../firebase/app_environment.dart';
import 'protected_web_operations.dart';
import 'prod_f10_target.dart';
import 'sale_mutation_command.dart';

Future<Map<String,dynamic>> callSimpleProduct(String endpoint,
    Map<String,dynamic> payload, {FirebaseFunctions? functions}) async {
  if (!{'createProduct','updateProduct'}.contains(endpoint)) {
    throw ArgumentError('Endpoint de produto inválido.');
  }
  if (kIsWeb && AppConfiguration.environment == AppEnvironment.production) {
    final app = Firebase.app(), auth = FirebaseAuth.instance;
    final uid = auth.currentUser?.uid;
    if (uid == null) throw StateError('Autenticação obrigatória.');
    final profile = await FirebaseFirestore.instance.collection('users').doc(uid)
        .get(const GetOptions(source:Source.server));
    final storeId = profile.data()?['storeId'];
    if (auth.currentUser?.uid != uid || storeId is! String ||
        profile.metadata.hasPendingWrites || profile.metadata.isFromCache) {
      throw StateError('Vínculo da loja não confirmado.');
    }
    if (isProdF10WebStore(storeId)) {
      final result = await ProtectedWebOperations().run(storeId,
        endpoint == 'createProduct' ? 'productCreate' : 'productUpdate',
        fields:protectedProductFields(payload),
        expectedScope:{'projectId':app.options.projectId,'storeId':storeId,'uid':uid},
        isCurrent:()=>auth.currentUser?.uid == uid,
        recoverOnly:payload['queryOnly'] == true, acknowledgeConfirmed:true);
      if (result != null) return result;
    }
  }
  final response = await (functions ?? FirebaseFunctions.instance).httpsCallable(endpoint,
      options:HttpsCallableOptions(timeout:const Duration(seconds:30))).call(payload);
  return saleObject(response.data);
}
