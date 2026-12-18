import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../models/sale_payment_allocation.dart';
import 'sale_mutation_command.dart' show saleHash, saleKeys, saleId;

/// Civil dates use São Paulo rules, not the device timezone.
/// Public-domain IANA southamerica/Brazil rules covering 2000 onward.
/// Source: https://data.iana.org/time-zones/tzdb/southamerica (13/12/2026).
class CashPeriod {
  final DateTime first, last;
  CashPeriod(DateTime first, DateTime last)
      : first = DateTime.utc(first.year, first.month, first.day),
        last = DateTime.utc(last.year, last.month, last.day) {
    if (first.year < 2000 || last.year > 2100 || this.last.isBefore(this.first)) {
      throw const FormatException('Revise o intervalo (datas a partir de 2000).');
    }
  }
  static const zone = 'America/Sao_Paulo';
  static final _transitions = _brazilTransitions();
  static List<(DateTime, int)> _brazilTransitions() {
    // from,to,month,day-or-Sunday-lower-bound,is-Sunday-rule,new-UTC-offset
    const rules = [
      (2000,2000,2,27,false,-3), (2000,2001,10,8,true,-2),
      (2001,2006,2,15,true,-3), (2002,2002,11,3,false,-2),
      (2003,2003,10,19,false,-2), (2004,2004,11,2,false,-2),
      (2005,2005,10,16,false,-2), (2006,2006,11,5,false,-2),
      (2007,2007,2,25,false,-3), (2007,2007,10,8,true,-2),
      (2008,2017,10,15,true,-2), (2008,2011,2,15,true,-3),
      (2012,2012,2,22,true,-3), (2013,2014,2,15,true,-3),
      (2015,2015,2,22,true,-3), (2016,2019,2,15,true,-3),
      (2018,2018,11,1,true,-2),
    ];
    final wall = <(DateTime,int)>[];
    for (final r in rules) {
      for (var year = r.$1; year <= r.$2; year++) {
        var date = DateTime.utc(year,r.$3,r.$4);
        if (r.$5) date = date.add(Duration(days:(DateTime.sunday-date.weekday+7)%7));
        wall.add((date,r.$6));
      }
    }
    wall.sort((a,b)=>a.$1.compareTo(b.$1));
    var offset = -2; // DST in force at 2000-01-01 in São Paulo.
    final result = <(DateTime,int)>[];
    for (final row in wall) {
      result.add((row.$1.subtract(Duration(hours:offset)),row.$2)); offset=row.$2;
    }
    return result;
  }
  static DateTime civil(DateTime instant) {
    var offset = -2;
    for (final row in _transitions) {
      if (instant.toUtc().isBefore(row.$1)) break;
      offset = row.$2;
    }
    return instant.toUtc().add(Duration(hours:offset));
  }
  static DateTime _midnight(DateTime day) {
    // Historic spring transitions skipped civil00:00. First valid instant of
    // that civil day is03:00UTC; ordinary DST days start02:00UTC.
    final candidate = day.add(const Duration(hours:2)), local = civil(candidate);
    return local.year==day.year && local.month==day.month && local.day==day.day
        ? candidate : day.add(const Duration(hours:3));
  }
  factory CashPeriod.today(DateTime now) => CashPeriod(civil(now), civil(now));
  DateTime get start => _midnight(first);
  DateTime get end => _midnight(last.add(const Duration(days:1)));
  bool contains(DateTime time) => !time.toUtc().isBefore(start) && time.toUtc().isBefore(end);
  bool get singleDay => first == last;
  String get key => '${first.toIso8601String()}/${last.toIso8601String()}';
  String get label => '${cashDate(first)}${singleDay ? '' : ' a ${cashDate(last)}'}';
  String state(DateTime now) => last.isBefore(CashPeriod.today(now).first)
      ? 'Encerrado automaticamente — sem conferência'
      : 'Em andamento';
}

String cashDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
int? cashCents(dynamic value) => value is num && value.isFinite && value >= 0
    ? parsePaymentCents(value.toString()) : null;
int checkedCashAdd(int a, int b) {
  final n = a + b;
  if (n.abs() > 9007199254740991) throw const FormatException('Total fora do limite monetário seguro.');
  return n;
}

class CashFact {
  final String id, collection, storeId;
  final Map<String, dynamic> data;
  final Map<String, dynamic>? receipt;
  final DateTime? date, recordedAt;
  final bool pending;
  /// Semantic input for the projection. Existing cash_flow writers do NOT
  /// provide a proven payment method, so the production reader leaves it null.
  final String? provenCashMethod;
  final String? currentCustomerName; // Display only; excluded from financial fingerprint.
  CashFact({required this.id, required this.collection, required this.storeId,
    required Map<String, dynamic> data, required this.date, this.recordedAt,
    this.receipt, this.pending = false, this.provenCashMethod, this.currentCustomerName}) : data = Map.unmodifiable(data);
  String get key => '$collection/$id';
  String get fingerprint => sha256.convert(utf8.encode(jsonEncode({
    'key': key, 'store': storeId, 'date': date?.toUtc().toIso8601String(),
    'recorded': recordedAt?.toUtc().toIso8601String(),
    for (final key in ['totalAmount','totalCents','amount','paymentMethod','payments','status','state','isPaid','type'])
      key: data[key],
  }))).toString();
}

bool cashDebtConfirmed(CashFact fact, String project) {
  try {
    final p = fact.receipt;
    if (p == null || p['protocol'] != 'receiveDebtPaymentV1' ||
        p['schemaVersion'] != 1 || !['admin','gerente','operador','caixa','vendedor'].contains(p['role']) ||
        p['storeId'] != fact.storeId || p['cashFlowId'] != fact.id) return false;
    final command = Map<String, dynamic>.from(p['command'] as Map);
    final scope = Map<String, dynamic>.from(command['scope'] as Map);
    final result = Map<String, dynamic>.from(p['result'] as Map);
    saleKeys(command, {'schemaVersion','requestId','scope','customerId','saleId','amountCents',if(command.containsKey('paymentMethod'))'paymentMethod'});
    if(command.containsKey('paymentMethod')&&!instantPaymentMethods.contains(command['paymentMethod']))return false;
    saleKeys(scope, {'projectId','storeId','uid'});
    saleKeys(result, {'status','requestId','amountCents','remainingDebtCents','applied','replayed'});
    for (final id in [...scope.values, command['requestId'], command['customerId'] ?? command['saleId']]) {
      if (saleId(id).length > 128) return false;
    }
    if (command['schemaVersion'] != 1 || (command['customerId'] == null) == (command['saleId'] == null) ||
        result['replayed'] is! bool || result['remainingDebtCents'] is! int || (result['remainingDebtCents'] as int) < 0) return false;
    // receiveDebtPaymentV1 hashes JSON.stringify(parse(input)), whose ordered
    // fields differ from the sorted JSON used by local mutation-store seals.
    final parsed = {'schemaVersion': 1, 'requestId': command['requestId'],
      'scope': {'projectId': scope['projectId'], 'storeId': scope['storeId'], 'uid': scope['uid']},
      'customerId': command['customerId'], 'saleId': command['saleId'], 'amountCents': command['amountCents'],
      if(command.containsKey('paymentMethod'))'paymentMethod':command['paymentMethod']};
    final requestHash = sha256.convert(utf8.encode(jsonEncode(parsed))).toString();
    var applied = 0;
    final seen = <String>{};
    for (final raw in result['applied'] as List) {
      final row = Map<String,dynamic>.from(raw as Map);
      saleKeys(row, {'saleId','installmentIndex','amountCents'});
      if (saleId(row['saleId']).length > 128 || row['amountCents'] is! int || (row['amountCents'] as int) <= 0 ||
          row['installmentIndex'] != null && (row['installmentIndex'] is! int || (row['installmentIndex'] as int) < 0) ||
          command['saleId'] != null && command['saleId'] != row['saleId'] ||
          !seen.add('${row['saleId']}/${row['installmentIndex']}')) return false;
      applied = checkedCashAdd(applied, row['amountCents'] as int);
    }
    return scope['projectId'] == project && scope['storeId'] == fact.storeId &&
        scope['uid'] == p['actorUid'] && p['actorUid'] is String &&
        (p['actorUid'] as String).isNotEmpty && command['requestId'] is String &&
        p['requestHash'] == requestHash && applied == command['amountCents'] &&
        fact.id == 'debt-payment-v1-${saleHash(command['requestId'])}' &&
        result['status'] == 'confirmed' && result['requestId'] == command['requestId'] &&
        result['amountCents'] == command['amountCents'] &&
        command['amountCents'] is int && (command['amountCents'] as int) > 0 && (command['amountCents'] as int) <= 100000000000 &&
        cashCents(fact.data['amount']) == command['amountCents'] && fact.data['type'] == 'Entrada';
  } catch (_) { return false; }
}

// Display metadata only: never use customer names to identify a payment.
String? cashDebtCustomerId(CashFact f, String project) {
  if (f.collection != 'cash_flow' || f.pending ||
      (f.data['storeId'] != null && f.data['storeId'] != f.storeId) ||
      (f.data['status'] != null && f.data['status'] != 'confirmed') ||
      (f.data['state'] != null && f.data['state'] != 'confirmed') ||
      !cashDebtConfirmed(f, project)) return null;
  final command = f.receipt!['command'] as Map;
  final id = command['customerId'];
  return id is String && id.isNotEmpty && id == id.trim() &&
      !id.contains('/') && id != '.' && id != '..' ? id : null;
}

String? cashCustomerReceiptDescription(CashFact f, String project) {
  if (cashDebtCustomerId(f, project) == null) return null;
  final name = f.currentCustomerName;
  return name == null || name.trim().isEmpty
      ? 'Recebimento de cliente — cadastro indisponível'
      : 'Recebimento de ${name.trim()}';
}

String? cashProvenMethod(CashFact f,String project) {
  try {
    final method=f.data['paymentMethod'],p=f.receipt;
    if(!instantPaymentMethods.contains(method)||p==null)return null;
    final command=Map<String,dynamic>.from(p['command'] as Map);
    if(command['paymentMethod']!=method)return null;
    if(f.id.startsWith('debt-payment-v1-'))return cashDebtConfirmed(f,project)?method as String:null;
    final scope=Map<String,dynamic>.from(command['scope'] as Map),result=Map<String,dynamic>.from(p['result'] as Map);
    saleKeys(command,{'schemaVersion','requestId','scope','amountCents','type','category','reason','occurredAtMs','paymentMethod'});
    saleKeys(scope,{'projectId','uid','storeId'});
    final ordered={'schemaVersion':1,'requestId':command['requestId'],'scope':{'projectId':scope['projectId'],'uid':scope['uid'],'storeId':scope['storeId']},
      'amountCents':command['amountCents'],'type':command['type'],'category':command['category'],'reason':command['reason'],'occurredAtMs':command['occurredAtMs'],'paymentMethod':method};
    if(p['protocol']!='createManualCashV1'||p['storeId']!=f.storeId||scope['storeId']!=f.storeId||scope['projectId']!=project||
      scope['uid']!=p['actorUid']||!['admin','gerente','operador','caixa','vendedor'].contains(p['role'])||command['schemaVersion']!=1||
      result['status']!='confirmed'||result['requestId']!=command['requestId']||result['cashFlowId']!=f.id||
      f.id!='manual-cash-v1-${saleHash(command['requestId'])}'||p['requestHash']!=sha256.convert(utf8.encode(jsonEncode(ordered))).toString()||
      command['amountCents']!=cashCents(f.data['amount'])||command['type']!=f.data['type']||command['reason']!=f.data['reason']||
      command['category']!=f.data['category']||command['occurredAtMs']!=f.date?.millisecondsSinceEpoch)return null;
    return method as String;
  }catch(_){return null;}
}

class CashOpening {
  final String storeId, dayKey;
  final int cents;
  final String? includedMovementId;
  const CashOpening(this.storeId, this.dayKey, this.cents, {this.includedMovementId});
}

class CashSummary {
  final Map<String, int> sales = {for (final m in [...instantPaymentMethods, 'Fiado', 'Não classificado']) m: 0};
  final List<String> warnings = [];
  final List<CashFact> facts = [];
  final List<CashFact> historyFacts = [];
  final Map<String,int> debtByMethod={for(final m in [...instantPaymentMethods,'Não classificado'])m:0},
      manualInByMethod={for(final m in [...instantPaymentMethods,'Não classificado'])m:0},
      manualOutByMethod={for(final m in [...instantPaymentMethods,'Não classificado'])m:0};
  int totalSales = 0, debtReceived = 0, cashSales = 0, cashDebt = 0, otherCashIn = 0,
      cashOut = 0, unclassifiedMovements = 0, saleCount = 0, excluded = 0;
  bool complete, physicalComplete = true;
  bool cashSalesComplete=true, cashDebtComplete=true, otherCashInComplete=true, cashOutComplete=true;
  int? openingCents;
  CashSummary._(this.complete);
  int? get cashIn => complete && cashSalesComplete && cashDebtComplete && otherCashInComplete ? checkedCashAdd(checkedCashAdd(cashSales, cashDebt), otherCashIn) : null;
  int? get netCash => cashIn == null || !cashOutComplete ? null : cashIn! - cashOut;
  int? get expectedCash => netCash == null || openingCents == null ? null : checkedCashAdd(openingCents!, netCash!);
  // Presentation only: strict cashIn/netCash/expectedCash remain authoritative.
  int? get knownCashIn => complete ? checkedCashAdd(checkedCashAdd(cashSales,cashDebt),otherCashIn) : null;
  int? get knownNetCash => knownCashIn==null ? null : checkedCashAdd(knownCashIn!,-cashOut);
  int? get knownExpectedCash => knownNetCash==null || openingCents==null ? null : checkedCashAdd(openingCents!,knownNetCash!);
  bool get expectedCashIsPartial => knownExpectedCash!=null && expectedCash==null;
  int? get pendingClassificationCents => complete ? checkedCashAdd(unclassifiedMovements,sales['Não classificado']??0) : null;
  String? get partialCashNotice => complete && !physicalComplete ? 'Valores parciais comprovados. ${paymentMoney(pendingClassificationCents!)} pendentes de classificação; não presumidos como dinheiro. Não apurar falta, sobra ou diferença sobre o saldo parcial.' : null;
  String get digest => sha256.convert(utf8.encode((historyFacts.map((f) => f.fingerprint).toList()..sort()).join('|'))).toString();

  factory CashSummary.authoritative(CashSummary local, Map<String,dynamic> values) {
    int value(String key) { final n=values[key]; if(n is! int || n.abs()>9007199254740991)throw const FormatException('Total autoritativo inválido.'); return n; }
    int? optional(String key) => values[key]==null?null:value(key);
    final s=CashSummary._(true), methods=Map<String,dynamic>.from(values['sales'] as Map);
    for(final method in s.sales.keys.toList()) { final n=methods[method]; if(n is! int||n<0)throw const FormatException('Meio autoritativo inválido.');s.sales[method]=n; }
    for(final entry in {'debtByMethod':s.debtByMethod,'manualInByMethod':s.manualInByMethod,'manualOutByMethod':s.manualOutByMethod}.entries){
      final source=Map<String,dynamic>.from(values[entry.key] as Map);
      for(final method in entry.value.keys.toList()){final n=source[method];if(n is! int||n<0||n>9007199254740991)throw const FormatException('Subtotal por meio inválido.');entry.value[method]=n;}
    }
    s.totalSales=value('totalSales');s.debtReceived=value('debtReceived');s.cashSales=value('cashSales');s.cashDebt=value('cashDebt');
    s.otherCashIn=value('otherCashIn');s.cashOut=value('cashOut');s.unclassifiedMovements=value('unclassifiedMovements');s.openingCents=optional('openingCents');
    s.physicalComplete=values['netCash']!=null;
    bool known(String key){final v=values[key];if(v!=null&&v is! bool)throw const FormatException('Completude inválida.');return v as bool? ?? s.physicalComplete;}
    s.cashSalesComplete=known('cashSalesComplete');s.cashDebtComplete=known('cashDebtComplete');s.otherCashInComplete=known('otherCashInComplete');s.cashOutComplete=known('cashOutComplete');
    if(s.sales.values.fold<int>(0,(a,b)=>checkedCashAdd(a,b))!=s.totalSales||s.debtByMethod.values.fold<int>(0,checkedCashAdd)!=s.debtReceived||s.netCash!=optional('netCash')||s.expectedCash!=optional('expectedCash'))throw const FormatException('Referência monetária inconsistente.');
    s.facts.addAll(local.facts);s.historyFacts.addAll(local.historyFacts);s.warnings.addAll(local.warnings);s.saleCount=local.saleCount;
    return s;
  }

  factory CashSummary.project({required String project, required String storeId,
    required CashPeriod period, required Iterable<CashFact> records,
    bool allPages = true, CashOpening? opening}) {
    final s = CashSummary._(allPages);
    final seen = <String, String>{};
    if (opening != null) {
      if (opening.storeId != storeId || opening.dayKey != period.key || !period.singleDay ||
          opening.cents < 0 || opening.cents > 9007199254740991) {
        throw const FormatException('Saldo inicial de outro escopo ou inválido.');
      }
      s.openingCents = opening.cents;
    }
    void invalid(String reason) { s.complete = false; s.excluded++; s.warnings.add(reason); }
    for (final f in records) {
      if (f.storeId != storeId || f.data['storeId'] != null && f.data['storeId'] != storeId) {
        invalid('Registro incompatível com a loja; total não consolidado.'); continue;
      }
      if (f.date == null) { invalid('Há registro sem data utilizável.'); continue; }
      if (!period.contains(f.date!)) continue;
      if (seen.containsKey(f.key)) {
        if (seen[f.key] != f.fingerprint) invalid('Registro alterado durante a consulta. Atualize para conferir.');
        continue;
      }
      seen[f.key] = f.fingerprint;
      s.historyFacts.add(f);
      if (f.recordedAt != null && !f.recordedAt!.isBefore(period.end)) {
        s.warnings.add('Há movimentos registrados ou sincronizados após o período comercial.');
      }
      if (f.pending || f.data['status'] != null && f.data['status'] != 'confirmed' ||
          f.data['state'] != null && f.data['state'] != 'confirmed') {
        invalid('Há operação não confirmada ou estado não reconhecido no recorte.'); continue;
      }
      if (f.collection == 'sales') {
        final amount = cashCents(f.data['totalAmount']);
        final method = f.data['paymentMethod'];
        final deferred = ['Fiado', 'A prazo', 'Parcelado', 'Crediário'].contains(method);
        if (amount == null || f.data['totalCents'] != null && f.data['totalCents'] != amount ||
            !deferred && f.data['isPaid'] != true) { invalid('Venda com valores ou confirmação incompletos.'); continue; }
        var parts = <SalePaymentAllocation>[];
        try {
          if (method == splitPaymentMethod) {
            parts = validateSplitPayments((f.data['payments'] as List).map((p) => SalePaymentAllocation.fromJson(Map<String,dynamic>.from(p as Map))).toList(), amount);
          } else if (f.data['payments'] != null) {
            throw const FormatException('Distribuição incompatível com a modalidade.');
          } else {
            parts = [SalePaymentAllocation(deferred ? 'Fiado' : instantPaymentMethods.contains(method) ? method as String : 'Não classificado', amount)];
          }
        } catch (_) { invalid('Distribuição de pagamento inválida; não somada.'); continue; }
        s.totalSales = checkedCashAdd(s.totalSales, amount); s.saleCount++;
        for (final p in parts) {
          s.sales[p.method] = checkedCashAdd(s.sales[p.method] ?? 0, p.amountCents);
          if (p.method == 'Dinheiro') s.cashSales = checkedCashAdd(s.cashSales, p.amountCents);
          if (p.method == 'Não classificado') {s.physicalComplete = false;s.cashSalesComplete=false;}
        }
      } else if (f.collection == 'cash_flow') {
        final amount = cashCents(f.data['amount']), type = f.data['type'];
        if (amount == null || !['Entrada','Saída'].contains(type)) { invalid('Movimentação sem valor ou tipo válido.'); continue; }
        final debt = cashDebtConfirmed(f, project);
        if (f.id.startsWith('debt-payment-v1-') && !debt) {
          invalid('Recebimento sem comprovante financeiro compatível; total não consolidado.'); continue;
        }
        if (debt) s.debtReceived = checkedCashAdd(s.debtReceived, amount);
        final provenMethod=f.provenCashMethod??cashProvenMethod(f,project);
        final grouped=debt?s.debtByMethod:type=='Entrada'?s.manualInByMethod:s.manualOutByMethod;
        final methodKey=provenMethod??'Não classificado';
        grouped[methodKey]=checkedCashAdd(grouped[methodKey]??0,amount);
        if (provenMethod == null) {
          s.unclassifiedMovements = checkedCashAdd(s.unclassifiedMovements, amount);
          s.physicalComplete = false;
          if(debt){s.cashDebtComplete=false;}else if(type=='Entrada'){s.otherCashInComplete=false;}else{s.cashOutComplete=false;}
        } else if (provenMethod == 'Dinheiro') {
          if (opening?.includedMovementId == f.id) {
            if (type != 'Entrada' || amount != opening!.cents) { invalid('Vínculo do saldo inicial incompatível.'); continue; }
          } else if (type == 'Saída') { s.cashOut = checkedCashAdd(s.cashOut, amount); }
          else if (debt) { s.cashDebt = checkedCashAdd(s.cashDebt, amount); }
          else { s.otherCashIn = checkedCashAdd(s.otherCashIn, amount); }
        } else if (!instantPaymentMethods.contains(provenMethod)) {
          invalid('Classificação monetária não reconhecida.');
        }
      } else { invalid('Fonte financeira desconhecida.'); continue; }
      s.facts.add(f);
    }
    if (opening?.includedMovementId != null && !s.facts.any((f) => f.collection == 'cash_flow' && f.id == opening!.includedMovementId &&
        (f.provenCashMethod??cashProvenMethod(f,project)) == 'Dinheiro' && f.data['type'] == 'Entrada' && cashCents(f.data['amount']) == opening.cents)) {
      s.openingCents = null; invalid('Movimentação vinculada ao saldo inicial não comprovada.');
    }
    s.facts.sort((a,b) => b.date!.compareTo(a.date!));
    s.historyFacts.sort((a,b) => b.date!.compareTo(a.date!));
    return s;
  }
}

class CashCountPreview {
  final int counted;
  final int? expected;
  CashCountPreview(this.counted, this.expected) {
    if (counted < 0 || counted > 9007199254740991) throw const FormatException('Contagem inválida.');
  }
  int? get difference => expected == null ? null : counted - expected!;
  String get description => difference == null ? 'Diferença indeterminada: saldo esperado desconhecido.'
      : difference == 0 ? 'Conferência exata' : difference! > 0 ? 'Sobra de ${paymentMoney(difference!)}' : 'Falta de ${paymentMoney(-difference!)}';
}
