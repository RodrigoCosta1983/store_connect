import 'package:store_connect/services/f12a_scope.dart';
import '../services/offline_sale_command.dart';
import 'dart:async';
import '../services/variant_sale.dart';
import '../services/sale_mutation_command.dart';
import '../services/legacy_simple_product_guard.dart';
// ============================================================================
// STORE CONNECT - OPÇÕES DE PAGAMENTO / REGISTRO DE VENDA
// ============================================================================
//
// Arquivo:
//   lib/widgets/payment_options_sheet.dart
//
// Objetivo:
//   Exibir as formas de pagamento disponíveis no fechamento da venda e
//   registrar vendas instantâneas com estratégia online + fallback local.
//
// Responsabilidades principais:
//   - validar o status da assinatura antes de concluir a venda;
//   - baixar estoque manual ou por lotes em transação;
//   - registrar o recibo em stores/{storeId}/sales/{saleId};
//   - abrir o fluxo de PIX;
//   - abrir o fluxo de venda a prazo;
//   - distinguir cartão de crédito e cartão de débito;
//   - quando o servidor estiver indisponível, revalidar o estoque local;
//   - salvar no SQLite somente quando houver saldo suficiente;
//   - manter um localSaleId estável para sincronização idempotente.
//
// Motivo da separação de cartões:
//   O antigo valor "Cartão" era ambíguo para emissão fiscal. NFC-e diferencia
//   crédito e débito, portanto as vendas novas passam a gravar:
//
//     paymentMethod: "Cartão de crédito"
//     paymentMethod: "Cartão de débito"
//
// Compatibilidade:
//   Vendas antigas que já possuem paymentMethod == "Cartão" permanecem como
//   histórico legado e não são alteradas por este arquivo.
//
// Integração fiscal:
//   Após a venda instantânea ser confirmada no Firestore, o saleId criado é
//   enviado para a Cloud Function emitirNfce quando a loja estiver no plano
//   Business e com perfilFiscal.configurado == true.
//
//   Importante:
//   - a venda NÃO é desfeita se a emissão fiscal falhar;
//   - o backend fiscal registra o motivo no próprio documento da venda;
//   - a interface informa o usuário, mas preserva a venda comercial;
//   - a Cloud Function continua sendo responsável por validar owner, plano,
//     credencial Focus, produtos, tributos, certificado e demais requisitos.
//
// Cuidados:
//   - não alterar a lógica de estoque sem revisar o fluxo transacional;
//   - manter quantidade de produto como inteiro;
//   - não unificar crédito/débito novamente em um único valor;
//   - "Crédito / A Prazo" é venda fiada e NÃO é cartão de crédito;
//   - o modo offline desta etapa cobre apenas vendas instantâneas;
//   - venda offline NÃO altera o estoque Firestore imediatamente;
//   - pending/syncing/failed reservam estoque no SQLite;
//   - antes de persistir uma venda offline, o cache Firestore fornece o último
//     saldo conhecido e o repository executa uma validação transacional;
//   - se faltar saldo, a venda NÃO é criada e o carrinho NÃO é limpo;
//   - o backend continua sendo a autoridade definitiva multi-dispositivo;
//   - NFC-e é solicitada somente depois da sincronização comercial.
//
// ============================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/offline_sales_sync_service.dart';
import 'native_sale_completion.dart';
import 'post_sale_receipt_prompt.dart';
import '../services/hml_pilot_checkout.dart';
import '../services/prod_f10_target.dart';
import '../services/web_split_checkout.dart';
import '../services/web_split_checkout_factory.dart';
import '../services/native_sale_finalization.dart';
import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';
import '../models/sale_payment_allocation.dart';
import 'split_payment_dialog.dart';
import '../services/commercial_checkout_legacy_guard.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:store_connect/models/customer_model.dart';
import 'package:store_connect/providers/cart_provider.dart';
import 'package:store_connect/data/local/offline_sales_repository.dart';
import 'package:store_connect/widgets/confirm_fiado_dialog.dart';


import '../screens/auth/auth_gate.dart';
import '../services/android_checkout_cart.dart';
import '../services/sale_mutation_ledger.dart';

class PaymentOptionsSheet extends StatefulWidget {
  final String storeId;
  final String notes;
  // Explicit local/Emulator injection only; commercial bootstrap remains unchanged.
  final AndroidCheckoutCart? localV2Checkout;
  final Future<WebSplitCheckout?> Function(String)? webSplitFactory;
  final OfflineSalesRepository? offlineQueueRepository;
  final OfflineSalesSyncService? offlineQueueSync;

  const PaymentOptionsSheet({
    super.key,
    required this.storeId,
    required this.notes,
    this.localV2Checkout,
    this.webSplitFactory,
    this.offlineQueueRepository,
    this.offlineQueueSync,
    this.offlineConnectivityCheck,
    this.protectedCheckoutFactory,
    this.variantSaleFactory,
    this.variantRecovery=false,
  });

  final Future<PilotWebRouter?> Function(String)? protectedCheckoutFactory;
  final Future<VariantSaleAccess> Function(String)? variantSaleFactory;
  final bool variantRecovery;

  final Future<bool> Function()? offlineConnectivityCheck;

  @override
  State<PaymentOptionsSheet> createState() => _PaymentOptionsSheetState();
}

class _PaymentOptionsSheetState extends State<PaymentOptionsSheet> {
  bool get _f12Enabled => f12AForStore(widget.storeId, projectId: FirebaseFirestore.instance.app.options.projectId);
  bool Function()? _canAutoFinishNativeCapture;
  String? _splitDialogError;
  VariantSaleAccess? _variantAccess;
  Map<String,dynamic>? _variantPending;
  String? _variantError;
  bool _variantStarted=false,_variantLoading=false;
  bool _protectedPendingStarted = false;
  Map<String, dynamic>? _protectedPending;
  String? _protectedPendingError;
  bool get _protectedNeedsConsultation => _protectedPending != null &&
      _protectedPending!['kind'] == 'instant' &&
      !['confirmed', 'rejected'].contains(_protectedPending!['status']);
  bool get _variantContext => widget.variantRecovery || _variantAccess!=null || context.read<CartProvider>().hasVariants;
  bool get _variantReady => !widget.variantRecovery&&_variantAccess!=null&&!_variantLoading&&_variantPending==null&&
    context.read<CartProvider>().hasVariants&&(context.read<CartProvider>().simpleItemCount==0||_variantFeature('mixed'));
  bool _variantFeature(String feature) => context.read<CartProvider>().variantItems.isNotEmpty &&
    context.read<CartProvider>().variantItems.every((line)=>line.choice.features.contains(feature));

  @override void didChangeDependencies(){
    super.didChangeDependencies();
    if(!_variantStarted&&_variantContext){_variantStarted=true;Future.microtask(_loadVariant);}
    if (!_protectedPendingStarted && _hmlProtectedCheckout) {
      _protectedPendingStarted = true;
      Future.microtask(_loadProtectedPending);
    }
  }
  // Presentation only: use the existing scoped pending reader, without
  // recovering, acknowledging, sending, or evaluating a writer transition.
  Future<void> _loadProtectedPending() async {
    if (!mounted) return;
    final generation = _localViewGeneration, storeId = widget.storeId;
    PilotWebRouter? router;
    Map<String, dynamic>? pending;
    String? error;
    try {
      router = await _openProtectedCheckout();
      if (router != null) pending = await router.writer.pending();
    } catch (_) {
      error = 'Não foi possível verificar a pendência protegida. Preserve as operações existentes.';
    } finally {
      try { await router?.close(); }
      finally {
        if (mounted && identical(generation, _localViewGeneration) && widget.storeId == storeId) {
          setState(() { _protectedPending = pending; _protectedPendingError = error; });
        }
      }
    }
  }
  Future<void> _loadVariant() async {
    if(!mounted)return;setState(()=>_variantLoading=true);
    try{_variantAccess??=await(widget.variantSaleFactory??VariantSaleAccess.open)(widget.storeId);
      _variantPending=await _variantAccess!.pending();_variantError=null;
    }catch(e){_variantError=e is StateError?e.message:'Não foi possível validar a venda. Intenções preservadas.';}
    finally{if(mounted)setState(()=>_variantLoading=false);}
  }
  Future<void> _consultVariant() async {
    if(_isLoading||_variantAccess==null)return;setState(()=>_isLoading=true);
    try{await _variantAccess!.consultOriginal();}
    catch(_){_variantError='Resultado ainda não confirmado. Consulte a venda original sem reenviar.';}
    finally{try{_variantPending=await _variantAccess!.pending();}catch(_){_variantError='Sessão alterada. Preserve a intenção original.';}if(mounted)setState(()=>_isLoading=false);}
  }
  Future<void> _offerSharedReceipt(String saleId,bool Function() current) async {
    if(!mounted||!current())return;
    await _receiptPrompt.offer(context,storeId:widget.storeId,saleId:saleId,serverConfirmed:true,isCurrent:current);
    if(mounted&&current())Navigator.of(context).pop(true);
  }
  Future<Map<String,dynamic>> _sendVariant(String method,{List<SalePaymentAllocation>? payments,Customer? customer,DateTime? dueDate,int count=1}) async {
    if(!_variantReady)throw StateError('Consulte a intenção original antes de iniciar outra venda.');
    final cart=context.read<CartProvider>(),access=_variantAccess!;
    if(access.scope['storeId']!=widget.storeId)throw StateError('Loja alterada. Reabra a venda.');
    final deferred=customer==null?null:{'installmentCount':count,
      'firstDueDate':'${dueDate!.year.toString().padLeft(4,'0')}-${dueDate.month.toString().padLeft(2,'0')}-${dueDate.day.toString().padLeft(2,'0')}',
      'utcOffsetMinutes':dueDate.timeZoneOffset.inMinutes};
    await access.prepare(cart.variantItems,method,widget.notes,simpleItems:cart.simpleItems.values.toList(),
      customerId:customer?.id,deferred:deferred,payments:payments);
    return access.recover(allowSend:true);
  }
  Future<void> _applyVariantConfirmation(Map<String,dynamic> proof,Object revision) async {
    final cart=context.read<CartProvider>(),access=_variantAccess!;
    if(proof['status']!='confirmed')throw StateError('Venda não confirmada. Consulte o resultado original.');
    final scope=await access.currentScope();
    if(!mounted||scope.length!=access.scope.length||access.scope.entries.any((e)=>scope[e.key]!=e.value)||
       !cart.clearIfCurrent(revision))throw StateError('Venda confirmada; carrinho atual preservado. Consulte o histórico.');
    await access.acknowledge();
    final cleared=cart.revision,store=widget.storeId,generation=_localViewGeneration;
    final uid=FirebaseAuth.instance.currentUser?.uid;
    bool current()=>mounted&&identical(generation,_localViewGeneration)&&widget.storeId==store&&
      FirebaseAuth.instance.currentUser?.uid==uid&&identical(cart.revision,cleared);
    if(current()&&!_f12Enabled)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Venda finalizada e estoque atualizado!')));
    await _offerSharedReceipt(proof['saleId'] as String,current);
  }
  Future<void> _finalizeVariant(String method,{List<SalePaymentAllocation>? payments}) async {
    if(!_variantReady||_isLoading)return;
    final revision=context.read<CartProvider>().revision;
    setState(()=>_isLoading=true);
    try{final proof=await _sendVariant(method,payments:payments);await _applyVariantConfirmation(proof,revision);}
    catch(e){_variantError=e is StateError?e.message:'Venda não confirmada. Intenção preservada; consulte sem reenviar.';
      try{_variantPending=await _variantAccess?.pending();}catch(_){/* Preserve the original failure. */}}
    finally{if(mounted)setState(()=>_isLoading=false);}
  }
  late final OfflineSalesRepository? _offlineSalesRepository =
  kIsWeb
      ? null
      : widget.offlineQueueRepository ?? OfflineSalesRepository();

  var _isLoading = false;
  late final _receiptPrompt = PostSaleReceiptPrompt(prefetchSavedSale: true, canPrefetch: () => _f12Enabled, onActivityChanged: () {
    if ((_f12Enabled || kIsWeb || widget.protectedCheckoutFactory != null || _variantAccess!=null) && mounted) setState(() {});
  });
  WebSplitCheckout? _webSplit;
  Map<String,dynamic>? _splitPending;
  String? _splitError;
  Future<void>? _splitLoad;

  Future<void> _loadSplit() async {

    try {
      _webSplit??=await (widget.webSplitFactory??openWebSplitCheckout)(widget.storeId);
      if(_webSplit==null)throw StateError('Persistência de split indisponível.');
      _splitPending=await _webSplit!.pending();
      if(_splitPending==null)await _webSplit!.gate();
      _splitError=null;
    }catch(e){_splitError='Não foi possível validar o checkout. Intenções preservadas.';}
    if(mounted)setState((){});
  }
  Future<void> _consultSplit() async {
    if(_webSplit==null||_isLoading)return;
    setState(()=>_isLoading=true);
    try {await _webSplit!.consult();await _applySplitConfirmation();}
    catch(_){_splitError='Resultado ainda desconhecido. Consulte a intenção original; não refaça a venda.';}
    finally{await _loadSplit();if(mounted)setState(()=>_isLoading=false);}
  }
  Future<void> _applySplitConfirmation() async {
    final saved=await _webSplit!.pending();if(saved==null||!mounted)return;
    if(_webSplit!.scope['storeId']!=widget.storeId)throw StateError('Loja alterada; comprovante preservado.');
    final cart=context.read<CartProvider>(),revision=cart.revision;
    if(saved['state']=='confirmed' && !cart.hasVariants &&
        saved['cartHash']==webSplitCartHash(cart,widget.notes) && cart.clearIfCurrent(revision)){
      await _webSplit!.acknowledge();
      final clearedRevision=cart.revision;
      if((saved['result'] as Map?)?['shouldRequestNfce']==true){
        await _requestNfceForSale(saved['command']['saleId'],()=>mounted &&
          widget.storeId==_webSplit!.scope['storeId'] && cart.revision==clearedRevision);
      }
      if(mounted){
        if(!_f12Enabled)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Venda finalizada e estoque atualizado!')));
        await _receiptPrompt.offer(context, storeId: widget.storeId,
          saleId: saved['command']['saleId'] as String, serverConfirmed: true,
          isCurrent: () => mounted && widget.storeId==_webSplit?.scope['storeId'] && cart.revision==clearedRevision);
        if(mounted) Navigator.of(context).pop(true);
      }
    }
  }
  Future<void> _dividePayment() async {
    if(_isLoading)return;
    if(_variantContext){if(_variantReady&&_variantFeature('split'))await _showSplitPaymentDialog();return;}
    if (_hmlProtectedCheckout) {
      final generation = _localViewGeneration, storeId = widget.storeId;
      final uid = FirebaseAuth.instance.currentUser?.uid;
      bool current() => mounted && identical(generation, _localViewGeneration) &&
        widget.storeId == storeId && FirebaseAuth.instance.currentUser?.uid == uid;
      PilotWebRouter? router;
      bool protected = false;
      setState(() => _isLoading = true);
      try {
        router = await _openProtectedCheckout();
        if (router == null) throw StateError('Writer protegido indisponivel.');
        protected = await router.protected();
        await router.writer.check();
        if (!current()) return;
      } catch (_) {
        if (current()) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Nao foi possivel validar o writer. Nenhuma venda enviada.')));
        return;
      } finally {
        try { await router?.close(); }
        finally { if (mounted) setState(() => _isLoading = false); }
      }
      if (!current()) return;
      if (protected) {
        await _showSplitPaymentDialog(requireProtected: true);
        return;
      }
    }
    _splitLoad=_loadSplit();
    await _splitLoad;
    if(!mounted||_webSplit==null||_splitError!=null)return;
    if(_splitPending!=null)return;
    if(_webSplit!.scope['storeId']!=widget.storeId){setState(()=>_splitError='Loja alterada; reabra o checkout.');return;}
    final cart=context.read<CartProvider>(),revision=cart.revision;
    if(cart.hasVariants)return;
    final payments=await showDialog<List<SalePaymentAllocation>>(context:context,
      builder:(_)=>SplitPaymentDialog(reuseMethodFields: _f12Enabled, totalCents:pilotCents(cart.totalAmount),pixQrCodeUrl:_pixQrCodeUrl));
    if(!mounted||payments==null)return;
    if(cart.revision!=revision){setState(()=>_splitError='Carrinho alterado. Confira os valores.');return;}
    setState(()=>_isLoading=true);
    try {
      requireLegacySimpleItems(cart.items.values);
      final id=SaleMutationCommand.newIdentity();
      final command=offlineSaleCommand(id:id,scope:_webSplit!.scope,
        products:cart.items.values.map((i)=>i.toMap()).toList(),totalAmount:cart.totalAmount,
        paymentMethod:splitPaymentMethod,createdAt:DateTime.now(),notes:widget.notes,
        customerId:cart.selectedCustomer?.id,payments:payments);
      await _webSplit!.prepare(command,cartHash:webSplitCartHash(cart,widget.notes));
      if(!mounted || widget.storeId!=_webSplit!.scope['storeId'] || cart.revision!=revision)throw StateError('Contexto alterado; intenção preservada sem envio.');
      await _webSplit!.firstSend();await _applySplitConfirmation();
    }catch(_){_splitError='Venda não confirmada. Intenção original preservada; consulte sem reenviar.';}
    finally{await _loadSplit();if(mounted)setState(()=>_isLoading=false);}
  }
  @override void dispose(){_webSplit?.close();_variantAccess?.close();super.dispose();}

  NativeSaleOutcome? _nativeOutcome;
  VoidCallback? _closeNativeCapture;
  bool _fiadoIsEnabled = false;

  // ADICIONADO: guarda a URL do QR Code do PIX (se houver)
  String? _pixQrCodeUrl;
  bool _pixLoading = false;
  Object _localViewGeneration = Object();
  String? _offlineCandidateId;
  String? _offlineCandidateContext;
  Object? _offlineCandidateRevision;

  @override
  void didUpdateWidget(covariant PaymentOptionsSheet oldWidget) {
    // MediaQuery/keyboard/layout rebuilds do not change the checkout identity.
    // Invalidate only a real HML context change; PROD behavior stays unchanged.
    final sameContext = oldWidget.storeId == widget.storeId &&
        oldWidget.notes == widget.notes &&
        identical(oldWidget.localV2Checkout, widget.localV2Checkout) &&
        identical(oldWidget.offlineQueueRepository, widget.offlineQueueRepository) &&
        identical(oldWidget.offlineQueueSync, widget.offlineQueueSync) &&
        oldWidget.variantRecovery == widget.variantRecovery;
    if (!_f12Enabled || !sameContext) _localViewGeneration = Object();
    super.didUpdateWidget(oldWidget);
  }

  @override
  void initState() {
    super.initState();
    _loadFiadoPreference();
    _loadPixQrCodeUrl(); // carrega a url do PIX ao abrir o sheet
  }

  Future<void> _loadFiadoPreference() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _fiadoIsEnabled = prefs.getBool('fiado_enabled') ?? false;
      });
    }
  }

  // ADICIONADO: carrega do Firestore o campo pixQrCodeUrl do documento da loja
  Future<void> _loadPixQrCodeUrl() async {
    setState(() => _pixLoading = true);
    try {
      final local = widget.localV2Checkout;
      if (local != null) {
        final generation = _localViewGeneration;
        final data = await local.readStore();
        if (mounted && identical(generation, _localViewGeneration) && identical(widget.localV2Checkout, local)) {
          setState(() => _pixQrCodeUrl = data['pixQrCodeUrl'] as String?);
        }
        return;
      }
      final doc = await FirebaseFirestore.instance
          .collection('stores')
          .doc(widget.storeId)
          .get();
      if (doc.exists) {
        final data = doc.data();
        final url = data?['pixQrCodeUrl'] as String?;
        if (mounted) {
          setState(() {
            _pixQrCodeUrl = url;
          });
        }
      }
    } catch (e) {
      debugPrint('Erro ao carregar pixQrCodeUrl: $e');
    } finally {
      if (mounted) setState(() => _pixLoading = false);
    }
  }

  bool _shouldRequestNfce(Map<String, dynamic> storeData) {
    final subscriptionType =
        (storeData['subscriptionType'] ??
                storeData['plan'] ??
                storeData['plano'] ??
                storeData['subscriptionPlan'] ??
                '')
            .toString()
            .trim()
            .toLowerCase();

    final perfilFiscal = storeData['perfilFiscal'];

    if (perfilFiscal is! Map) {
      return false;
    }

    final fiscalData = Map<String, dynamic>.from(perfilFiscal);

    return subscriptionType == 'business' && fiscalData['configurado'] == true;
  }

  String _friendlyFiscalError(Object error) {
    if (error is FirebaseFunctionsException) {
      final message = error.message?.trim();

      if (message != null && message.isNotEmpty) {
        return message;
      }
    }

    return 'A venda foi concluída, mas não foi possível validar/emissão da NFC-e.';
  }

  Future<void> _requestNfceForSale(
    String saleId,
    bool Function() isCurrent,
  ) async {
    try {
      debugPrint('🧾 NFC-e: solicitando emissão/validação para venda $saleId');

      final callable = FirebaseFunctions.instance.httpsCallable('emitirNfce');

      final result = await callable.call<Map<String, dynamic>>({
        'storeId': widget.storeId,
        'vendaId': saleId,
      });

      final data = result.data;
      final status = data['status']?.toString() ?? 'processado';

      debugPrint(
        '✅ NFC-e: retorno recebido para venda $saleId | status=$status',
      );

      if (!mounted || !isCurrent()) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Venda concluída. NFC-e: $status.'),
          backgroundColor: Colors.green,
        ),
      );
    } on FirebaseFunctionsException catch (e) {
      final message = _friendlyFiscalError(e);

      debugPrint(
        '⚠️ NFC-e não concluída | '
        'code=${e.code} | message=${e.message} | details=${e.details}',
      );

      if (!mounted || !isCurrent()) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Venda concluída. NFC-e pendente: $message'),
          backgroundColor: Colors.orange,
          duration: const Duration(seconds: 8),
        ),
      );
    } catch (e) {
      debugPrint('❌ Erro inesperado ao solicitar NFC-e: $e');

      if (!mounted || !isCurrent()) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Venda concluída, mas ocorreu um erro ao iniciar a NFC-e.',
          ),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 8),
        ),
      );
    }
  }

  // ============================================================================
  // VENDA INSTANTÂNEA - ONLINE COM FALLBACK OFFLINE
  // ============================================================================
  //
  // Estratégia desta fase:
  //
  //   1. Um localSaleId é criado ANTES de acessar a rede.
  //   2. Online: o mesmo ID é usado como ID do documento da venda no Firestore.
  //   3. Se o servidor ficar indisponível: a venda é gravada no SQLite usando
  //      exatamente o mesmo ID e recebe status pending.
  //   4. A NFC-e continua exclusiva do fluxo online por enquanto.
  //   5. O SyncService futuro reutilizará esse ID para evitar duplicidade.
  //
  // Importante:
  //   - nesta fase o estoque não é abatido localmente no SQLite;
  //   - portanto o estoque exibido offline ainda representa o último estado
  //     conhecido do servidor;
  //   - a reconciliação idempotente de estoque será feita no backend na fase
  //     de sincronização.
  // ============================================================================

  bool get _hmlProtectedCheckout => widget.protectedCheckoutFactory != null ||
      (kIsWeb && (Firebase.app().options.projectId == 'store-connect-hml' || isProdF10WebStore(widget.storeId)));

  Future<PilotWebRouter?> _openProtectedCheckout() =>
      (widget.protectedCheckoutFactory ?? HmlPilotCheckout.open)(widget.storeId);

  // Reuses the prepared pilot client. Every error here returns without reaching
  // the legacy transaction, offline queue, fiscal path or another identity.
  Future<bool> _protectedInstant(String payment, List<SalePaymentAllocation>? payments, {bool requireProtected = false}) async {
    if (!_hmlProtectedCheckout) return false;
    PilotWebRouter? router;
    final cart = context.read<CartProvider>(), revision = context.read<CartProvider>().revision;
    final generation = _localViewGeneration, storeId = widget.storeId, notes = widget.notes;
    bool current() => mounted && identical(generation, _localViewGeneration) &&
      widget.storeId == storeId && widget.notes == notes;
    try {
      router = await _openProtectedCheckout();
      if (!current()) return true;
      if (router == null) throw StateError('Writer protegido indisponivel.');
      final protected = await router.protected();
      if (!current()) return true;
      if (!protected) {
        if (requireProtected) throw StateError('Protecao indisponivel; nenhum fallback autorizado.');
        return false;
      }
      await router.writer.check();
      if (!current() || !identical(cart.revision, revision)) return true;
      final result = await router.submit('instant', {
        'schemaVersion':2,'origin':'online','saleKind':'instant',
        'items':pilotItems(cart.items.values),'expectedTotalCents':pilotCents(cart.totalAmount),
        'paymentMethod':payment,'notes':notes,'customerId':cart.selectedCustomer?.id,
        if (payments != null) 'payments': validateSplitPayments(payments, pilotCents(cart.totalAmount))
          .map((part) => part.toJson()).toList(growable: false),
      }, requireProtected:true, acknowledgeConfirmed:false);
      await router.writer.check();
      if (!current() || result?['status'] != 'confirmed' || !cart.clearIfCurrent(revision)) return true;
      final cleared = cart.revision;
      try { await router.writer.acknowledge(expectedRequestId:result!['saleId'] as String); }
      catch (_) { if(current()) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content:Text('Venda confirmada. Consulte o comprovante para encerrar a referencia local.'))); }
      if (!current()) return true;
      final activeRouter = router;
      await _receiptPrompt.offer(context, storeId:storeId, saleId:result!['saleId'] as String,
        serverConfirmed:true, isCurrent:()=>current() && identical(cart.revision,cleared) &&
          (widget.protectedCheckoutFactory != null ||
            FirebaseAuth.instance.currentUser?.uid == activeRouter.writer.scope['uid']) &&
          activeRouter.writer.scope['storeId'] == storeId);
      if (current() && identical(cart.revision,cleared)) Navigator.of(context).pop(true);
      return true;
    } catch (_) {
      if (current()) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content:Text('Venda protegida nao confirmada. Consulte a venda original; nenhum reenvio automatico.')));
      return true;
    } finally { await router?.close(); await _loadProtectedPending(); }
  }

  Future<void> _consultProtectedInstant() async {
    if (_isLoading || !_hmlProtectedCheckout) return;
    setState(()=>_isLoading=true);
    PilotWebRouter? router;
    final generation=_localViewGeneration, storeId=widget.storeId;
    bool current()=>mounted && identical(generation,_localViewGeneration) && widget.storeId==storeId;
    try {
      router=await _openProtectedCheckout();
      if(router==null || !current()) throw StateError('Consulta indisponivel.');
      final result=await router.recoverOnly(expectedKind:'instant',acknowledge:false);
      await router.writer.check();
      if(!current()) return;
      final acknowledge=await showDialog<bool>(context:context,builder:(dialog)=>AlertDialog(
        title:const Text('Resultado da venda protegida'),
        content:Text('${result['status']} - ${result['saleId']}\nO carrinho atual foi preservado. Revise antes de outra venda.'),
        actions:[TextButton(onPressed:()=>Navigator.of(dialog).pop(false),child:const Text('Manter referencia')),
          TextButton(onPressed:()=>Navigator.of(dialog).pop(true),child:const Text('Reconhecer resultado'))]));
      if(acknowledge==true && current()) {
        await router.writer.acknowledge(expectedRequestId:result['saleId'] as String);
        await router.writer.check();
        if(current()) await _receiptPrompt.offer(context,storeId:storeId,saleId:result['saleId'] as String,
          serverConfirmed:true,isCurrent:current);
      }
    } catch (_) {if(current()) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content:Text('Consulta indisponivel. Referencia original preservada; nada reenviado.')));}
    finally {await router?.close();await _loadProtectedPending();if(mounted) setState(()=>_isLoading=false);}
  }

  Future<void> _handleInstantSale(String paymentMethod, {List<SalePaymentAllocation>? payments, bool requireProtected = false}) async {
    if (_isLoading || _nativeOutcome != null) return;
    if(_variantContext){await _finalizeVariant(paymentMethod,payments:payments);return;}

    setState(() => _isLoading = true);

    if (await _protectedInstant(paymentMethod, payments, requireProtected: requireProtected) || requireProtected) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    if (!mounted) return;

    final localV2 = widget.localV2Checkout;
    if (localV2 != null) {
      // This branch returns on every outcome. Unknown V2 never reaches S01/S03,
      // its offline fallback, fiscal defaults, or a new sale identity.
      final cart = Provider.of<CartProvider>(context, listen: false);
      final store = widget.storeId;
      final notes = widget.notes;
      final viewGeneration = _localViewGeneration;
      try {
        final sale = await localV2.submit(cart, store, paymentMethod, notes, payments: payments);
        if (!mounted || !identical(viewGeneration, _localViewGeneration) || !identical(widget.localV2Checkout, localV2) ||
            widget.storeId != store || widget.notes != notes) {
          return;
        }
        if (sale.handle.attempt.state == SaleAttemptState.confirmed) {
          if (await localV2.applyConfirmed(sale) && mounted && identical(viewGeneration, _localViewGeneration)) {
            Navigator.of(context).pop(true);
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
            sale.handle.attempt.terminal
              ? 'Venda nao confirmada. Intencao original preservada para revisao.'
              : 'Resultado desconhecido. Consulte novamente a mesma intencao.')));
        }
      } catch (_) {
        if (mounted && identical(viewGeneration, _localViewGeneration) && identical(widget.localV2Checkout, localV2)) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Venda V2 pendente ou contexto alterado. Retome a intencao original.')));
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
      return;
    }

    final legacyStore = widget.storeId;
    final legacyGeneration = _localViewGeneration;
    try {
      await requireNoActiveCommercialCheckout(Firebase.app().options.projectId, legacyStore);
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Venda V2 pendente. Consulte o resultado original antes de vender.')));
      }
      return;
    }
    if (!mounted) return;
    if (widget.storeId != legacyStore || !identical(legacyGeneration, _localViewGeneration)) {
      setState(() => _isLoading = false);
      return;
    }
    final cart = Provider.of<CartProvider>(context, listen: false);
    final revision = cart.revision;
    final storeId = widget.storeId;
    final notes = widget.notes;
    final items = cart.items.values.toList(growable: false);
    final totalAmount = cart.totalAmount;
    final customer = cart.selectedCustomer;
    final originalUid = FirebaseAuth.instance.currentUser?.uid;
    bool isCurrent() => mounted &&
        FirebaseAuth.instance.currentUser?.uid == originalUid &&
        widget.storeId == storeId && widget.notes == notes &&
        identical(cart.revision, revision) &&
        identical(Provider.of<CartProvider>(context, listen: false), cart);

    // O ID nasce antes da tentativa de rede e nunca muda durante esse fluxo.
    final localSaleId = kIsWeb
        ? FirebaseFirestore.instance
        .collection('stores')
        .doc(widget.storeId)
        .collection('sales')
        .doc()
        .id
        : _offlineIdentity(cart.revision, '$originalUid:$storeId:$paymentMethod:$notes:${payments?.map((p) => p.toJson()).toList()}');

    try {
      if (!kIsWeb) {
        // Native S03 persists its actor-owned command before any remote read or
        // write. It never falls back from an ambiguous S01/V2 response.
        await _saveInstantSaleOffline(localSaleId: localSaleId,
          paymentMethod: paymentMethod, payments: payments, cart: cart, revision: revision,
          isCurrent: isCurrent);
        return;
      }
      // ------------------------------------------------------------------
      // TRAVA ONLINE DE ASSINATURA
      // ------------------------------------------------------------------
      // Enquanto há internet, continuamos exigindo leitura direta do servidor.
      // Não relaxamos a regra de assinatura do fluxo atual.
      // ------------------------------------------------------------------
      final storeDoc = await FirebaseFirestore.instance
          .collection('stores')
          .doc(storeId)
          .get(const GetOptions(source: Source.server));

      if (!isCurrent()) return;

      if (!storeDoc.exists) {
        throw Exception('Loja não encontrada.');
      }

      final storeData = storeDoc.data() as Map<String, dynamic>;
      if (_hmlProtectedCheckout && storeData.containsKey('pilotSimpleWriterContract')) {
        throw StateError('Politica alterada. Reabra o checkout protegido sem reenviar a venda.');
      }
      final status = storeData['subscriptionStatus'] as String? ?? 'trial';
      final shouldRequestNfce = _shouldRequestNfce(storeData);

      if (!_isAllowedSubscriptionStatus(status)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Venda bloqueada! Sua assinatura está inativa ou expirada.',
              ),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 8),
            ),
          );

          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (ctx) => const AuthGate()),
            (route) => false,
          );
        }
        return;
      }

      final firestore = FirebaseFirestore.instance;

      // Usamos o MESMO ID gerado localmente. Isso prepara a venda para
      // sincronização idempotente caso a resposta da rede se perca.
      final saleDocRef = firestore
          .collection('stores')
          .doc(storeId)
          .collection('sales')
          .doc(localSaleId);

      await firestore.runTransaction((transaction) async {
        if (!isCurrent()) throw StateError('O contexto da venda mudou.');
        if (_hmlProtectedCheckout) {
          // A cutover concurrent with this transaction invalidates the read and
          // retries into this guard, before any legacy stock/sale write.
          final policyStore = await transaction.get(firestore.collection('stores').doc(storeId));
          if (!policyStore.exists || policyStore.data()!.containsKey('pilotSimpleWriterContract')) {
            throw StateError('Writer legado bloqueado pela politica atual da loja.');
          }
        }
        // =================================================================
        // FASE 1: APENAS LEITURAS
        // =================================================================
        final Map<String, DocumentSnapshot> productSnapshots = {};

        for (final cartItem in items) {
          final productRef = firestore
              .collection('stores')
              .doc(storeId)
              .collection('products')
              .doc(cartItem.productId);

          final productSnapshot = await transaction.get(productRef);

          if (!productSnapshot.exists) {
            throw Exception('Produto ${cartItem.name} não encontrado.');
          }

          productSnapshots[cartItem.productId] = productSnapshot;
        }

        if (!isCurrent()) throw StateError('O contexto da venda mudou.');

        // =================================================================
        // FASE 2: APENAS ESCRITAS / ESTOQUE
        // =================================================================
        for (final cartItem in items) {
          final productSnapshot = productSnapshots[cartItem.productId]!;
          final data = productSnapshot.data() as Map<String, dynamic>;
          final productRef = productSnapshot.reference;

          // Produto SEM lotes: estoque manual.
          if (!data.containsKey('lotes') || (data['lotes'] as List).isEmpty) {
            final int qtdAtual = data['quantidade'] ?? 0;

            if (qtdAtual < cartItem.quantity) {
              throw Exception('Estoque insuficiente para ${cartItem.name}');
            }

            transaction.update(productRef, {
              'quantidade': FieldValue.increment(-cartItem.quantity),
            });
          } else {
            // Produto COM lotes: baixa FIFO.
            final List<dynamic> lotesBrutos = List.from(data['lotes'] ?? []);

            final List<dynamic> lotesAtivos = lotesBrutos
                .where((l) => l['quantidade'] > 0)
                .toList();

            lotesAtivos.sort(
              (a, b) => (a['validade'] as Timestamp).compareTo(
                b['validade'] as Timestamp,
              ),
            );

            int qtdParaBaixar = cartItem.quantity;
            final List<Map<String, dynamic>> lotesAtualizados = [];

            for (final lote in lotesAtivos) {
              final loteMap = Map<String, dynamic>.from(lote as Map);

              if (qtdParaBaixar <= 0) {
                lotesAtualizados.add(loteMap);
                continue;
              }

              final int qtdNoLote = loteMap['quantidade'] as int;

              if (qtdNoLote <= qtdParaBaixar) {
                qtdParaBaixar -= qtdNoLote;
              } else {
                loteMap['quantidade'] = qtdNoLote - qtdParaBaixar;
                lotesAtualizados.add(loteMap);
                qtdParaBaixar = 0;
              }
            }

            if (qtdParaBaixar > 0) {
              throw Exception(
                'Estoque insuficiente para ${cartItem.name} nos lotes.',
              );
            }

            final int novoTotalEstoque = lotesAtualizados.fold(
              0,
              (total, item) => total + (item['quantidade'] as int),
            );

            transaction.update(productRef, {
              'quantidade': novoTotalEstoque,
              'lotes': lotesAtualizados,
            });
          }
        }

        // =================================================================
        // FASE 3: REGISTRAR A VENDA
        // =================================================================
        transaction.set(saleDocRef, {
          'totalAmount': totalAmount,
          'products': items.map((item) => item.toMap()).toList(),
          'createdAt': Timestamp.now(),
          'storeId': storeId,
          'notes': notes,
          'paymentMethod': paymentMethod,
          if (payments != null) 'payments': validateSplitPayments(payments, (totalAmount * 100).round())
            .map((part) => part.toJson()).toList(),
          'isPaid': true,
          'customerId': customer?.id,
          'customerName': customer?.name,
          'localSaleId': localSaleId,
          'syncOrigin': 'online',
        });
      });

      // A venda comercial já foi confirmada no servidor.
      if (!isCurrent() || !cart.clearIfCurrent(revision)) return;
      final clearedRevision = cart.revision;
      bool confirmationIsCurrent() => mounted &&
          widget.storeId == storeId && widget.notes == notes &&
          identical(cart.revision, clearedRevision) &&
          identical(Provider.of<CartProvider>(context, listen: false), cart);

      if (shouldRequestNfce) {
        await _requestNfceForSale(localSaleId, confirmationIsCurrent);
      } else {
        debugPrint(
          'ℹ️ NFC-e não solicitada automaticamente: '
          'loja sem Business fiscal configurado.',
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Venda finalizada e estoque atualizado!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }

      if (mounted && confirmationIsCurrent()) {
        await _offerSharedReceipt(localSaleId,()=>confirmationIsCurrent()&&FirebaseAuth.instance.currentUser?.uid==originalUid);
      }
    } catch (e) {
      debugPrint('❌ Erro na transação de venda: $e');

      if (!isCurrent()) return;

      if (_isNetworkUnavailable(e)) {
        if (kIsWeb) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'A venda offline ainda não está disponível na versão Web. '
                      'Verifique sua conexão com a internet.',
                ),
                backgroundColor: Colors.orange,
                duration: Duration(seconds: 6),
              ),
            );
          }

          return;
        }

        await _saveInstantSaleOffline(
          localSaleId: localSaleId,
          paymentMethod: paymentMethod,
          payments: payments,
          cart: cart,
          revision: revision,
          isCurrent: isCurrent,
        );

        return;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro: ${e.toString()}'),
            backgroundColor: Colors.red,
            action: SnackBarAction(
              label: 'Tentar Novamente',
              textColor: Colors.white,
              onPressed: () {
                if (isCurrent()) _handleInstantSale(paymentMethod, payments: payments);
              },
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  bool _isAllowedSubscriptionStatus(String status) {
    return status == 'active' || status == 'trial' || status == 'overdue';
  }

  String _offlineIdentity(Object revision, String contextKey) {
    if (!identical(revision, _offlineCandidateRevision) || _offlineCandidateContext != contextKey) {
      _offlineCandidateId = _offlineSalesRepository!.createLocalSaleId();
      _offlineCandidateRevision = revision;
      _offlineCandidateContext = contextKey;
    }
    return _offlineCandidateId!;
  }

  bool _isNetworkUnavailable(Object error) {
    if (error is FirebaseException && error.code == 'unavailable') {
      return true;
    }

    final text = error.toString().toLowerCase();

    return text.contains('unavailable') ||
        text.contains('socket') ||
        text.contains('unknownhost') ||
        text.contains('failed host lookup') ||
        text.contains('unable to resolve host');
  }

  Future<Map<String, int>> _loadCachedStockForCart(CartProvider cart) async {
    final firestore = FirebaseFirestore.instance;

    final knownStockByProduct = <String, int>{};

    for (final cartItem in cart.items.values) {
      final cachedProduct = await firestore
          .collection('stores')
          .doc(widget.storeId)
          .collection('products')
          .doc(cartItem.productId)
          .get(const GetOptions(source: Source.cache));

      if (!cachedProduct.exists) {
        throw Exception(
          'Não foi possível validar o estoque offline de '
          '${cartItem.name}. Conecte-se à internet ao menos uma vez '
          'com esse produto carregado antes de vendê-lo offline.',
        );
      }

      final data = cachedProduct.data() as Map<String, dynamic>;

      final lotes = data['lotes'];

      int knownStock;

      if (lotes is List && lotes.isNotEmpty) {
        knownStock = lotes.fold<int>(0, (total, rawLote) {
          if (rawLote is! Map) {
            return total;
          }

          final rawQuantity = rawLote['quantidade'];

          final quantity = rawQuantity is num
              ? rawQuantity.toInt()
              : int.tryParse(rawQuantity?.toString() ?? '') ?? 0;

          return quantity > 0 ? total + quantity : total;
        });
      } else {
        final rawQuantity = data['quantidade'];

        knownStock = rawQuantity is num
            ? rawQuantity.toInt()
            : int.tryParse(rawQuantity?.toString() ?? '') ?? 0;
      }

      knownStockByProduct[cartItem.productId] = knownStock < 0 ? 0 : knownStock;
    }

    return knownStockByProduct;
  }

  Future<void> _saveInstantSaleOffline({
    required String localSaleId,
    required String paymentMethod,
    List<SalePaymentAllocation>? payments,
    required CartProvider cart,
    required Object revision,
    required bool Function() isCurrent,
  }) async {
    if (kIsWeb) {
      return;
    }
    try {
      // ------------------------------------------------------------------
      // TRAVA OFFLINE
      // ------------------------------------------------------------------
      // Sem rede não conseguimos consultar o servidor. Portanto exigimos que
      // exista uma cópia da loja no cache do Firestore e reaplicamos a mesma
      // regra de status. Isso é deliberadamente mais restritivo do que
      // simplesmente ignorar a assinatura.
      //
      // Na fase de produção adicionaremos também uma política explícita de
      // validade temporal para essa autorização offline.
      // ------------------------------------------------------------------
      final cachedStoreDoc = await FirebaseFirestore.instance
          .collection('stores')
          .doc(widget.storeId)
          .get(const GetOptions(source: Source.cache));

      if (!isCurrent()) return;

      final originScope = await currentOfflineSaleScope();
      if (!isCurrent()) return;
      if (originScope == null || originScope['storeId'] != widget.storeId) {
        throw StateError('Contexto offline ausente ou de outra loja.');
      }


      if (!cachedStoreDoc.exists) {
        throw Exception(
          'Não foi possível validar a loja offline. Conecte-se à internet '
          'ao menos uma vez antes de usar vendas offline.',
        );
      }

      final cachedStoreData = cachedStoreDoc.data() as Map<String, dynamic>;
      final cachedStatus =
          cachedStoreData['subscriptionStatus'] as String? ?? 'trial';

      if (!_isAllowedSubscriptionStatus(cachedStatus)) {
        throw Exception(
          'Venda offline bloqueada: a última assinatura conhecida não está '
          'ativa.',
        );
      }

      final products = cart.items.values
          .map((item) => Map<String, dynamic>.from(item.toMap()))
          .toList();

      final knownStockByProduct = await _loadCachedStockForCart(cart);

      if (!isCurrent()) return;

      await _offlineSalesRepository!.validateStockAndSaveSale(
        localId: localSaleId,
        originScope: originScope,
        storeId: widget.storeId,
        totalAmount: cart.totalAmount,
        products: products,
        paymentMethod: paymentMethod,
        payments: payments,
        knownStockByProduct: knownStockByProduct,
        notes: widget.notes,
        customerId: cart.selectedCustomer?.id,
        customerName: cart.selectedCustomer?.name,
      );

      debugPrint(
        '💾 Venda salva offline após validação de estoque | '
        'localSaleId=$localSaleId | paymentMethod=$paymentMethod',
      );

      if (!mounted) return;
      // Keep the original cart/identity owned until confirmation or explicit
      // acknowledgement of the local capture. Never offer a second submission.
      setState(() {
        _nativeOutcome = NativeSaleOutcome.sending;
        _canAutoFinishNativeCapture = isCurrent;
        _closeNativeCapture = () {
          if (!mounted || _nativeOutcome == NativeSaleOutcome.sending) return;
          final confirmed = _nativeOutcome!.confirmed;
          if (_f12Enabled && confirmed) {
            // A later cart/session or synchronous cart listener must not be closed.
            if (!isCurrent() || !cart.clearIfCurrent(revision)) return;
          } else if (isCurrent()) {
            cart.clearIfCurrent(revision);
          }
          Navigator.of(context).pop(confirmed);
        };
      });
      try {
        final outcome = await finalizeCapturedNativeSale(localId: localSaleId,
          repository: _offlineSalesRepository,
          worker: widget.offlineQueueSync ?? OfflineSalesSyncService(repository: _offlineSalesRepository),
          online: widget.offlineConnectivityCheck ?? () => InternetConnection().hasInternetAccess);
        if (!mounted) return;
        // Reuse the published read-only prompt only for an unequivocally confirmed
        // current capture. The worker requires serverSaleId == original localId.
        if (outcome.confirmed && isCurrent()) {
          await _receiptPrompt.offer(context, storeId: widget.storeId,
            saleId: localSaleId, serverConfirmed: true, isCurrent: isCurrent);
        }
        if (!mounted) return;
        setState(() => _nativeOutcome = outcome);
      } catch (_) {
        if (mounted) setState(() => _nativeOutcome = NativeSaleOutcome.unknown);
      }
    } on OfflineStockValidationException catch (offlineStockError) {
      debugPrint(
        '⛔ VENDA OFFLINE BLOQUEADA POR ESTOQUE: '
        '${offlineStockError.friendlyMessage}',
      );

      if (!isCurrent()) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(offlineStockError.friendlyMessage),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 6),
        ),
      );
    } catch (offlineError) {
      debugPrint('❌ Não foi possível salvar a venda offline: $offlineError');

      if (!isCurrent()) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível salvar offline: $offlineError'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 8),
        ),
      );
    }
  }

  Future<void> _showSplitPaymentDialog({bool requireProtected = false}) async {
    if (_isLoading) return;
    if (_f12Enabled) setState(() => _splitDialogError = null);
    final cart = context.read<CartProvider>();
    final revision = cart.revision;
    final checkout = widget.localV2Checkout;
    final binding = checkout?.origin.capture();
    if (checkout != null && binding == null) return;
    final uid = checkout == null ? FirebaseAuth.instance.currentUser?.uid : null;
    final store = widget.storeId;
    final generation = _localViewGeneration;
    final notes = widget.notes;
    final payments = await showDialog<List<SalePaymentAllocation>>(
      context: context, builder: (_) => SplitPaymentDialog(reuseMethodFields: _f12Enabled, totalCents: (cart.totalAmount * 100).round(),
        pixQrCodeUrl: _pixQrCodeUrl));
    if (!mounted || payments == null) return;
    final sessionChanged = checkout == null ? FirebaseAuth.instance.currentUser?.uid != uid :
      !checkout.origin.isCurrent(binding!);
    if (!identical(cart.revision, revision) || sessionChanged || widget.storeId != store ||
        !identical(generation, _localViewGeneration) || widget.notes != notes ||
        !identical(widget.localV2Checkout, checkout)) {
      if (_f12Enabled) {
        setState(() => _splitDialogError = 'O carrinho ou a conta mudou. Confira a venda antes de pagar.');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('O carrinho ou a conta mudou. Confira a venda antes de pagar.')));
      }
      return;
    }
    await _handleInstantSale(splitPaymentMethod, payments: payments, requireProtected: requireProtected);
  }

  // Atualiza o diálogo de PIX para usar a imagem salva no Firestore (se existir)
  void _showPixDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Pagar com PIX'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Aponte a câmera para o QR Code para pagar.'),
            const SizedBox(height: 20),
            // Se estiver carregando, mostra spinner; se tiver URL mostra Image.network; se não, fallback para asset
            if (_pixLoading)
              const SizedBox(
                height: 150,
                width: 150,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_pixQrCodeUrl != null && _pixQrCodeUrl!.isNotEmpty)
              // Exibe a imagem do Firebase Storage com tratamento de erro e fit
              Image.network(
                _pixQrCodeUrl!,
                height: 150,
                width: 150,
                fit: BoxFit.contain,
                // em caso de falha, mostramos o placeholder local
                errorBuilder: (context, error, stackTrace) {
                  debugPrint('Erro ao carregar pixQrCodeUrl: $error');
                  return Image.asset(
                    'assets/images/pix_qrcode.png',
                    height: 150,
                    width: 150,
                  );
                },
              )
            else
              Image.asset(
                'assets/images/pix_qrcode.png',
                height: 150,
                width: 150,
              ),
          ],
        ),
        actions: [
          TextButton(
            child: const Text("Cancelar"),
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
          ElevatedButton(
            child: const Text("Pagamento Concluído"),
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _handleInstantSale('PIX');
            },
          ),
        ],
      ),
    );
  }

  // --- FUNÇÃO CENTRAL PARA O PROCESSO FIADO ---
  Future<void> _startFiadoProcess(Customer customer) async {
    if(_variantContext){
      if(!_variantReady||!_variantFeature('deferred'))return;
      final revision=context.read<CartProvider>().revision;Map<String,dynamic>? proof;
      final result=await showDialog<bool>(context:context,barrierDismissible:false,builder:(_)=>ConfirmFiadoDialog(
        storeId:widget.storeId,customer:customer,notes:widget.notes,
        onConfirm:(due,count,reviewed)async{
          if(!identical(reviewed,revision)||!identical(context.read<CartProvider>().revision,revision))throw StateError('Carrinho alterado. Confira os valores.');
          proof=await _sendVariant('A prazo',customer:customer,dueDate:due,count:count);
          if(proof!['status']!='confirmed')throw StateError('Venda não confirmada. Intenção original preservada.');return true;
        }));
      if(!mounted)return;
      if(result==true&&proof!=null){setState(()=>_isLoading=true);try{await _applyVariantConfirmation(proof!,revision);}
        catch(e){_variantError=e is StateError?e.message:'Consulte a venda original.';}finally{if(mounted)setState(()=>_isLoading=false);}}
      else{try{_variantPending=await _variantAccess!.pending();}catch(_){/* Preserve current intent. */}if(mounted)setState((){});}
      return;
    }
    final checkout = widget.localV2Checkout;
    if (checkout != null) {
      // Consultation also covers a prepared intent. Failure blocks legacy entry.
      try {
        final active = await checkout.recoverActive(widget.storeId);
        if (!mounted) return;
        if (active != null) throw StateError('Intencao V2 ativa.');
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Consulte a venda V2 pendente antes de iniciar o fiado.')));
        }
        return;
      }
    }
    if (checkout == null) {
      try {await requireNoActiveCommercialCheckout(Firebase.app().options.projectId, widget.storeId);}
      catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Venda V2 pendente. Consulte antes de iniciar o fiado.')));
        }
        return;
      }
      if (!mounted) return;
    }
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => ConfirmFiadoDialog(
        storeId: widget.storeId,
        customer: customer,
        notes: widget.notes,
      ),
    );

    if (result == true && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  // --- FUNÇÃO PARA SELECIONAR CLIENTE ---
  void _selectCustomerForFiado() {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Selecionar Cliente – Crédito'),
          content: SizedBox(
            width: MediaQuery.sizeOf(ctx).width > 768 ? 680 : double.maxFinite,
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('stores')
                  .doc(widget.storeId)
                  .collection('customers')
                  .orderBy('name')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData) {
                  return const Center(
                    child: Text('Nenhum cliente cadastrado.'),
                  );
                }

                final customersDocs = snapshot.data!.docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;

                  return data['isArchived'] != true;
                }).toList();

                if (customersDocs.isEmpty) {
                  return const Center(
                    child: Text('Nenhum cliente ativo cadastrado.'),
                  );
                }
                return ListView.builder(
                  shrinkWrap: true,
                  itemCount: customersDocs.length,
                  itemBuilder: (context, index) {
                    final customer = Customer.fromFirestore(
                      customersDocs[index],
                    );
                    return ListTile(
                      title: Text(customer.name),
                      onTap: () {
                        Navigator.of(ctx).pop(); // Fecha o diálogo de seleção
                        _startFiadoProcess(customer); // Chama a função central
                      },
                    );
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              child: const Text('Cancelar'),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        );
      },
    );
  }

  Widget _paymentOption({required IconData icon, required Color color,
      required String title, String? subtitle, bool enabled = true, VoidCallback? onTap}) =>
    ListTile(enabled: enabled, onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      title: Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 30, color: color), const SizedBox(width: 12),
        Flexible(child: Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18))),
      ])),
      subtitle: subtitle == null ? null : Text(subtitle, textAlign: TextAlign.center));

  @override
  Widget build(BuildContext context) {
    if (_nativeOutcome != null) {
      if (_f12Enabled && _receiptPrompt.isOffering) {
        return const SizedBox(height: 180);
      }
      return NativeSaleCompletion(outcome: _nativeOutcome!,
        autoFinishConfirmed: _f12Enabled,
        canAutoFinish: _canAutoFinishNativeCapture,
        onClose: () => _closeNativeCapture?.call());
    }
    if (_isLoading) {
      if (_f12Enabled && _receiptPrompt.isOffering) {
        return const PopScope(canPop: false, child: SizedBox(height: 180));
      }
      return PopScope(canPop: false, child: SizedBox(
        height: 300,
        child: Center(child: (kIsWeb || widget.protectedCheckoutFactory != null || _variantAccess!=null) && _receiptPrompt.isOffering
            ? const Text('Venda concluída. Finalizando cupom…')
            : const CircularProgressIndicator()),
      ));
    }

    final cart = Provider.of<CartProvider>(context, listen: false);

    return SafeArea(
      child: SingleChildScrollView(
        key: const ValueKey('payment-options-scroll'),
        child: Align(alignment: Alignment.topCenter, heightFactor: 1,
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(padding: const EdgeInsets.all(20),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (_f12Enabled && _splitDialogError != null) Text(_splitDialogError!, textAlign: TextAlign.center),
                  const Text('Escolha a forma de pagamento', textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  if(_variantContext&&_variantLoading)const LinearProgressIndicator(),
                  if(_variantContext&&_variantError!=null)Text(_variantError!,textAlign:TextAlign.center),
                  if(_variantContext&&cart.simpleItemCount>0&&!_variantFeature('mixed'))const Text(
                    'Venda conjunta ainda não liberada para estes itens. Revalide a seleção das variantes.',textAlign:TextAlign.center),
                  if(_variantContext&&_variantPending!=null)...[
                    Text('Venda original: ${_variantPending!['command']['saleId']} · ${_variantPending!['status']}',textAlign:TextAlign.center),
                    Center(child:TextButton(onPressed:_consultVariant,child:const Text('Consultar resultado — sem reenviar'))),
                    if(['confirmed','rejected'].contains(_variantPending!['status']))Center(child:TextButton(
                      onPressed:()async{await _variantAccess!.acknowledge();await _loadVariant();},child:const Text('Reconhecer resultado e revisar carrinho'))),
                  ],
                  if (_protectedPendingError != null) Text(_protectedPendingError!, textAlign: TextAlign.center),
                  if (_protectedPending != null) ...[
                    Text('Operação protegida pendente: ${_protectedPending!['status']}. '
                      '${_protectedPending!['kind'] == 'instant' ? 'Preserve a referência original.' : 'Consulte no fluxo de origem.'}',
                      textAlign: TextAlign.center),
                    if (_protectedPending!['kind'] == 'instant') Center(child: TextButton(
                      onPressed: _consultProtectedInstant,
                      child: Text(_protectedNeedsConsultation ? 'Consultar venda protegida (sem reenviar)' : 'Revisar resultado da venda protegida'))),
                  ],
                  _paymentOption(icon:Icons.money,color:Colors.green,title:'Dinheiro',
                    enabled:!_variantContext||_variantReady,
                    onTap:_variantContext&&!_variantReady?null:()=>_handleInstantSale('Dinheiro')),
                  _paymentOption(icon:Icons.credit_card,color:Colors.blueAccent,title:'Cartão de crédito',
                    enabled:!_variantContext||_variantReady,
                    onTap:_variantContext&&!_variantReady?null:()=>_handleInstantSale('Cartão de crédito')),
                  _paymentOption(icon:Icons.credit_card_outlined,color:Colors.indigo,title:'Cartão de débito',
                    enabled:!_variantContext||_variantReady,
                    onTap:_variantContext&&!_variantReady?null:()=>_handleInstantSale('Cartão de débito')),
                  _paymentOption(icon:Icons.pix,color:Colors.cyan,title:'PIX',
                    enabled:!_variantContext||_variantReady,onTap:_variantContext&&!_variantReady?null:_showPixDialog),
                  if (kIsWeb && widget.localV2Checkout == null && !cart.hasVariants) ...[
                    if (_splitError != null) Text(_splitError!,textAlign:TextAlign.center),
                    if (_splitPending != null) ...[
                      Text('Intenção original: ${_splitPending!['command']['saleId']} · ${_splitPending!['state']}',textAlign:TextAlign.center),
                      Center(child:TextButton(onPressed:_consultSplit,child:const Text('Consultar resultado — sem reenviar'))),
                      if (['confirmed','rejected'].contains(_splitPending!['state']))Center(child:TextButton(
                        onPressed:()async{await _webSplit!.acknowledge();await _loadSplit();},child:const Text('Reconhecer resultado e revisar carrinho'))),
                    ] else _paymentOption(icon:Icons.call_split,color:Colors.deepPurple,title:'Dividir pagamento',
                      subtitle:'Combine 2 a 4 meios pagos agora',onTap:_dividePayment),
                  ],
                  if(_variantContext&&!widget.variantRecovery&&_variantFeature('split'))_paymentOption(
                    icon:Icons.call_split,color:Colors.deepPurple,title:'Dividir pagamento',
                    subtitle:'Combine 2 a 4 meios pagos agora',onTap:_variantReady?_dividePayment:null),
                  if ((!kIsWeb || widget.localV2Checkout != null)&&!_variantContext)_paymentOption(
                    icon:Icons.call_split,color:Colors.deepPurple,title:'Dividir pagamento',
                    subtitle:'Combine dinheiro, PIX e cartões',onTap:_showSplitPaymentDialog),
                  if (_fiadoIsEnabled&&(!_variantContext||!widget.variantRecovery&&_variantFeature('deferred')&&_variantReady)) ...[
                    const Divider(),
                    _paymentOption(icon:Icons.person_add_alt_1,color:Colors.orange,title:'Crédito / A Prazo',onTap:(){
                      final selectedCustomer=cart.selectedCustomer;
                      if(selectedCustomer!=null){_startFiadoProcess(selectedCustomer);}else{_selectCustomerForFiado();}
                    }),
                  ],
                  const SizedBox(height: 8),
                  Center(child:TextButton(onPressed:()=>Navigator.of(context).pop(),child:const Text('Cancelar'))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
