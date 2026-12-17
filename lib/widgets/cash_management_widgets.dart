import 'cash_calendar_localizations.dart';
import 'cash_check_panel.dart';
import 'cash_visual_style.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import '../models/sale_payment_allocation.dart';
import '../services/cash_management.dart';
import '../services/cash_management_reader.dart';
import '../services/cash_management_pdf.dart';

Widget cashPanel(BuildContext context, Widget child) => Container(
 decoration:BoxDecoration(color:Colors.white,border:Border.all(color:cashLine),borderRadius:BorderRadius.circular(16),boxShadow:const [BoxShadow(color:Color(0x04322044),blurRadius:7,offset:Offset(0,2))]),
 padding:MediaQuery.sizeOf(context).width<=650?const EdgeInsets.all(16):const EdgeInsets.symmetric(horizontal:22,vertical:20),child:child);
String _money(int? cents)=>cents==null?'Indeterminado':paymentMoney(cents);
Widget _line(String label,String value)=>cashVisualLine(label,value);

class CashDashboardHeader extends StatelessWidget {
 final CashManagementController controller;
 const CashDashboardHeader({super.key,required this.controller});
 Future<void> _select(BuildContext context,bool range)async{
  final today=CashPeriod.today(DateTime.now()).first,c=controller;
  if(range){final chosen=await showDateRangePicker(builder:cashCalendarPtBr,context:context,firstDate:DateTime(2000),lastDate:today,initialDateRange:DateTimeRange(start:c.period.first,end:c.period.last));if(chosen!=null)await c.select(CashPeriod(chosen.start,chosen.end));}
  else{final chosen=await showDatePicker(builder:cashCalendarPtBr,context:context,firstDate:DateTime(2000),lastDate:today,initialDate:c.period.first);if(chosen!=null)await c.select(CashPeriod(chosen,chosen));}
 }
 @override Widget build(BuildContext context){
  final c=controller,s=c.summary,ready=s!=null&&s.complete&&!c.loading;
  Widget dateAction(String label,String icon,VoidCallback action,{bool selected=false})=>OutlinedButton.icon(style:OutlinedButton.styleFrom(backgroundColor:selected?cashPale:Colors.white,foregroundColor:cashPurpleDark,side:const BorderSide(color:cashLine),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(9)),padding:const EdgeInsets.symmetric(horizontal:12,vertical:10),textStyle:const TextStyle(fontSize:13,fontWeight:FontWeight.w600)),onPressed:action,icon:CashVisualIcon(icon,size:18),label:Text(label));
  return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const CashVisualIcon('wallet',size:29),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Gestão de caixa',style:TextStyle(fontSize:MediaQuery.sizeOf(context).width<=650?22:27,fontWeight:FontWeight.w700,letterSpacing:-.9,color:cashInk)),Text('${c.period.label} · ${c.storeName}',key:const Key('cash-commercial-period'),style:const TextStyle(fontSize:13,color:cashMuted))])),IconButton(tooltip:'Atualizar',onPressed:c.loading?null:c.refresh,icon:const CashVisualIcon('refresh'))]),
   const SizedBox(height:19),
   Wrap(alignment:WrapAlignment.spaceBetween,crossAxisAlignment:WrapCrossAlignment.center,spacing:12,runSpacing:12,children:[Wrap(spacing:7,runSpacing:7,children:[dateAction('Hoje','check',()=>c.select(CashPeriod.today(DateTime.now()),followToday:true),selected:c.today),dateAction('Escolher data','calendar',()=>_select(context,false),selected:!c.today&&c.period.singleDay),dateAction('Período','calendar',()=>_select(context,true),selected:!c.today&&!c.period.singleDay),if(!c.today)dateAction('Voltar para hoje','calendar',()=>c.select(CashPeriod.today(DateTime.now()),followToday:true))]),Container(padding:const EdgeInsets.symmetric(horizontal:11,vertical:6),decoration:BoxDecoration(color:cashGreenBg,borderRadius:BorderRadius.circular(30)),child:Row(mainAxisSize:MainAxisSize.min,children:[Container(width:7,height:7,decoration:const BoxDecoration(color:cashGreen,shape:BoxShape.circle)),const SizedBox(width:7),Text(c.protectedReference?['latestCheck'] is Map?'Conferido manualmente':c.period.state(DateTime.now()),style:const TextStyle(color:cashGreen,fontSize:12,fontWeight:FontWeight.w600))]))]),
   if(c.loading)const Padding(padding:EdgeInsets.symmetric(vertical:12),child:LinearProgressIndicator()),
   if(c.error!=null)Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Text(c.error!,key:const Key('cash-read-error'))),
   if(c.hasMore)const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('Resultado parcial. Carregue as próximas páginas antes de considerar os totais.',key:Key('cash-partial'))),
   if(s!=null&&!s.complete&&!c.hasMore)const Text('Há registros inconsistentes ou não confirmados. Totais não consolidados.'),
   if(c.changedSinceRead)const Text('Movimentos diferentes da consulta anterior. Reconfira os valores.'),
   const SizedBox(height:16),
   cashPanel(context,Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    const Text('Total geral de vendas',style:TextStyle(fontSize:14,color:cashMuted,fontWeight:FontWeight.w600)),
    Text(ready?paymentMoney(s.totalSales):'Não consolidado',key:const Key('cash-sales-total'),style:const TextStyle(fontSize:35,fontWeight:FontWeight.w700,letterSpacing:-1.3,color:cashGreen)),
    const SizedBox(height:15),
    LayoutBuilder(builder:(_,constraints){final count=MediaQuery.sizeOf(context).width<=650?2:3;return Wrap(spacing:10,runSpacing:10,children:[for(final method in ['Dinheiro','PIX','Cartão de débito','Cartão de crédito','Fiado','Não classificado'])SizedBox(width:(constraints.maxWidth-10*(count-1))/count,child:Container(padding:EdgeInsets.symmetric(horizontal:MediaQuery.sizeOf(context).width<=650?10:15,vertical:13),decoration:BoxDecoration(color:cashPale,border:Border.all(color:const Color(0xffeee7f4)),borderRadius:BorderRadius.circular(12)),child:Row(children:[CashVisualIcon(method=='Dinheiro'?'cash':method=='PIX'?'pix':method.startsWith('Cartão')?'card':method=='Fiado'?'users':'other',size:25),SizedBox(width:MediaQuery.sizeOf(context).width<=650?7:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(method,style:const TextStyle(fontSize:12,color:cashMuted)),const SizedBox(height:3),FittedBox(fit:BoxFit.scaleDown,alignment:Alignment.centerLeft,child:Text(ready?paymentMoney(s.sales[method]??0):'Não consolidado',style:TextStyle(fontSize:MediaQuery.sizeOf(context).width<=650?17:19,fontWeight:FontWeight.w700,letterSpacing:-.35,color:cashInk)))]))])))]);}),
    const SizedBox(height:11),const Text('Vendas confirmadas no período. Fiado não representa recebimento imediato.',style:TextStyle(fontSize:12,color:cashMuted)),
   ])),const SizedBox(height:16),
   cashPanel(context,Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    cashVisualHeading('Resumo financeiro do caixa','cash'),const SizedBox(height:13),
    cashVisualLine('Saldo inicial / Troco',ready?_money(s.openingCents):'Indeterminado',color:cashGreen),
    cashVisualLine(s!=null&&!s.cashSalesComplete?'Vendas conhecidas em dinheiro':'Vendas em dinheiro',ready?paymentMoney(s.cashSales):'Não consolidado',color:cashGreen),
    cashVisualLine(s!=null&&!s.cashDebtComplete?'Recebimentos conhecidos de fiado em dinheiro':'Recebimentos de fiado em dinheiro',ready?paymentMoney(s.cashDebt):'Não comprovado',color:cashGreen),
    cashVisualLine(s!=null&&!s.otherCashInComplete?'Outras entradas conhecidas em dinheiro':'Outras entradas em dinheiro',ready?paymentMoney(s.otherCashIn):'Não comprovado',color:cashGreen),
    const Divider(color:cashLine,height:18),
    cashVisualLine(s!=null&&s.cashIn==null?'Subtotal de entradas conhecidas (sem saldo inicial)':'Subtotal de entradas (sem saldo inicial)',ready?_money(s.knownCashIn):'Indeterminado',color:cashGreen,bold:true),
    cashVisualLine(s!=null&&!s.cashOutComplete?'Saídas conhecidas em dinheiro':'Saídas em dinheiro',ready?'− ${paymentMoney(s.cashOut)}':'Não comprovado',color:cashRed),
    cashVisualLine(s!=null&&s.netCash==null?'Movimento líquido parcial':'Movimento líquido',ready?_money(s.knownNetCash):'Indeterminado',bold:true),const Divider(color:cashLine,height:18),
    Container(padding:const EdgeInsets.symmetric(horizontal:18,vertical:16),decoration:BoxDecoration(color:cashGreenBg,border:Border.all(color:const Color(0xffdfede3)),borderRadius:BorderRadius.circular(13)),child:Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(s!=null&&s.expectedCashIsPartial?'Saldo esperado parcial em dinheiro':'Saldo esperado em dinheiro',style:TextStyle(fontSize:13,fontWeight:FontWeight.w600,color:Color(0xff3f6750))),const SizedBox(height:3),FittedBox(fit:BoxFit.scaleDown,child:Text(ready?_money(s.knownExpectedCash):'Indeterminado',style:TextStyle(fontSize:MediaQuery.sizeOf(context).width<=650?27:32,fontWeight:FontWeight.w700,letterSpacing:-1,color:cashGreen)))])),const SizedBox(width:10),const CashVisualIcon('wallet',size:35,color:cashGreen)])),
    const SizedBox(height:11),Wrap(spacing:22,runSpacing:6,children:[Text('Recebimentos de contas de clientes: ${ready?paymentMoney(s.debtReceived):'Não consolidado'}',style:const TextStyle(fontSize:12,color:cashMuted)),Text('Movimentos sem meio comprovado: ${ready?paymentMoney(s.unclassifiedMovements):'Não consolidado'}',style:const TextStyle(fontSize:12,color:cashMuted))]),
    if(s?.partialCashNotice!=null)Padding(padding:const EdgeInsets.only(top:8),child:Text(s!.partialCashNotice!,key:const Key('cash-partial-known-notice'),style:const TextStyle(fontSize:12,color:cashMuted))),
    if(s!=null)...s.warnings.toSet().map((text)=>Padding(padding:const EdgeInsets.only(top:8),child:Text(text,style:const TextStyle(fontSize:12,color:cashMuted)))),
    if(ready)ExpansionTile(key:const Key('cash-method-breakdown'),tilePadding:EdgeInsets.zero,title:const Text('Recebimentos e movimentos por meio',style:TextStyle(fontSize:13,color:cashMuted)),children:[
     const Text('Meios ausentes não são presumidos como dinheiro. O troco vinculado permanece no histórico, sem duplicar o saldo físico.'),
     for(final group in {'Recebimentos de contas':s.debtByMethod,'Entradas manuais':s.manualInByMethod,'Saídas manuais':s.manualOutByMethod}.entries)Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(group.key,style:const TextStyle(fontWeight:FontWeight.w700)),for(final entry in group.value.entries)_line(entry.key,paymentMoney(entry.value))]),
     const Text('Registros sem data não são atribuídos artificialmente ao período. A consulta não comprova sincronização das filas de outros dispositivos.'),
    ]),
   ])),
  ]);
 }
}

class CashClosingSection extends StatelessWidget {
 final CashManagementController controller;const CashClosingSection({super.key,required this.controller});
 @override Widget build(BuildContext context)=>CashVisualScope(child:cashPanel(context,Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[CashCheckPanel(controller:controller,trailingAction:OutlinedButton.icon(onPressed:controller.summary!=null&&controller.summary!.complete&&!controller.loading?()async{final period=controller.period,summary=controller.summary!;final bytes=await cashManagementPdf(summary:summary,period:period,storeName:controller.storeName,checkReference:controller.protectedReference);if(!context.mounted||controller.period.key!=period.key||controller.summary!=summary||controller.loading)return;await Printing.sharePdf(bytes:bytes,filename:'gestao-caixa-${period.first.toIso8601String().substring(0,10)}.pdf');}:null,icon:const CashVisualIcon('report'),label:const Text('Gerar PDF')))])));
}

Future<void> showCashCountPreview(BuildContext context,CashManagementController c)async{
 final amount=TextEditingController(),note=TextEditingController();
 try{await showDialog<void>(context:context,builder:(context)=>StatefulBuilder(builder:(context,update){final cents=parsePaymentCents(amount.text),preview=cents==null?null:CashCountPreview(cents,c.summary?.expectedCash);return AlertDialog(title:const Text('Conferência do caixa — prévia'),scrollable:true,content:SizedBox(width:430,child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text('Período: ${c.period.label}'),Text('${c.summary?.expectedCashIsPartial==true?'Saldo esperado parcial':'Saldo esperado'}: ${_money(c.summary?.knownExpectedCash)}'),if(c.summary?.partialCashNotice!=null)Text(c.summary!.partialCashNotice!),TextField(key:const Key('cash-counted'),controller:amount,onChanged:(_)=>update((){}),keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Dinheiro contado (R\$)',floatingLabelBehavior:FloatingLabelBehavior.never)),TextField(controller:note,maxLines:3,decoration:const InputDecoration(labelText:'Observação',floatingLabelBehavior:FloatingLabelBehavior.never)),Text(preview?.description??'Informe uma contagem válida.'),const Text('Prévia local, sem gravação. Vendas continuam permitidas.')])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Fechar prévia'))]);}));}finally{amount.dispose();note.dispose();}
}

class CashMovementHistory extends StatelessWidget {
  final CashManagementController controller;
  final bool showConsultAction;
  const CashMovementHistory({super.key, required this.controller,this.showConsultAction=true});
  @override Widget build(BuildContext context) {
    final c = controller, s = c.summary;
    return cashPanel(context, Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      cashVisualHeading('Histórico de movimentos','history'),
      Text(c.period.label),
      if (c.loading) const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator()),
      if (c.error != null) Text(c.error!),
      if (s != null && s.historyFacts.isEmpty && !c.loading) Text(c.hasMore ? 'Sem registros nas páginas recebidas. Consulta parcial.' : 'Nenhum registro datado encontrado neste recorte.'),
      if (s != null) for (final fact in s.historyFacts) _entry(context, fact, c),
      if(showConsultAction)Padding(padding:const EdgeInsets.only(top:16),child:OutlinedButton.icon(key:const Key('cash-consult-history'),onPressed:()=>showDialog<void>(context:context,builder:(dialogContext)=>AlertDialog(title:const Text('Consultar histórico'),content:SizedBox(width:760,height:MediaQuery.sizeOf(dialogContext).height*.65,child:SingleChildScrollView(child:AnimatedBuilder(animation:c,builder:(_,__)=>CashMovementHistory(controller:c,showConsultAction:false)))),actions:[TextButton(onPressed:()=>Navigator.pop(dialogContext),child:const Text('Fechar'))])),icon:const CashVisualIcon('history'),label:const Text('Consultar histórico'))),
      if (c.hasMore) Padding(padding: const EdgeInsets.only(top: 12), child: OutlinedButton(onPressed: c.loading ? null : c.more, child: const Text('Carregar mais movimentos'))),
      if(!showConsultAction)...[
      const SizedBox(height: 12),
      OutlinedButton.icon(onPressed: s != null && s.complete && !c.loading ? () => showCashCountPreview(context, c) : null, icon: const Icon(Icons.fact_check_outlined), label: Text(c.checks==null?'Conferir / fechar caixa':'Prévia local da contagem')),
      const SizedBox(height: 12),
      const Text('Consulte todas as páginas para concluir o intervalo. Registros sem data comprovada não são colocados em um dia presumido.'),
      ],
    ]));
  }
  Widget _entry(BuildContext context, CashFact f, CashManagementController c) {
    final sale = f.collection == 'sales', type = sale ? 'Venda' : f.data['type'];
    final debt = !sale && cashDebtConfirmed(f, 'store-connect-hml');
    final rawUid = debt ? (f.receipt ?? const <String,dynamic>{})['actorUid'] : (f.data['operatorUid'] ?? f.data['createdBy'] ?? f.data['syncedBy']);
    final name = rawUid is String ? c.operatorNames[rawUid] : null;
    final operator = name ?? (rawUid is String && rawUid.isNotEmpty ? 'Nome do operador indisponível.' : 'Operador não registrado');
    final amount = cashCents(f.data[sale ? 'totalAmount' : 'amount']);
    final pending = f.pending || f.data['status'] != null && f.data['status'] != 'confirmed' || f.data['state'] != null && f.data['state'] != 'confirmed';
    final out = type == 'Saída', color = out ? cashRed : cashGreen;
    final description = sale ? 'Venda • ${f.data['paymentMethod'] ?? 'Meio não informado'}' : debt ? (cashCustomerReceiptDescription(f, 'store-connect-hml') ?? 'Recebimento de conta de cliente') : f.data['description'] is String ? f.data['description'] as String : 'Movimentação';
    return Container(padding:const EdgeInsets.symmetric(vertical:14),decoration:const BoxDecoration(border:Border(bottom:BorderSide(color:cashLine))),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Container(width:35,height:35,decoration:BoxDecoration(color:out?cashRedBg:cashGreenBg,borderRadius:BorderRadius.circular(10)),child:Center(child:CashVisualIcon(out?'out':'in',color:out?cashRed:cashGreen))),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(description,style:const TextStyle(fontSize:13,fontWeight:FontWeight.w700,color:cashInk)),const SizedBox(height:2),Text('$type · ${sale?f.data['paymentMethod']??'Meio não informado':cashProvenMethod(f,'store-connect-hml')??'Meio não comprovado'}',style:const TextStyle(fontSize:12,color:cashMuted))])),const SizedBox(width:8),Text(amount==null?'Indisponível':'${sale?'':out?'− ':'+ '}${paymentMoney(amount)}',style:TextStyle(fontSize:14,fontWeight:FontWeight.w700,color:color))]),
      if(pending)const Text('Não consolidado — confirmação pendente ou estado não reconhecido.'),
      if(!showConsultAction)ExpansionTile(tilePadding:EdgeInsets.zero,childrenPadding:EdgeInsets.zero,title:const Text('Detalhes do movimento',style:TextStyle(fontSize:11,color:cashMuted)),children:[Text('$type${sale?'':' · ${f.data['category']??'Categoria não informada'}'}'),Text(operator),if(f.date!=null)Text('Data comercial: ${cashDate(CashPeriod.civil(f.date!))}'),if(f.recordedAt!=null)Text('Registro / sincronização: ${cashDate(CashPeriod.civil(f.recordedAt!))}')]),
    ]));
  }
}
