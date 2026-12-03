import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../data/local/sale_mutation_store_factory.dart';
import '../data/local/sale_mutation_store.dart';
import '../providers/cart_provider.dart';
import 'web_split_checkout.dart';
import 'sale_mutation_command.dart';
import 'hml_pilot_checkout.dart' show pilotItems, pilotCents;
import 'pharmacy_pending_guard.dart';
import '../firebase/app_environment.dart';

String webSplitCartHash(CartProvider cart, String notes) => saleHash({
  'items': pilotItems(cart.items.values)
    ..sort(
      (a, b) => (a['productId'] as String).compareTo(b['productId'] as String),
    ),
  'totalCents': pilotCents(cart.totalAmount),
  'notes': notes.trim(),
  'customerId': cart.selectedCustomer?.id,
});

Future<WebSplitCheckout?> openWebSplitCheckout(String storeId) async {
  // Same published split checkout, available by authorized HML scope instead of a store ID.
  if (!kIsWeb) { return null; }
  final project = Firebase.app().options.projectId,
      uid = FirebaseAuth.instance.currentUser?.uid;
  AppConfiguration.environment.validateIdentity(projectId:project, appId:Firebase.app().options.appId, web:true);
  if (project != AppConfiguration.environment.projectId || uid == null)
    { throw StateError('Sessão HML autenticada necessária.'); }
  final scope = {'projectId': project, 'storeId': storeId, 'uid': uid};
  Future<Map<String, dynamic>> current() async => {
    'projectId': Firebase.app().options.projectId,
    'storeId': storeId,
    'uid': FirebaseAuth.instance.currentUser?.uid,
  };
  final db = FirebaseFirestore.instance,
      storage = await openSaleMutationStore();
  try {
    final atomic = requireAtomicSaleMutationStore(storage);
    Future<void> gate() async {
      if (saleJson(await current()) != saleJson(scope))
        { throw StateError('Sessão alterada.'); }
      final u = await db
          .collection('users')
          .doc(uid)
          .get(const GetOptions(source: Source.server));
      final s = await db
          .collection('stores')
          .doc(storeId)
          .get(const GetOptions(source: Source.server));
      final data = u.data(), shop = s.data();
      if (data == null ||
          shop == null ||
          data['storeId'] != storeId ||
          ![
            'admin',
            'gerente',
            'operador',
            'caixa',
            'vendedor',
          ].contains('${data['role'] ?? ''}'.trim().toLowerCase()) ||
          '${data['accessStatus'] ?? ''}'.trim().toLowerCase() == 'revoked' ||
          ![
            'active',
            'trial',
            'overdue',
          ].contains(shop['subscriptionStatus']) ||
          shop.containsKey('pilotSimpleWriterContract'))
        { throw StateError('Pagamento dividido indisponível para este contexto.'); }
      // Admission epoch/flags are not client-writable/readable capabilities.
      // The existing endpoint rechecks the real admission in its write transaction.
    }

    final service = WebSplitCheckout(
      store: atomic,
      scope: scope,
      currentScope: current,
      gate: gate,
      noOldPending: () =>
          inspectPharmacyBrowserQueues(scope, borrowedSales: storage),
      call: (name, command) async {
        if (![
          'syncSplitPaymentSaleV1',
          'getSplitPaymentSaleResultV1',
        ].contains(name))
          { throw StateError('Endpoint inválido.'); }
        final r = await FirebaseFunctions.instanceFor(
          region: 'us-central1',
        ).httpsCallable(name).call<Map<String, dynamic>>(command);
        return Map<String, dynamic>.from(r.data);
      },
      querySingle: (command) async {
        final snap = await db
            .collection('stores')
            .doc(storeId)
            .collection('sales')
            .doc(command['saleId'])
            .get(const GetOptions(source: Source.server));
        if (!snap.exists)
          { return {'status': 'not-recorded', 'requestId': command['requestId']}; }
        final data = snap.data()!,
            items = command['items'] as List,
            rows = data['products'] as List?;
        if (data['localSaleId'] != command['saleId'] ||
            data['storeId'] != storeId ||
            data['notes'] != command['notes'] ||
            data['customerId'] != command['customerId'] ||
            data['paymentMethod'] != command['paymentMethod'] ||
            data['isPaid'] != true ||
            pilotCents(data['totalAmount'] as num) !=
                command['expectedTotalCents'] ||
            rows == null ||
            rows.length != items.length)
          { throw StateError(
            'Comprovante simples incompatível; preserve a intenção.',
          ); }
        for (final item in items) {
          final matches = rows
              .where((r) => r['productId'] == item['productId'])
              .toList();
          if (matches.length != 1 ||
              matches.single['quantity'] != item['quantity'] ||
              pilotCents(matches.single['price'] as num) !=
                  item['expectedUnitPriceCents'])
            { throw StateError('Itens do comprovante incompatíveis.'); }
        }
        return {
          'status': 'confirmed',
          'requestId': command['requestId'],
          'saleId': command['saleId'],
          'totalCents': command['expectedTotalCents'],
        };
      },
    );
    if (await service.pending() == null) await gate();
    return service;
  } catch (_) {
    await storage.close();
    rethrow;
  }
}
