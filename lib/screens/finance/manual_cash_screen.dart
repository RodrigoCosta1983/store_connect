import 'dart:async';
import 'package:flutter/material.dart';
import 'legacy_manual_cash_screen.dart';
import '../../services/f15_admission.dart';
import '../../services/cash_management_reader.dart';
import '../../widgets/cash_management_widgets.dart';

/// F15 is opt-in; the original PROD movement screen remains available.
class ManualCashScreen extends StatefulWidget {
  final String storeId;
  const ManualCashScreen({super.key, required this.storeId});
  @override
  State<ManualCashScreen> createState() => _ManualCashScreenState();
}
class _ManualCashScreenState extends State<ManualCashScreen> with WidgetsBindingObserver {
  CashManagementController? _cash;
  int _generation=0;
  bool _loadingAdmission=true;
  Timer? _timer;
  @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);unawaited(_admit());}
  Future<void> _admit() async {
    final generation=++_generation,store=widget.storeId;
    if(!_loadingAdmission){
      _timer?.cancel();_cash?.dispose();_cash=null;
      setState(() => _loadingAdmission=true);
    }
    final allowed=await confirmF15Admission(store);
    if(!mounted||generation!=_generation||store!=widget.storeId)return;
    _timer?.cancel();_cash?.dispose();_cash=null;
    _loadingAdmission=false;
    if(allowed){
      final controller=CashManagementController(storeId:store);_cash=controller;
      unawaited(controller.refresh());
      _timer=Timer.periodic(const Duration(seconds:30),(_)=>unawaited(controller.tick(DateTime.now())));
    }
    setState((){});
  }
  @override void didUpdateWidget(covariant ManualCashScreen oldWidget){
    super.didUpdateWidget(oldWidget);
    if(oldWidget.storeId!=widget.storeId){_timer?.cancel();_cash?.dispose();_cash=null;unawaited(_admit());}
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state){
    if(state==AppLifecycleState.resumed)unawaited(_admit());
  }
  @override void dispose(){++_generation;_timer?.cancel();_cash?.dispose();WidgetsBinding.instance.removeObserver(this);super.dispose();}
  @override Widget build(BuildContext context){
    if(_loadingAdmission)return const Scaffold(body:Center(child:CircularProgressIndicator()));
    final controller=_cash;
    if(controller==null)return LegacyManualCashScreen(storeId:widget.storeId);
    return Scaffold(
      appBar:AppBar(title:const Text('Gestão de caixa'),actions:[
        IconButton(tooltip:'Atualizar admissão',icon:const Icon(Icons.refresh),onPressed:()=>unawaited(_admit())),
      ]),
      body:AnimatedBuilder(animation:controller,builder:(context,_)=>SingleChildScrollView(
        padding:const EdgeInsets.all(16),
        child:Column(children:[
          CashDashboardHeader(controller:controller),
          const SizedBox(height:16),
          FilledButton(onPressed:()async{
            await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>LegacyManualCashScreen(storeId:widget.storeId)));
            if(mounted)await _admit();
          },child:const Text('Registrar movimentação')),
          const SizedBox(height:16),CashMovementHistory(controller:controller),
          const SizedBox(height:16),CashClosingSection(controller:controller),
        ]),
      )),
    );
  }
}
