import 'cash_visual_style.dart';
import 'package:flutter/material.dart';
import '../models/sale_payment_allocation.dart';
import '../services/cash_management.dart';
import '../services/cash_management_reader.dart';

String _money(dynamic cents)=>cents is int?paymentMoney(cents):'Indeterminado';
String _stamp(dynamic millis){
  if(millis is! num)return 'Horário do servidor indisponível';
  final d=CashPeriod.civil(DateTime.fromMillisecondsSinceEpoch(millis.toInt(),isUtc:true));
  return '${cashDate(d)} ${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';
}

class CashCheckPanel extends StatelessWidget {
  final CashManagementController controller;
  final Widget? trailingAction;
  const CashCheckPanel({super.key,required this.controller,this.trailingAction});
  Widget _comparisonCell(BuildContext context,String title,String value)=>Container(padding:const EdgeInsets.symmetric(horizontal:14,vertical:14),decoration:BoxDecoration(color:const Color(0xfff8f6fa),borderRadius:BorderRadius.circular(12)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(fontSize:13,color:cashMuted)),const SizedBox(height:4),FittedBox(fit:BoxFit.scaleDown,child:Text(value,style:TextStyle(fontSize:MediaQuery.sizeOf(context).width<=650?21:25,fontWeight:FontWeight.w700,color:cashInk)))]));
  @override Widget build(BuildContext context){
    final c=controller,r=c.protectedReference,latest=r?['latestCheck'];
    final recordedSummary=latest is Map ? latest['summary'] : null;
    final expectedAtCheck=recordedSummary is Map ? recordedSummary['expectedCash'] : (latest is Map ? null : c.summary?.knownExpectedCash);
    final ready=r!=null&&!c.loading&&!c.checkBusy&&c.period.singleDay;
    final unresolved=c.pendingCheck!=null&&!['confirmed','rejected'].contains((c.pendingCheck?['result'] as Map?)?['status']);
    final records=List<Map<String,dynamic>>.from((r?['history'] as List? ??[]).map((v)=>Map<String,dynamic>.from(v as Map)))..sort((a,b)=>(b['revision'] as num).compareTo(a['revision'] as num));
    final registerAction=FilledButton.icon(key:const Key('cash-official-check'),onPressed:ready&&!unresolved&&c.summary?.expectedCash!=null?()=>_edit(context,c,false):null,icon:const CashVisualIcon('check',color:Colors.white),label:const Text('Registrar conferência'));
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      cashVisualHeading('Fechamento de caixa','wallet',subtitle:'Conferência opcional, sem bloquear vendas.'),
      const SizedBox(height:14),
      Row(children:[Expanded(child:_comparisonCell(context,latest is Map?'Saldo esperado registrado':c.summary?.expectedCashIsPartial==true?'Saldo esperado parcial':'Saldo esperado',_money(expectedAtCheck))),const SizedBox(width:12),Expanded(child:_comparisonCell(context,'Valor contado',latest is Map?_money(latest['countedCents']):'Não contado'))]),
      const SizedBox(height:12),
      Container(padding:const EdgeInsets.symmetric(horizontal:16,vertical:13),decoration:BoxDecoration(color:latest is Map&&latest['differenceCents'] is int&&(latest['differenceCents'] as int)<0?cashRedBg:cashPale,borderRadius:BorderRadius.circular(12)),child:Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Diferença de caixa',style:TextStyle(fontSize:14,fontWeight:FontWeight.w700)),Text(latest is Map?'${latest['differenceCents'] is int?(latest['differenceCents'] as int)<0?'Falta em dinheiro':(latest['differenceCents'] as int)>0?'Sobra em dinheiro':'Contagem exata':'Diferença indeterminada'} · registrada':'Sem conferência registrada',style:const TextStyle(fontSize:12,color:cashMuted))])),Text(latest is Map?_money(latest['differenceCents']):'Indeterminada',style:TextStyle(fontSize:24,fontWeight:FontWeight.w700,color:latest is Map&&latest['differenceCents'] is int&&(latest['differenceCents'] as int)<0?cashRed:cashInk))])),
      const SizedBox(height:14),
      const Divider(color:cashLine),
      Wrap(alignment:WrapAlignment.spaceBetween,crossAxisAlignment:WrapCrossAlignment.center,spacing:12,runSpacing:8,children:[Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Saldo inicial declarado',style:TextStyle(fontSize:13,fontWeight:FontWeight.w600)),const SizedBox(height:4),Text(r!=null&&r['opening']==null?'Não declarado · referência ${_money(c.summary?.openingCents)}':_money((r?['opening'] as Map?)?['cents']),style:const TextStyle(fontSize:12,color:cashMuted))]),
        if(r?['opening'] is Map)OutlinedButton.icon(key:const Key('cash-consult-opening'),onPressed:c.loading?null:(){final opening=Map<String,dynamic>.from(r!['opening'] as Map),period=c.period.label;final history=records.where((item)=>item['kind']=='openingDeclaration').toList();showDialog<void>(context:context,builder:(dialogContext)=>AlertDialog(title:const Text('Saldo inicial declarado'),scrollable:true,content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Período: $period'),Text(_money(opening['cents']),style:const TextStyle(fontSize:24,fontWeight:FontWeight.w700)),Text(opening['movementId']!=null?'Troco vinculado a uma movimentação existente.':'Declaração auditada, sem movimentação artificial.'),for(final item in history)...[Text('${_stamp(item['recordedAtMs'])} · ${item['operatorName']??'Nome do operador indisponível'}'),if(item['note'] is String)Text(item['note'] as String)],const Text('Consulta somente de leitura. O saldo não é alterado nem transportado para outro dia.')]),actions:[TextButton(onPressed:()=>Navigator.pop(dialogContext),child:const Text('Fechar'))]));},icon:const CashVisualIcon('wallet'),label:const Text('Consultar saldo inicial')),
        if(r?['opening']==null)OutlinedButton.icon(key:const Key('cash-declare-opening'),onPressed:ready&&!unresolved?()=>_edit(context,c,true):null,icon:const Icon(Icons.account_balance_wallet_outlined),label:const Text('Declarar saldo inicial')),
      ]),
      const SizedBox(height:8),
      Text(latest is Map?'Conferido manualmente · ${_stamp(latest['recordedAtMs'])}':'Sem conferência registrada neste dia.'),
      if(r?['movementsAfterCheck']==true)const Text('Movimentos após a conferência. O registro original foi preservado; confira o resumo atualizado.'),
      if(r?['summary'] is Map && (r!['summary'] as Map)['lateMovements']==true)const Text('Há movimentos registrados ou sincronizados depois do período comercial.'),
      const Text('A conferência não bloqueia vendas nem ajusta valores. A sincronização de todas as filas de outros dispositivos não é comprovada por esta consulta.',style:TextStyle(fontSize:12,color:cashMuted)),
      if(c.checkError!=null)Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Text(c.checkError!,key:const Key('cash-check-error'))),
      if(c.checkMessage!=null)Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Semantics(liveRegion:true,child:Text(c.checkMessage!,key:const Key('cash-check-message')))),
      if(c.checkBusy)const LinearProgressIndicator(),
      const SizedBox(height:12),
      Wrap(spacing:12,runSpacing:10,children:[
        SizedBox(width:double.infinity,child:Row(children:[Expanded(child:registerAction),if(trailingAction!=null)...[const SizedBox(width:9),Expanded(child:trailingAction!)]])),
        if(c.pendingCheck!=null)OutlinedButton(key:const Key('cash-check-lookup'),onPressed:c.checkBusy?null:c.lookupCheck,child:const Text('Consultar conferência original')),
      ]),
      if(unresolved)const Padding(padding:EdgeInsets.only(top:8),child:Text('Há resultado de conferência ainda não confirmado. A intenção está preservada; consultar não reenvia.')),
      if(!c.period.singleDay)const Text('Escolha um único dia para registrar abertura ou conferência. O período continua disponível para consulta.'),
      const SizedBox(height:12),ExpansionTile(tilePadding:EdgeInsets.zero,title:const Text('Histórico de declarações e conferências',style:TextStyle(fontSize:13,fontWeight:FontWeight.w600)),children:[
      if(records.isEmpty)Text(r==null?'Histórico protegido ainda não consultado.':'Nenhum registro nesta página.'),
      for(final item in records)Container(margin:const EdgeInsets.only(top:10),padding:const EdgeInsets.all(12),decoration:BoxDecoration(border:Border.all(color:Theme.of(context).colorScheme.outlineVariant),borderRadius:BorderRadius.circular(14)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(item['kind']=='openingDeclaration'?'Saldo inicial declarado':'Conferência registrada',style:const TextStyle(fontWeight:FontWeight.w700)),
        Text('${_stamp(item['recordedAtMs'])} · ${item['operatorName']??'Nome do operador indisponível'}'),
        if(item['kind']=='openingDeclaration')Text('Saldo declarado: ${_money(item['declaredOpeningCents'])}')
        else ...[Text('Contado: ${_money(item['countedCents'])}'),Text('Esperado na conferência: ${_money((item['summary'] as Map?)?['expectedCash'])}'),Text('Diferença: ${_money(item['differenceCents'])}')],
        if(item['note'] is String&&(item['note'] as String).isNotEmpty)Text(item['note'] as String),
      ])),
      if(r?['nextCursor']!=null)TextButton(onPressed:c.checkBusy?null:c.loadCheckHistory,child:const Text('Carregar mais conferências')),
      const Text('Os registros são imutáveis. A página apresenta os registros recebidos por revisão; use Carregar mais para consultar os demais.'),
      ]),
    ]);
  }
}

Future<void> _edit(BuildContext context,CashManagementController c,bool opening) async {
  final amount=TextEditingController(),note=TextEditingController();String? linked;var busy=false;
  final selected=c.period.key;
  final eligible=c.summary?.facts.where((f)=>f.collection=='cash_flow'&&!f.id.startsWith('debt-payment-v1-')&&f.data['type']=='Entrada'&&cashProvenMethod(f,'store-connect-hml')=='Dinheiro').toList()??<CashFact>[];
  try{
    final route=DialogRoute<void>(context:context,barrierDismissible:false,builder:(context)=>StatefulBuilder(builder:(context,update){
      final cents=parsePaymentCents(amount.text),preview=cents==null?null:CashCountPreview(cents,c.summary?.expectedCash);
      return PopScope(canPop:!busy,child:AlertDialog(scrollable:true,title:Text(opening?'Declarar saldo inicial':'Conferir caixa'),content:SizedBox(width:460,child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text('Data: ${c.period.label}'),
        if(!opening)Text('${c.summary?.expectedCashIsPartial==true?'Saldo esperado parcial':'Saldo esperado'}: ${_money(c.summary?.knownExpectedCash)}'),
        if(!opening&&c.summary?.partialCashNotice!=null)Text(c.summary!.partialCashNotice!),
        const SizedBox(height:12),
        TextField(key:const Key('cash-official-amount'),controller:amount,enabled:!busy,keyboardType:const TextInputType.numberWithOptions(decimal:true),onChanged:(_)=>update((){}),decoration:InputDecoration(labelText:opening?'Saldo inicial (R\$)':'Dinheiro contado (R\$)',floatingLabelBehavior:FloatingLabelBehavior.never,filled:true)),
        if(opening&&eligible.isNotEmpty)...[const SizedBox(height:12),DropdownButtonFormField<String>(key:const Key('cash-opening-link'),value:linked,isExpanded:true,decoration:const InputDecoration(labelText:'Troco já lançado (opcional)',floatingLabelBehavior:FloatingLabelBehavior.never,filled:true),items:[for(final f in eligible)DropdownMenuItem(value:f.id,child:Text('${f.data['reason']??'Entrada'} · ${_money(cashCents(f.data['amount']))}',overflow:TextOverflow.ellipsis))],onChanged:busy?null:(value)=>update((){linked=value;final fact=eligible.firstWhere((f)=>f.id==value);amount.text=(cashCents(fact.data['amount'])!/100).toStringAsFixed(2).replaceAll('.',',');}))],
        const SizedBox(height:12),TextField(key:const Key('cash-official-note'),controller:note,enabled:!busy,maxLength:2048,maxLines:3,decoration:const InputDecoration(labelText:'Observação',floatingLabelBehavior:FloatingLabelBehavior.never,filled:true)),
        if(!opening)Text(preview?.description??'Informe uma contagem válida.'),
        const SizedBox(height:8),Text(opening?'Declaração opcional, sem movimentação artificial. Vincule o troco já lançado para não contá-lo duas vezes. Nenhum saldo é transportado de outro dia.':'O valor contado e a referência do servidor serão preservados. Uma diferença não gera ajuste financeiro automático.'),
        if(busy)const LinearProgressIndicator(),
      ])),actions:[TextButton(onPressed:busy?null:()=>Navigator.pop(context),child:const Text('Cancelar')),
        FilledButton(key:const Key('cash-official-submit'),onPressed:busy||cents==null||(!opening&&c.summary?.expectedCash==null)||c.period.key!=selected?null:()async{
          if(c.period.key!=selected){
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('O período mudou. Revise a data e os valores antes de conferir.')));
            Navigator.pop(context);return;
          }
          update(()=>busy=true);
          try{await c.recordCheck(opening?'openingDeclaration':'reconciliation',cents,note.text,openingMovementId:linked);}
          finally{if(context.mounted){update(()=>busy=false);Navigator.pop(context);}}
        },child:Text(opening?'Confirmar declaração':'Confirmar registro'))],
      ));
    }));
    await Navigator.of(context).push(route);
    await route.completed;
  }finally{amount.dispose();note.dispose();}
}
