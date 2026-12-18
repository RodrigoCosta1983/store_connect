import 'f15_admission.dart';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../firebase/app_environment.dart';
import 'cash_management.dart';
import 'cash_check_service.dart';

class CashCursor {
  final Object? last;
  final bool done;
  const CashCursor(this.last, this.done);
}
class CashPage {
  final List<CashFact> facts;
  final Map<String, CashCursor> cursors;
  final Map<String, String> operatorNames;
  final String storeName;
  const CashPage(this.facts, this.cursors, {this.operatorNames = const {}, this.storeName = ''});
  bool get complete => cursors.values.every((c) => c.done);
}
abstract class CashReadSource {
  Future<CashPage> read(CashPeriod period, Map<String, CashCursor> cursors);
}

// Enrich only validated account receipts, in bounded batches. No financial
// facts, receipt hashes, or historical descriptions are changed.
Future<List<CashFact>> cashEnrichCustomerNames({
  required Iterable<CashFact> facts,
  required String storeId,
  required String project,
  required Future<Map<String, Map<String, dynamic>>> Function(List<String>) loadBatch,
}) async {
  final records = facts.toList();
  final ids = <String>{};
  for (final f in records) {
    if (f.storeId != storeId) continue;
    final id = cashDebtCustomerId(f, project);
    if (id != null) ids.add(id);
  }
  final unique = ids.toList();
  final names = <String, String>{};
  for (var i = 0; i < unique.length; i += 10) {
    final group = unique.skip(i).take(10).toList();
    final found = await loadBatch(group);
    for (final id in group) {
      final data = found[id];
      final name = data?['name'];
      if (data != null && (data['storeId'] == null || data['storeId'] == storeId) &&
          name is String && name.trim().isNotEmpty) names[id] = name.trim();
    }
  }
  return records.map((f) {
    final id = f.storeId == storeId ? cashDebtCustomerId(f, project) : null;
    if (id == null) return f;
    return CashFact(id: f.id, collection: f.collection, storeId: f.storeId,
        data: f.data, date: f.date, recordedAt: f.recordedAt,
        receipt: f.receipt, pending: f.pending, provenCashMethod: f.provenCashMethod,
        currentCustomerName: names[id]);
  }).toList();
}

/// Existing collections only. No mutation-store access, callable, recovery,
/// write, profile enrichment per row or financial provider invocation.
class FirestoreCashReadSource implements CashReadSource {
  final String storeId;
  static const pageSize = 200;
  FirestoreCashReadSource(this.storeId);
  static const queries = {
    'sales': ('sales', 'createdAt'),
    'cash-effective': ('cash_flow', 'occurredAt'),
    'cash-registered': ('cash_flow', 'createdAt'),
  };
  @override
  Future<CashPage> read(CashPeriod period, Map<String, CashCursor> cursors) async {
    final app = Firebase.app();
    if (app.options.projectId != AppConfiguration.environment.projectId || storeId.isEmpty || storeId.contains('/')) throw StateError('Projeto ou loja inválidos.');
    if (AppConfiguration.environment == AppEnvironment.production && !await confirmF15Admission(storeId)) throw StateError('Gestão de caixa não habilitada para esta loja.');
    final auth = FirebaseAuth.instanceFor(app: app), db = FirebaseFirestore.instanceFor(app: app);
    final user = auth.currentUser;
    if (user == null) throw StateError('Entre novamente para consultar o caixa.');
    var replaced = false;
    final observer = auth.authStateChanges().listen((v) { if (v?.uid != user.uid) replaced = true; });
    void current() { if (replaced || auth.currentUser?.uid != user.uid) throw StateError('Sessão substituída. Dados da consulta descartados.'); }
    Future<Map<String, dynamic>> scope() async {
      current();
      final profile = await db.collection('users').doc(user.uid).get(const GetOptions(source: Source.server));
      current(); final data = profile.data();
      if (!profile.exists || profile.metadata.isFromCache || profile.metadata.hasPendingWrites ||
          data?['storeId'] != storeId || '${data?['accessStatus']}'.toLowerCase() == 'revoked' ||
          !['admin','gerente','operador','caixa','vendedor'].contains(data?['role'])) {
        throw StateError('Sessão ou acesso à loja não confirmado pelo servidor.');
      }
      return data!;
    }
    try {
      final before = await scope(), rows = <String, CashFact>{}, next = <String, CashCursor>{};
      var storeName = '';
      if (cursors.isEmpty) {
        final store = await db.collection('stores').doc(storeId).get(const GetOptions(source: Source.server));
        current();
        if (!store.exists || store.metadata.isFromCache || store.metadata.hasPendingWrites) throw StateError('Loja não confirmada pelo servidor.');
        final name = store.data()?['name'];
        if (name is String) storeName = name.trim();
      }
      for (final spec in queries.entries) {
        current(); final old = cursors[spec.key];
        if (old?.done == true) { next[spec.key] = old!; continue; }
        Query<Map<String,dynamic>> query = db.collection('stores').doc(storeId).collection(spec.value.$1)
            .where(spec.value.$2, isGreaterThanOrEqualTo: Timestamp.fromDate(period.start))
            .where(spec.value.$2, isLessThan: Timestamp.fromDate(period.end))
            .orderBy(spec.value.$2, descending: true).limit(pageSize + 1);
        if (old?.last != null) query = query.startAfterDocument(old!.last as DocumentSnapshot);
        final page = await query.get(const GetOptions(source: Source.server)); current();
        if (page.metadata.isFromCache || page.metadata.hasPendingWrites) throw StateError('Consulta não confirmada pelo servidor.');
        final docs = page.docs.take(pageSize).toList();
        next[spec.key] = CashCursor(docs.isEmpty ? old?.last : docs.last, page.docs.length <= pageSize);
        for (final doc in docs) {
          final data = doc.data();
          final effective = spec.value.$1 == 'cash_flow' && data['source'] == 'manual' && data.containsKey('occurredAt')
              ? data['occurredAt'] : data['createdAt'];
          final registration = spec.value.$1 == 'sales' && data['syncOrigin'] == 'offline' ? data['syncedAt'] : data['createdAt'];
          final fact = CashFact(id: doc.id, collection: spec.value.$1, storeId: storeId,
              data: data, date: effective is Timestamp ? effective.toDate() : null,
              recordedAt: registration is Timestamp ? registration.toDate() : null,
              pending: doc.metadata.hasPendingWrites || doc.metadata.isFromCache);
          // The createdAt leg supplies legacy records. The occurredAt leg
          // supplies retroactive manual entries, independent of registration day.
          if (fact.date == null || period.contains(fact.date!)) {
            if (rows[fact.key] != null && rows[fact.key]!.fingerprint != fact.fingerprint) {
              throw StateError('Registro alterado entre as consultas. Atualize para conferir.');
            }
            rows[fact.key] = fact;
          }
        }
      }
      // Bind debt receipts in batches, never by description or result.status alone.
      final debtIds = rows.values.where((r) => r.collection == 'cash_flow' &&
          (RegExp(r'^debt-payment-v1-[0-9a-f]{64}$').hasMatch(r.id) || r.id.startsWith('manual-cash-v1-') && r.data.containsKey('paymentMethod'))).map((r) => r.id).toList();
      for (var i = 0; i < debtIds.length; i += 30) {
        final ids = debtIds.skip(i).take(30).toList();
        final receipts = await db.collection('stores').doc(storeId).collection('auditLogs')
            .where(FieldPath.documentId, whereIn: ids).get(const GetOptions(source: Source.server));
        current();
        if (receipts.metadata.isFromCache || receipts.metadata.hasPendingWrites) throw StateError('Comprovantes não confirmados pelo servidor.');
        for (final receipt in receipts.docs) {
          final key = 'cash_flow/${receipt.id}', old = rows[key];
          if (old == null) continue;
          rows[key] = CashFact(id: old.id, collection: old.collection, storeId: old.storeId,
              data: old.data, date: old.date, recordedAt: old.recordedAt, pending: old.pending,
              receipt: receipt.data());
        }
      }
      final displayRows = await cashEnrichCustomerNames(
        facts: rows.values, storeId: storeId, project: AppConfiguration.environment.projectId,
        loadBatch: (ids) async {
          current();
          try {
            final customers = await db.collection('stores').doc(storeId).collection('customers')
                .where(FieldPath.documentId, whereIn: ids).get(const GetOptions(source: Source.server));
            current();
            if (customers.metadata.isFromCache || customers.metadata.hasPendingWrites) {
              return <String, Map<String, dynamic>>{};
            }
            return <String, Map<String, dynamic>>{
              for (final doc in customers.docs)
                if (!doc.metadata.isFromCache && !doc.metadata.hasPendingWrites) doc.id: doc.data(),
            };
          } on FirebaseException {
            // Optional display metadata must not invalidate financial totals.
            // Session/scope checks still run; never fall back to a stale name.
            current();
            return <String, Map<String, dynamic>>{};
          }
        },
      );
      final after = await scope();
      if (before['role'] != after['role'] || before['accessStatus'] != after['accessStatus']) throw StateError('Permissões alteradas durante a consulta.');
      final name = after['name'];
      return CashPage(displayRows, next,
          operatorNames: name is String && name.trim().isNotEmpty ? {user.uid: name.trim()} : const {}, storeName: storeName);
    } finally { await observer.cancel(); }
  }
}

class CashManagementController extends ChangeNotifier {
  final String storeId;
  final CashReadSource source;
  CashPeriod period;
  bool today = true, loading = false, changedSinceRead = false;
  String? error;
  String? _previousDigest, _previousPeriod;
  Map<String, CashCursor> _cursors = {};
  final List<CashFact> _facts = [];
  Map<String,String> operatorNames = {};
  String storeName = '';
  int _generation = 0;
  bool _disposed = false;
  CashSummary? summary;
  // There is no authorized persisted opening/check contract in the baseline.
  // Tests may supply semantic opening evidence; runtime always leaves it null.
  final CashOpening? opening;
  final CashCheckSession? checks;
  Map<String,dynamic>? protectedReference, pendingCheck;
  String? checkError, checkMessage;
  bool checkBusy=false;
  Future<void> loadCheckHistory() async {
    final cursor=protectedReference?['nextCursor'];
    if(checks==null||cursor is! String||checkBusy)return;
    checkBusy=true;notifyListeners();final selected=period.key;
    try {final next=await checks!.load(period,cursor:cursor);if(_disposed||period.key!=selected)return;
      final previous=List<dynamic>.from(protectedReference?['history']??[]);
      protectedReference={...next,'history':[...previous,...List<dynamic>.from(next['history']??[])]};
      if(summary!=null)summary=CashSummary.authoritative(summary!,Map<String,dynamic>.from(next['summary'] as Map));
    }catch(_){checkError='Não foi possível consultar outras conferências. Nenhuma gravação foi enviada.';}
    finally{if(!_disposed){checkBusy=false;notifyListeners();}}
  }
  Future<void> recordCheck(String kind,int cents,String note,{String? openingMovementId}) async {
    if(_disposed||checks==null||protectedReference==null||checkBusy||!period.singleDay||loading)throw StateError('Referência protegida indisponível. Atualize o dia.');
    final reference=protectedReference!, selected=period.key;
    checkBusy=true;checkMessage=null;checkError=null;notifyListeners();
    try {
      final result=await checks!.record({'businessDate':period.first.toIso8601String().substring(0,10),'timezonePolicy':cashTimezonePolicy,
        'kind':kind,if(kind=='openingDeclaration')'declaredOpeningCents':cents,if(kind=='reconciliation')'countedCents':cents,
        if(openingMovementId!=null)'openingMovementId':openingMovementId,'note':note,'expectedRevision':reference['revision'],'expectedReferenceHash':reference['referenceHash']});
      if(_disposed||period.key!=selected)return;
      checkMessage=result['status']=='confirmed'?'Registro confirmado pelo servidor.':result['status']=='rejected'?'Referência alterada ou declaração recusada. Atualize o dia antes de uma nova ação.':'Resultado ainda não confirmado. Consulte a conferência original; não registre novamente.';
      await refresh();
    }catch(_){if(!_disposed&&period.key==selected){checkError='Não foi possível confirmar o resultado. Consulte a conferência original. Nenhum reenvio automático será realizado.';pendingCheck=await checks!.pending();}}
    finally{if(!_disposed){checkBusy=false;notifyListeners();}}
  }
  Future<void> lookupCheck() async {
    if(checks==null||checkBusy)return;checkBusy=true;checkError=null;notifyListeners();final selected=period.key;
    try {final result=await checks!.lookup();if(_disposed||period.key!=selected)return;
      checkMessage=result['status']=='confirmed'?'Conferência original confirmada pelo servidor.':'Registro não localizado. A intenção permanece preservada; nada foi reenviado.';
      await refresh();
    }catch(_){if(!_disposed&&period.key==selected)checkError='Não foi possível consultar a conferência original. Nenhum reenvio foi realizado.';}
    finally{if(!_disposed){checkBusy=false;notifyListeners();}}
  }
  CashManagementController({required this.storeId, CashReadSource? source, DateTime? now, this.opening, CashCheckSession? checks})
      : checks = checks ?? (source==null?CashCheckSession(storeId):null), source = source ?? FirestoreCashReadSource(storeId), period = CashPeriod.today(now ?? DateTime.now());
  bool get hasMore => _cursors.isNotEmpty && _cursors.values.any((c) => !c.done);
  Future<void> select(CashPeriod value, {bool followToday = false}) async {
    period = value; today = followToday; await refresh();
  }
  Future<void> refresh() => _load(reset: true);
  Future<void> more() async { if (!loading && hasMore) await _load(reset: false); }
  Future<void> tick(DateTime now, {bool resume = false}) async {
    final value = CashPeriod.today(now);
    if (today && value.key != period.key) { period = value; await refresh(); }
    else if (resume) { await refresh(); }
  }
  Future<void> _load({required bool reset}) async {
    if (_disposed || !reset && loading) return;
    final generation = ++_generation, selected = period;
    if (reset) { protectedReference=null;checkError=null;pendingCheck=null; _cursors = {}; _facts.clear(); summary = null; operatorNames = {}; storeName = ''; changedSinceRead = false; }
    loading = true; error = null; notifyListeners();
    try {
      final page = await source.read(selected, Map.unmodifiable(_cursors));
      if (_disposed || generation != _generation || selected.key != period.key) return;
      _facts.addAll(page.facts); _cursors = page.cursors; operatorNames = page.operatorNames;
      if (page.storeName.isNotEmpty) storeName = page.storeName;
      summary = CashSummary.project(project: AppConfiguration.environment.projectId, storeId: storeId,
          period: selected, records: _facts, allPages: page.complete, opening: opening);
      if (page.complete) {
        changedSinceRead = _previousPeriod == selected.key && _previousDigest != null && _previousDigest != summary!.digest;
        _previousDigest = summary!.digest; _previousPeriod = selected.key;
        if(checks!=null&&selected.singleDay){
          try {
            final protected=await checks!.load(selected), pending=await checks!.pending();
            if(_disposed||generation!=_generation||selected.key!=period.key)return;
            summary=CashSummary.authoritative(summary!,Map<String,dynamic>.from(protected['summary'] as Map));
            protectedReference=protected;pendingCheck=pending;
          }catch(_){if(!_disposed&&generation==_generation)checkError='Referência protegida indisponível no servidor. Resumo local não autoriza registro oficial.';}
        }

      }
    } catch (e) {
      if (_disposed || generation != _generation) return;
      error = e is StateError ? e.message : e is FormatException ? e.message : 'Não foi possível consultar o período no servidor. Nenhuma operação comercial foi enviada.';
      summary = null;
    } finally {
      if (!_disposed && generation == _generation) { loading = false; notifyListeners(); }
    }
  }
  @override void dispose() { _disposed = true; _generation++; super.dispose(); }
}
