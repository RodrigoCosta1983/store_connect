import 'package:flutter/material.dart';
import '../firebase/app_environment.dart';
import '../models/sale_payment_allocation.dart';

/// Explicit classification only; null is cancellation (never assumed cash).
Future<String?> chooseCashPaymentMethod(BuildContext context) async {
  return showDialog<String>(context:context,builder:(context)=>SimpleDialog(
    title:const Text('Meio do recebimento'),
    children:[for(final method in instantPaymentMethods)SimpleDialogOption(
      onPressed:()=>Navigator.pop(context,method),child:Padding(padding:const EdgeInsets.all(8),child:Text(method))),
      SimpleDialogOption(onPressed:()=>Navigator.pop(context),child:const Text('Cancelar'))],
  ));
}
bool get captureCashMethodHml => AppConfiguration.environment==AppEnvironment.hml;

Widget cashPaymentMethodField({required ValueChanged<String?> onChanged}) => DropdownButtonFormField<String>(key:const Key('debt-payment-method'),decoration:const InputDecoration(labelText:'Meio de recebimento',border:OutlineInputBorder()),items:[for(final method in instantPaymentMethods)DropdownMenuItem(value:method,child:Text(method))],onChanged:onChanged);
