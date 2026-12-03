import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/services/pharmacy_pending_guard.dart';
import 'package:store_connect/services/sale_mutation_command.dart';
import 'pilot_web_transport_test.dart' show MemoryIntents;

void main(){
  test('synthetic store A is independent of preserved store B pending operations',()async{
    final store=MemoryIntents();
    const a={'projectId':'demo-independent','storeId':'synthetic-A','uid':'synthetic-A-owner'};
    const b={'projectId':'demo-independent','storeId':'synthetic-B','uid':'synthetic-B-owner'};
    final record={'scope':b,'status':'unknown','command':{'requestId':'synthetic-pending'}};
    final raw=jsonEncode({...record,'integrity':saleHash(record)});
    store.values['synthetic-old-pending']=raw;
    await requireNoOldWebIntent(a,store,store);
    expect(store.values['synthetic-old-pending'],raw);
    await expectLater(requireNoOldWebIntent(b,store,store),throwsStateError);
    expect(store.values,{'synthetic-old-pending':raw});
  });
}
