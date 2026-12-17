import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/models/sale_order_model.dart';
import 'package:store_connect/widgets/post_sale_receipt_prompt.dart';

SaleOrder sample([String id = 'synthetic-confirmed']) => SaleOrder(
  id: id, storeId: 'synthetic-store', totalAmount: 100, products: [],
  createdAt: DateTime(2026, 11, 22), isPaid: true, paymentMethod: 'Dinheiro',
  notes: '', totalPaidAmount: 100, installmentCount: 1, installments: [],
);

void main() {
  Future<BuildContext> mount(WidgetTester tester) async {
    late BuildContext context;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) {
      context = c; return const Text('Checkout sintético');
    }))));
    return context;
  }
  testWidgets('pending and unknown do not offer or load a receipt', (t) async {
    final context = await mount(t); var reads = 0, prints = 0;
    final prompt = PostSaleReceiptPrompt(loadSavedSale: (_, __) async { reads++; return sample(); }, printReceipt: (_) async { prints++; });
    await prompt.offer(context, storeId: 'synthetic-store', saleId: 'synthetic-confirmed', serverConfirmed: false);
    await t.pumpAndSettle();
    expect(reads, 0); expect(prints, 0); expect(find.text('Venda concluída!'), findsNothing);
  });
  testWidgets('decline completes without reads or printing', (t) async {
    final context = await mount(t); var calls = 0;
    final prompt = PostSaleReceiptPrompt(loadSavedSale: (_, __) async { calls++; return sample(); }, printReceipt: (_) async { calls++; });
    final operation = prompt.offer(context, storeId: 'synthetic-store', saleId: 'synthetic-confirmed', serverConfirmed: true);
    await t.pumpAndSettle(); await t.tap(find.text('Não, finalizar')); await t.pumpAndSettle(); await operation;
    expect(calls, 0); expect(prompt.isOffering, false);
  });
  testWidgets('confirmed print uses the original ID once even with concurrent offers', (t) async {
    final context = await mount(t); final loaded = <String>[]; final printedIds = <String>[]; var prints = 0;
    final prompt = PostSaleReceiptPrompt(loadSavedSale: (_, id) async { loaded.add(id); return sample(); }, printReceipt: (sale) async { printedIds.add(sale.id); prints++; });
    final operation = prompt.offer(context, storeId: 'synthetic-store', saleId: 'synthetic-confirmed', serverConfirmed: true);
    await prompt.offer(context, storeId: 'synthetic-store', saleId: 'synthetic-confirmed', serverConfirmed: true);
    await t.pumpAndSettle(); await t.tap(find.text('Imprimir cupom')); await t.pumpAndSettle(); await operation;
    await prompt.offer(context, storeId: 'synthetic-store', saleId: 'synthetic-confirmed', serverConfirmed: true);
    expect(loaded, ['synthetic-confirmed']); expect(printedIds, ['synthetic-confirmed']); expect(prints, 1);
  });
  testWidgets('printing failure remains presentation-only and does not repeat', (t) async {
    final context = await mount(t); var reads = 0, prints = 0;
    final prompt = PostSaleReceiptPrompt(loadSavedSale: (_, __) async { reads++; return sample(); }, printReceipt: (_) async { prints++; throw StateError('synthetic-printer'); });
    final operation = prompt.offer(context, storeId: 'synthetic-store', saleId: 'synthetic-confirmed', serverConfirmed: true);
    await t.pumpAndSettle(); await t.tap(find.text('Imprimir cupom')); await t.pumpAndSettle(); await operation;
    expect(reads, 1); expect(prints, 1); expect(prompt.isOffering, false);
  });
  testWidgets('wrong sale identity refuses printing', (t) async {
    final context = await mount(t); var prints = 0;
    final prompt = PostSaleReceiptPrompt(loadSavedSale: (_, __) async => sample('synthetic-wrong'), printReceipt: (_) async { prints++; });
    final operation = prompt.offer(context, storeId: 'synthetic-store', saleId: 'synthetic-confirmed', serverConfirmed: true);
    await t.pumpAndSettle(); await t.tap(find.text('Imprimir cupom')); await t.pumpAndSettle(); await operation;
    expect(prints, 0);
  });
  testWidgets('stale checkout scope suppresses a new offer', (t) async {
    final context = await mount(t); var calls = 0;
    final prompt = PostSaleReceiptPrompt(loadSavedSale: (_, __) async { calls++; return sample(); }, printReceipt: (_) async { calls++; });
    await prompt.offer(context, storeId: 'synthetic-store', saleId: 'synthetic-confirmed', serverConfirmed: true, isCurrent: () => false);
    await t.pumpAndSettle(); expect(calls, 0); expect(find.text('Venda concluída!'), findsNothing);
  });
}
