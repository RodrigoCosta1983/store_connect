// Synthetic picker/upload; no device, Storage request or commercial write.
// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:store_connect/services/variant_product_management.dart';
import 'package:store_connect/services/variant_product_registration.dart';
import 'package:store_connect/widgets/variant_product_management_dialog.dart';
import 'package:store_connect/widgets/variant_photo_picker.dart';
import 'pilot_web_transport_test.dart' show MemoryIntents;

final png=base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=');
class Picker extends ImagePickerPlatform {
 int calls=0;
 @override Future<XFile?> getImageFromSource({required ImageSource source,ImagePickerOptions options=const ImagePickerOptions()})async{
  expect(source,ImageSource.gallery);expect(options.imageQuality,50);expect(options.maxWidth,600);calls++;return XFile.fromData(png,mimeType:'image/png',name:'test.png');
 }
}
void main(){
 testWidgets('existing parent can select, preview, replace and remove photo without changing variant policies',(tester)async{
  await tester.binding.setSurfaceSize(const Size(1000,1300));addTearDown(()=>tester.binding.setSurfaceSize(null));
  final originalPicker=ImagePickerPlatform.instance,picker=Picker();ImagePickerPlatform.instance=picker;addTearDown(()=>ImagePickerPlatform.instance=originalPicker);
  const scope={'projectId':'demo-photo','storeId':'synthetic-store','uid':'synthetic-owner'};
  final inherited={'priceCents':{'mode':'inherit'},'imageUrl':{'mode':'inherit'}};
  final own={'priceCents':{'mode':'inherit'},'imageUrl':{'mode':'override','value':'https://example.invalid/own.png'}};
  final state=<String,dynamic>{'status':'available','scope':scope,'productId':'parent','canMutate':true,'fingerprint':'fp',
   'f10Admission':{'contract':'f10-independent-online-1','epoch':1},'rows':[
    {'variantId':null,'data':{'name':'Camiseta','attributeDefinitions':<dynamic>[],'isArchived':false,'quantidade':0,'lotes':<dynamic>[]},'commercial':{'configuration':<String,dynamic>{'priceCents':1000}}},
    {'variantId':'inherited','data':{'name':'Herdada','attributes':<dynamic>[],'isArchived':false,'quantidade':5,'lotes':<dynamic>[]},'commercial':{'configuration':inherited}},
    {'variantId':'own','data':{'name':'Própria','attributes':<dynamic>[],'isArchived':false,'quantidade':3,'lotes':<dynamic>[]},'commercial':{'configuration':own}},
   ]};
  final originalInherited=jsonEncode(inherited),originalOwn=jsonEncode(own),store=MemoryIntents(),commands=<Map<String,dynamic>>[];var uploads=0;
  final transport=VariantProductRegistration(store:store,scope:scope,currentScope:()async=>scope,call:(endpoint,data)async{
   if(endpoint=='getVariantProductManagementStateV1')return state;
   if(endpoint=='getVariantProductManagementResultV1')return{'status':'not-recorded','requestId':data['requestId']};
   expect(endpoint,'manageVariantProductV1');expect(data['action'],'editParent');expect(data['variantId'],isNull);commands.add(data);
   state['rows'][0]['commercial']['configuration']=Map<String,dynamic>.from(data['changes']['commercial']);
   return{'status':'confirmed','requestId':data['requestId']};
  });
  await tester.pumpWidget(MaterialApp(home:VariantProductManagementDialog(storeId:'synthetic-store',productId:'parent',
   factory:(_)async=>VariantProductManagement(transport),uploadPhoto:(photo,id)async{uploads++;expect(photo.bytes,png);expect(id,startsWith('parent-'));return'https://example.invalid/parent-$uploads.png';})));
  await tester.pumpAndSettle();
  for(final operation in ['add','replace','remove']){
   await tester.tap(find.text('Editar cadastro').first);await tester.pumpAndSettle();
   expect(find.byType(VariantPhotoPicker),findsOneWidget);expect(tester.widget<CircleAvatar>(find.byType(CircleAvatar)).radius,40);
   if(operation=='remove'){await tester.tap(find.text('Remover foto'));await tester.pumpAndSettle();expect(tester.widget<CircleAvatar>(find.byType(CircleAvatar)).backgroundImage,isNull);}
   else{final before=uploads;await tester.tap(find.text(operation=='add'?'Selecionar foto':'Substituir foto'));await tester.pumpAndSettle();expect(tester.widget<CircleAvatar>(find.byType(CircleAvatar)).backgroundImage,isA<MemoryImage>());expect(uploads,before);}
   final reason=find.byWidgetPredicate((w)=>w is TextField&&w.decoration?.labelText=='Motivo obrigatório (inclui exceção de custo)');await tester.ensureVisible(reason);await tester.enterText(reason,'Foto principal');
   await tester.tap(find.text('Salvar alteração'));await tester.pumpAndSettle();
  }
  expect(picker.calls,2);expect(uploads,2);expect(commands.length,3);
  expect(commands[0]['changes']['commercial']['imageUrl'],'https://example.invalid/parent-1.png');expect(commands[1]['changes']['commercial']['imageUrl'],'https://example.invalid/parent-2.png');expect(commands[2]['changes']['commercial'].containsKey('imageUrl'),false);
  expect(jsonEncode(inherited),originalInherited);expect(jsonEncode(own),originalOwn);expect(state['rows'][1]['data']['quantidade'],5);expect(state['rows'][2]['data']['quantidade'],3);
  await tester.pumpWidget(const SizedBox.shrink());expect(tester.takeException(),isNull);
 });
}
