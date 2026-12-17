import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/services/protected_web_operations.dart';
import 'package:store_connect/services/sale_mutation_command.dart';
import 'pilot_web_transport_test.dart' show Harness, pilotScope;
import 'protected_completion_routes_test.dart' show draft;

void main() {
  final storeId = pilotScope['storeId']!;

  ProtectedWebOperations ops(Harness h) =>
      ProtectedWebOperations(open: (_) async => h.open());

  Future<Map<String,dynamic>?> consult(
      Harness h, {bool lookup = false}) =>
      ops(h).cashConsult(storeId,
          expectedScope: pilotScope,
          isCurrent: () => true,
          lookup: lookup);

  Future<void> pendingCash(Harness h) async {
    h.effect = (name,e) async {
      if (name == 'pilotCashV1') {
        throw TimeoutException('synthetic lost response');
      }
      return {
        'status':'not-recorded',
        'requestId':e['command']['requestId'],
      };
    };

    await expectLater(
      ops(h).run(storeId,'cash',
          fields:draft('cash'),isCurrent:()=>true),
      throwsA(isA<TimeoutException>()),
    );
  }

  test('protected store without pending cash', () async {
    final h = Harness();
    expect(await consult(h), {'pending':null});
    expect(h.calls,isEmpty);
    expect(await h.open().writer.pending(),isNull);
  });

  test('legacy route remains available', () async {
    final h = Harness()..root={};
    expect(await consult(h),isNull);
    expect(h.calls,isEmpty);
    expect(h.store.values,isEmpty);
  });

  test('inspection preserves original pending bytes', () async {
    final h = Harness();
    await pendingCash(h);
    final before = {...h.store.values};
    final count = h.calls.length;
    final result = await consult(h);
    expect(result!['pending']['status'],'unknown');
    expect(result['pending']['localTerminal'],false);
    expect(h.calls.length,count);
    expect(h.store.values,before);
  });

  test('not-recorded never resends or releases original', () async {
    final h = Harness();
    await pendingCash(h);
    final before = saleJson(
        (await h.open().writer.pending())!['envelope']);
    final result = await consult(h,lookup:true);
    expect(result!['pending']['status'],'not-recorded');
    expect(result['pending']['localTerminal'],false);
    expect(h.calls.last['name'],'getPilotCashResultV1');
    expect(h.calls.where((c)=>c['name']=='pilotCashV1'),
        hasLength(1));
    final saved = (await h.open().writer.pending())!;
    expect(saved['status'],'unknown');
    expect(saleJson(saved['envelope']),before);
  });

  for (final status in ['confirmed','rejected']) {
    test('$status remains pending until explicit acknowledgement',
        () async {
      final h = Harness();
      await pendingCash(h);
      h.effect = (name,e) async {
        expect(name,'getPilotCashResultV1');
        return {
          'status':status,
          'requestId':e['command']['requestId'],
        };
      };
      final result = await consult(h,lookup:true);
      expect(result!['pending']['status'],status);
      expect(result['pending']['localTerminal'],true);
      expect((await h.open().writer.pending())!['status'],status);
      expect(h.calls.where((c)=>c['name']=='pilotCashV1'),
          hasLength(1));
      expect(await ops(h).acknowledge(storeId,'cash',
          isCurrent:()=>true),true);
      expect(await h.open().writer.pending(),isNull);
    });
  }

  test('foreign commercial operation is preserved', () async {
    final h = Harness();
    await h.open().submit('instant',{
      'schemaVersion':2,
      'origin':'online',
      'saleKind':'instant',
      'items':[{
        'productId':'simple',
        'quantity':1,
        'expectedUnitPriceCents':1000,
      }],
      'expectedTotalCents':1000,
      'paymentMethod':'PIX',
      'notes':'',
      'customerId':null,
    },acknowledgeConfirmed:false);

    final before = {...h.store.values};
    final count = h.calls.length;
    await expectLater(consult(h),throwsStateError);
    await expectLater(consult(h,lookup:true),throwsStateError);
    expect(h.store.values,before);
    expect(h.calls.length,count);
  });

  test('wrong session and scope fail before transport', () async {
    final h = Harness();

    await expectLater(
      ops(h).cashConsult(storeId,
        expectedScope:pilotScope,
        isCurrent:()=>false,lookup:false),
      throwsStateError);

    await expectLater(
      ops(h).cashConsult(storeId,
        expectedScope:{...pilotScope,'uid':'foreign'},
        isCurrent:()=>true,lookup:true),
      throwsStateError);

    expect(h.calls,isEmpty);
    expect(h.store.values,isEmpty);
  });
}