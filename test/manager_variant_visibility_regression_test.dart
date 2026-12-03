// Isolated widget regression. Synthetic SDK boundary; no remote calls or writes.
// ignore_for_file: depend_on_referenced_packages
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:store_connect/providers/user_role_provider.dart';
import 'package:store_connect/screens/management/manage_products_screen.dart';
import 'package:store_connect/widgets/variant_product_management_dialog.dart';
import 'pilot_web_checkout_test.dart' show DemoCore, SyntheticAuth;
import 'support/sales_characterization_firestore.dart';

class _ReadOnlyAuth extends SyntheticAuth {
  @override
  Stream<UserPlatform?> authStateChanges() => Stream.value(null);
}

class _ProductDatabase extends SalesCharacterizationFirestore {
  final queries = <String>[];
  @override
  CollectionReferencePlatform collection(String path) => _Products(this, path);
}

class _Products extends CollectionReferencePlatform {
  final _ProductDatabase database;
  final List<List<dynamic>> orders;
  _Products(this.database, String path, [this.orders = const []])
      : super(database, path);
  @override
  Map<String, dynamic> get parameters => {
    'where': <List<dynamic>>[], 'orderBy': orders,
  };
  @override
  DocumentReferencePlatform doc([String? id]) => database.doc('$path/$id');
  @override
  QueryPlatform orderBy(Iterable<List<dynamic>> orders) =>
      _Products(database, path, orders.toList());
  @override
  Stream<QuerySnapshotPlatform> snapshots({
    bool includeMetadataChanges = false,
    required ListenSource listenSource,
  }) async* {
    database.queries.add(path);
    final rows = database.docs.entries.where((entry) =>
        entry.key.startsWith('$path/') &&
        entry.key.split('/').length == path.split('/').length + 1 &&
        orders.every((order) => entry.value.containsKey(
          order[0] is FieldPath
              ? (order[0] as FieldPath).components.join('.') : order[0])));
    yield QuerySnapshotPlatform(
      rows.map((row) => database.snapshot(row.key)).toList(), [],
      SnapshotMetadataPlatform(false, false),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _ProductDatabase database;
  setUpAll(() async {
    TestFirebaseCoreHostApi.setUp(DemoCore());
    await Firebase.initializeApp();
    FirebaseAuthPlatform.instance = _ReadOnlyAuth();
    database = _ProductDatabase();
    FirebaseFirestorePlatform.instance = database;
  });

  for (final store in ['synthetic-business', 'synthetic-trial']) {
    testWidgets('$store locates existing variants without a derived name field',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1400, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      database.docs.clear(); database.queries.clear(); database.commits.clear();
      final base = 'stores/$store';
      database.docs[base] = {
        'subscriptionType': store.endsWith('business') ? 'business' : 'free',
        'subscriptionStatus': store.endsWith('business') ? 'active' : 'trial',
      };
      database.docs['$base/products/shirt'] = {
        'name': 'Camiseta', 'productKind': 'variantParent',
        'variantSchemaVersion': 1, 'attributeDefinitions': [],
      };
      database.docs['$base/products/simple'] = {
        'name': 'Algodão', 'name_lowercase': 'algodão',
        'quantidade': 8, 'price': 10,
      };
      database.docs['$base/products/legacy'] = {'name': 'Zinco'};
      database.docs['$base/products/archived'] = {
        'name': 'Camiseta arquivada', 'isArchived': true,
      };
      database.docs['stores/other/products/private'] = {'name': 'Outra loja'};
      final before = cloneSalesValue(database.docs);

      await tester.pumpWidget(ChangeNotifierProvider(
        create: (_) => UserRoleProvider(),
        child: MaterialApp(home: ManageProductsScreen(storeId: store)),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Camiseta'), findsOneWidget);
      expect(find.text('Zinco'), findsOneWidget);
      expect(find.text('Camiseta arquivada'), findsNothing);
      expect(find.text('Outra loja'), findsNothing);
      expect(tester.getTopLeft(find.text('Algodão')).dy,
          lessThan(tester.getTopLeft(find.text('Camiseta')).dy));
      expect(tester.getTopLeft(find.text('Camiseta')).dy,
          lessThan(tester.getTopLeft(find.text('Zinco')).dy));

      await tester.enterText(find.byType(TextField).first, '  CAMISETA  ');
      await tester.pumpAndSettle();
      expect(find.text('Camiseta'), findsOneWidget);
      expect(find.text('Algodão'), findsNothing);
      expect(find.text('Nenhum produto encontrado.'), findsNothing);
      await tester.tap(find.byTooltip('Editar'));
      await tester.pumpAndSettle();
      final dialog = tester.widget<VariantProductManagementDialog>(
          find.byType(VariantProductManagementDialog));
      expect(dialog.storeId, store); expect(dialog.productId, 'shirt');
      expect(database.queries, everyElement('$base/products'));
      expect(database.commits, isEmpty);
      expect(database.docs, before);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  }
}
