import '../../services/f15_admission.dart';
import '../../services/cash_management.dart' show CashFact;
import '../../widgets/cash_calendar_localizations.dart';
import '../../widgets/cash_visual_style.dart';
import '../../widgets/cash_payment_method.dart';
import '../../models/sale_payment_allocation.dart';
import 'dart:async';
import '../../services/cash_management_reader.dart';
import '../../widgets/cash_management_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/cash_flow_provider.dart';

class ManualCashScreen extends StatefulWidget {
  final String storeId;
  final CashReadSource? managementSource;
  const ManualCashScreen({super.key, required this.storeId, this.managementSource});
  @override
  State<ManualCashScreen> createState() => _ManualCashScreenState();
}

class _ManualCashScreenState extends State<ManualCashScreen> with WidgetsBindingObserver {
  late CashManagementController _cash;
  Timer? _dayTimer;
  bool _f15Enabled=false;
  int _admissionGeneration=0;
  Future<void> _confirmAdmission() async {
    final generation=++_admissionGeneration, store=widget.storeId;
    final allowed=await confirmF15Admission(store);
    if(mounted&&generation==_admissionGeneration&&widget.storeId==store)setState(()=>_f15Enabled=allowed);
  }
  void _openCash() {
    _cash = CashManagementController(storeId: widget.storeId, source: widget.managementSource);
    unawaited(_cash.refresh());
  }
  @override void initState() {
    super.initState(); _openCash(); unawaited(_confirmAdmission());
    WidgetsBinding.instance.addPostFrameCallback((_) {if(mounted)_restoreOriginal();});
    WidgetsBinding.instance.addObserver(this);
    _dayTimer = Timer.periodic(const Duration(seconds: 30), (_) => unawaited(_cash.tick(DateTime.now())));
  }
  @override void didUpdateWidget(covariant ManualCashScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.storeId != widget.storeId || oldWidget.managementSource != widget.managementSource) {
      _f15Enabled=false; unawaited(_confirmAdmission());
      _cash.dispose(); _openCash();_originalBlocked=true;_completed=false;
      WidgetsBinding.instance.addPostFrameCallback((_) {if(mounted)_restoreOriginal();});
    }
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_cash.tick(DateTime.now(), resume: true));
  }

  final _amount = TextEditingController(),
      _category = TextEditingController(text: 'Outros'),
      _reason = TextEditingController();
  String _type = 'Entrada';
  DateTime _date = DateTime.now();
  String? _paymentMethod;
  bool _busy = false, _completed = false, _originalBlocked = true;
  String _message = '';
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dayTimer?.cancel(); _cash.dispose();
    _amount.dispose();
    _category.dispose();
    _reason.dispose();
    super.dispose();
  }

  // Presentation only: unfamiliar transport outcomes remain uncertain.
  String _resultMessage(Map<String, dynamic> result, {required bool previous}) {
    switch (result['status']) {
      case 'confirmed':
        return previous || result['replayed'] == true
            ? 'Esta movimentação já foi registrada com sucesso.'
            : 'Movimentação registrada com sucesso!';
      case 'rejected':
        return 'Movimentação não registrada.';
      case 'pending':
        return 'Movimentação aguardando confirmação.';
      default:
        return 'Não foi possível confirmar o resultado. Consulte a situação da movimentação antes de registrar novamente.';
    }
  }

  String _errorMessage(Object error) {
    if (error is ArgumentError) return '${error.message ?? 'Revise os campos informados.'}';
    if (error is StateError) {
      final text = error.message;
      const prefix = 'Movimentação não confirmada: ';
      if (text.startsWith(prefix)) {
        return _resultMessage({'status': text.substring(prefix.length)}, previous: false);
      }
      // Keep specific pending, protected-store and changed-session explanations.
      return text;
    }
    return _resultMessage(const {}, previous: false);
  }

  Future<void> _run(Future<void> Function(CashFlowProvider) action) async {
    if (_busy) return;
    final provider = context.read<CashFlowProvider>();
    setState(() => _busy = true);
    try {
      await action(provider);
    } catch (e) {
      if (mounted) setState(() => _message = _errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreOriginal()=>_run((provider)async{
    final storeId=widget.storeId,previous=await provider.inspectManualCash(widget.storeId);
    if(!mounted||widget.storeId!=storeId)return;
    setState((){_originalBlocked=previous!=null;_completed=previous?['localTerminal']==true;
      _message=previous==null?'':previous['localTerminal']==true?'Movimentação anterior concluída. Use Nova movimentação para iniciar outra, preservando o histórico.':'Há uma movimentação anterior sem resultado definitivo. Consulte a original; nenhum reenvio será realizado.';});
  });

  Future<void> _submit() => _run((provider) async {
    if(_originalBlocked)throw StateError('Consulte a movimentação original antes de iniciar outra.');
    final amount = double.tryParse(_amount.text.replaceAll(',', '.'));
    if (amount == null) throw ArgumentError('Informe o valor.');
    final storeId = widget.storeId;
    final result = await provider.addCashFlowEntry(
      description: _reason.text,
      amount: amount,
      type: _type,
      storeId: storeId,
      category: _category.text,
      occurredAt: _date,
      paymentMethod: captureCashMethodHml?_paymentMethod:null,
    );
    if (mounted && widget.storeId == storeId) {
      setState(() {
        _completed = true;
        _message = _resultMessage(result, previous: false);
      });
      unawaited(_cash.refresh());
    }
  });
  Future<void> _recover() => _run((provider) async {
    final storeId = widget.storeId,
        result = await provider.lookupManualCashOnly(widget.storeId);
    if (mounted && widget.storeId == storeId) {
      setState(() {
        _completed = result['localTerminal']==true;
        _originalBlocked=true;
        _message = _resultMessage(result, previous: true);
      });
      if (result['status'] == 'confirmed') unawaited(_cash.refresh());
    }
  });
  Future<void> _next() => _run((provider) async {
    await provider.beginNew(widget.storeId);
    if (mounted) {
      setState(() {
        _completed = false;
        _originalBlocked=false;
        _paymentMethod=null;
        _amount.clear();
        _reason.clear();
        _date = DateTime.now();
        _message = 'Nova movimentação';
      });
    }
  });

  Color get _accent => cashPurple;
  String _dateText(DateTime date) => '${date.day.toString().padLeft(2,'0')}/${date.month.toString().padLeft(2,'0')}/${date.year}';
  InputDecoration _input(String label, IconData icon) => InputDecoration(
    hintText:label, filled:true,fillColor:const Color(0xfffaf8fc),
    contentPadding:const EdgeInsets.symmetric(horizontal:12,vertical:11),
    border:OutlineInputBorder(borderRadius:BorderRadius.circular(9),borderSide:const BorderSide(color:cashLine)),
    enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(9),borderSide:const BorderSide(color:cashLine)),
    focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(9),borderSide:const BorderSide(color:cashPurple,width:1.5)),
  );
  Widget _card({required Widget child})=>cashPanel(context,child);
  Widget _heading(String title,IconData icon,{String? subtitle})=>cashVisualHeading(title,'edit',subtitle:subtitle);
  Widget _label(String label)=>Padding(padding:const EdgeInsets.only(bottom:5),child:Text(label,style:const TextStyle(fontSize:12,fontWeight:FontWeight.w500,color:cashMuted)));
  Widget _form() => _card(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _heading('Lançamento manual', Icons.edit_note_rounded, subtitle: 'Registre uma entrada ou saída do caixa.'),
    const SizedBox(height: 16),
    Container(decoration:BoxDecoration(border:Border.all(color:cashLine),borderRadius:BorderRadius.circular(10)),clipBehavior:Clip.antiAlias,child:Row(children:[for(final type in ['Entrada','Saída'])Expanded(child:Semantics(selected:_type==type,child:TextButton.icon(style:TextButton.styleFrom(shape:const RoundedRectangleBorder(),padding:const EdgeInsets.symmetric(vertical:12),foregroundColor:type=='Entrada'?cashGreen:cashRed,backgroundColor:_type==type?(type=='Entrada'?cashGreenBg:cashRedBg):Colors.white),onPressed:_busy||_completed?null:()=>setState(()=>_type=type),icon:CashVisualIcon(type=='Entrada'?'in':'out',color:type=='Entrada'?cashGreen:cashRed),label:Text(type))))])),
    const SizedBox(height: 16),
    _label('Valor'),
    TextField(
      key: const Key('cash-amount'), controller: _amount,
      enabled: !_busy && !_completed,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: const TextStyle(fontSize:21,fontWeight:FontWeight.w700,color:cashInk),
      decoration: _input('R\$ 0,00', Icons.payments_outlined),
    ),
    const SizedBox(height: 11),
    if(captureCashMethodHml)...[_label('Meio de pagamento'),DropdownButtonFormField<String>(key:const Key('cash-payment-method'),value:_paymentMethod,decoration:_input('Selecionar meio (opcional)',Icons.payments_outlined),items:[for(final method in instantPaymentMethods)DropdownMenuItem(value:method,child:Text(method))],onChanged:_busy||_completed?null:(value)=>setState(()=>_paymentMethod=value)),const SizedBox(height:11)],
    _label('Categoria'),
    LayoutBuilder(builder:(context,constraints){
      final categories=<String>{'Outros',if(_category.text.trim().isNotEmpty)_category.text.trim(),
        for(final f in _cash.summary?.historyFacts??<CashFact>[])if(f.collection=='cash_flow'&&f.data['source']=='manual'&&f.data['type']==_type&&f.data['category'] is String&&(f.data['category'] as String).trim().isNotEmpty)(f.data['category'] as String).trim()}.toList()..sort();
      return DropdownMenu<String>(key:const Key('cash-category'),width:constraints.maxWidth,controller:_category,enabled:!_busy&&!_completed,enableSearch:false,enableFilter:false,requestFocusOnTap:true,hintText:'Categoria',helperText:'Categorias carregadas; pode digitar outra.',
        inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:const Color(0xfffaf8fc),contentPadding:const EdgeInsets.symmetric(horizontal:12,vertical:11),border:OutlineInputBorder(borderRadius:BorderRadius.circular(9),borderSide:const BorderSide(color:cashLine)),enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(9),borderSide:const BorderSide(color:cashLine)),focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(9),borderSide:const BorderSide(color:cashPurple,width:1.5))),
        dropdownMenuEntries:[for(final value in categories)DropdownMenuEntry(value:value,label:value)]);
    }),
    const SizedBox(height: 11),
    _label('Descrição'),
    TextField(key: const Key('cash-reason'), controller: _reason, enabled: !_busy && !_completed, minLines: 1, maxLines: 3, decoration: _input('Informar descrição', Icons.notes_rounded)),
    const SizedBox(height: 11),
    _label('Data'),
    OutlinedButton.icon(
      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal:12,vertical:12), alignment: Alignment.centerLeft, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))),
      onPressed: _busy || _completed ? null : () async {
        final picked = await showDatePicker(builder:cashCalendarPtBr,context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime(2101));
        if (picked != null && mounted) setState(() => _date = picked);
      },
      icon: const Icon(Icons.calendar_today_outlined, size: 18),
      label: Text(_dateText(_date)),
    ),
    const SizedBox(height: 16),
    if (_busy) ...[const LinearProgressIndicator(), const SizedBox(height: 12), const Text('Aguarde a confirmação da movimentação.'), const SizedBox(height: 12)],
    if (_message.isNotEmpty) ...[
      Container(key: const Key('cash-result'), padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: _accent.withValues(alpha: .09), borderRadius: BorderRadius.circular(9)), child: Semantics(liveRegion: true, child: Text(_message))),
      const SizedBox(height: 16),
    ],
    if (!_completed) FilledButton.icon(onPressed: _busy || _originalBlocked ? null : _submit, style: FilledButton.styleFrom(backgroundColor: _accent, foregroundColor: Theme.of(context).brightness == Brightness.dark ? Colors.black : Colors.white, padding: const EdgeInsets.symmetric(vertical:12)), icon: const CashVisualIcon('check',color:Colors.white), label: const Text('Registrar movimentação')),
    if (_completed) FilledButton.icon(onPressed: _busy ? null : _next, style: FilledButton.styleFrom(backgroundColor: _accent, foregroundColor: Theme.of(context).brightness == Brightness.dark ? Colors.black : Colors.white, padding: const EdgeInsets.symmetric(vertical:12)), icon: const Icon(Icons.add_rounded), label: const Text('Nova movimentação')),
    const SizedBox(height: 16),
    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(Icons.info_outline_rounded, size: 19, color: _accent), const SizedBox(width: 10),
      const Expanded(child: Text('Recebimentos de fiado são registrados pela conta do cliente.',style:TextStyle(fontSize:12,color:cashMuted))),
    ]),
  ]));

  Widget _history() => CashMovementHistory(controller: _cash);

  @override
  Widget build(BuildContext context) => CashVisualScope(child:Scaffold(
    backgroundColor: cashBackground,
    appBar: AppBar(backgroundColor:Colors.white,title:Row(children:[Image.asset('assets/images/logo.png',height:30,width:30),const SizedBox(width:10),Text(captureCashMethodHml?'Store&Connect · HML':'Store&Connect',style:const TextStyle(fontSize:18,fontWeight:FontWeight.w700,color:cashPurpleDark))]), actions: [
      IconButton(tooltip: 'Consultar movimentação', onPressed: _busy ? null : _recover, icon: const Icon(Icons.history)),
    ]),
    body: AnimatedBuilder(animation: _cash, builder: (context, _) => LayoutBuilder(builder: (context, constraints) => SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.symmetric(horizontal:constraints.maxWidth>650?22:14,vertical:constraints.maxWidth>650?22:17),
      child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1056), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CashDashboardHeader(controller: _cash),
        const SizedBox(height: 16),
        if (constraints.maxWidth > 650)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: _form()), const SizedBox(width: 16), Expanded(child: _history())])
        else ...[_form(), const SizedBox(height: 16), _history()],
        if(_f15Enabled)...[const SizedBox(height:16),CashClosingSection(controller:_cash)],
        const SizedBox(height:18),const Text('Store&Connect · Gestão de caixa',textAlign:TextAlign.center,style:TextStyle(fontSize:11,color:cashMuted)),
      ]))),
    ))),
  ));
}
