import 'product_update_confirmation.dart';
import 'simple_product_callable.dart';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';


Map<String,dynamic> productStockSnapshot(Map<String,dynamic> data,{bool visible=false}) {
  final raw=data['lotes'] as List? ?? const [];
  final lots=raw.map((item){final lot=Map<String,dynamic>.from(item as Map);final date=lot['validade'];
    final ms=date is Timestamp?date.millisecondsSinceEpoch:date is DateTime?date.millisecondsSinceEpoch:lot['validadeMs'];
    return <String,dynamic>{'quantidade':lot['quantidade'],'validadeMs':ms};}).toList();
  if(!visible)return {'quantidade':data['quantidade'],'lotes':lots};
  final positive=lots.where((l)=>(l['quantidade'] as num)>0).toList();
  final quantity=raw.isEmpty?data['quantidade']:positive.fold<int>(0,(sum,l)=>sum+(l['quantidade'] as num).toInt());
  return {'quantidade':quantity,'lotes':positive};
}

Map<String, dynamic> buildProductUpdatePayload({
  required String productId,
  required String requestId,
  required Map<String, dynamic> data,
  Map<String,dynamic>? originalStock,
  bool safeSimpleEdit=false,
}) {
  final product = Map<String, dynamic>.from(data)..remove('name_lowercase');
  product['lotes'] = (data['lotes'] as List).map((raw) {
    final lot = Map<String, dynamic>.from(raw as Map);
    final validity = lot['validade'];
    final date = validity is Timestamp
        ? validity.toDate()
        : validity as DateTime;
    return <String, dynamic>{
      'quantidade': lot['quantidade'],
      'validadeMs': date.millisecondsSinceEpoch,
    };
  }).toList();
  if (product['fiscal'] is Map) {
    product['fiscal'] = Map<String, dynamic>.from(product['fiscal'] as Map)
      ..remove('updatedAt');
  }
  final result=<String,dynamic>{'productId':productId,'requestId':requestId,'product':product};
  if(safeSimpleEdit){
    if(originalStock==null)throw StateError('Saldo original indisponível. Reabra o produto antes de editar.');
    final expected=productStockSnapshot(originalStock);
    final unchanged=jsonEncode(productStockSnapshot(data,visible:true))==jsonEncode(productStockSnapshot(originalStock,visible:true));
    result['editContract']='simple-product-edit-1';
    result['stockIntent']=unchanged?{'mode':'preserve'}:{'mode':'replace','expected':expected};
  }
  return result;
}

class ProductUpdateService {
  Future<void> update({
    required String productId,
    required String requestId,
    required Map<String, dynamic> data,
    required Map<String, dynamic>? originalStock,
  }) async {
    final payload = buildProductUpdatePayload(
      productId: productId,
      requestId: requestId,
      data: data,
      originalStock: originalStock,
      safeSimpleEdit: true,
    );

    await confirmSimpleProductUpdate(
      payload,
      (command) async {
        return callSimpleProduct('updateProduct',command);
      },
      isUncertain: (error) => error is FirebaseFunctionsException &&
          const {'unknown', 'internal', 'unavailable', 'deadline-exceeded', 'cancelled'}
              .contains(error.code),
    );
  }
}
