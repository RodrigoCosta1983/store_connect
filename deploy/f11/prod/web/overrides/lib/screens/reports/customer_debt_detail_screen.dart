// lib/screens/reports/customer_debt_detail_screen.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:store_connect/models/sale_order_model.dart';
import 'package:store_connect/widgets/order_item_widget.dart';
import 'package:provider/provider.dart';
import 'package:store_connect/providers/sales_provider.dart';
import 'package:store_connect/services/debt_payment_error_message.dart';


class CustomerDebtDetailScreen extends StatefulWidget {
  final String storeId;
  final String customerId;
  final String customerName;

  const CustomerDebtDetailScreen({
    super.key,
    required this.storeId,
    required this.customerId,
    required this.customerName,
  });

  @override
  State<CustomerDebtDetailScreen> createState() => _CustomerDebtDetailScreenState();
}

class _CustomerDebtDetailScreenState extends State<CustomerDebtDetailScreen> {
  List<QueryDocumentSnapshot> _salesDocs = [];
  bool _isLoading = false;

  // Calcula a dívida total somando o que falta pagar em cada nota
  double get _totalDebt {
    double total = 0.0;

    for (var doc in _salesDocs) {
      final data = doc.data() as Map<String, dynamic>;

      final installments =
      data['installments'] as List<dynamic>?;

      // ------------------------------------------------------------
      // VENDA NOVA PARCELADA
      // ------------------------------------------------------------
      if (installments != null && installments.isNotEmpty) {
        for (final installment in installments) {
          final installmentData =
          installment as Map<String, dynamic>;

          final amount =
          (installmentData['amount'] as num? ?? 0).toDouble();

          final paidAmount =
          (installmentData['paidAmount'] as num? ?? 0).toDouble();

          final remaining = amount - paidAmount;

          if (remaining > 0) {
            total += remaining;
          }
        }

        continue;
      }

      // ------------------------------------------------------------
      // VENDA ANTIGA
      // ------------------------------------------------------------
      final amount =
      (data['totalAmount'] as num? ?? 0).toDouble();

      final paid =
          ((data['paidAmount'] ?? data['totalPaidAmount']) as num?)?.toDouble() ?? 0.0;

      final remaining = amount - paid;

      if (remaining > 0) {
        total += remaining;
      }
    }

    return total;
  }

  // Abre a janela para o lojista digitar o valor do pagamento
  Future<void> _showPaymentDialog() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      await context.read<SalesProvider>().beginCustomerDebtPayment(widget.customerId,
        expectedStoreId: widget.storeId);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(debtPaymentErrorMessage(e))));
      return;
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
    if (!mounted) return;
    final controller = TextEditingController();

    final dialog = DialogRoute<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Receber Pagamento'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Dívida Total: R\$ ${_totalDebt.toStringAsFixed(2)}'),
            const SizedBox(height: 15),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Valor recebido (R\$)',
                border: OutlineInputBorder(),
                prefixText: 'R\$ ',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              if (_isLoading) return;
              final text = controller.text.replaceAll(',', '.');
              final amount = double.tryParse(text);
              if (amount != null && amount > 0) {
                Navigator.of(ctx).pop();
                _processCascadingPayment(amount);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Digite um valor válido.')),
                );
              }
            },
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    await Navigator.of(context).push(dialog);
    await dialog.completed;
    controller.dispose();
  }

  Future<void> _recoverPayment() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      await context.read<SalesProvider>().recoverCustomerDebtPayment(widget.customerId,
        expectedStoreId: widget.storeId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Recebimento confirmado.')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(debtPaymentErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Algoritmo de Pagamento em Cascata
  Future<void> _processCascadingPayment(double amountToPay) async {
    if (amountToPay <= 0 || _isLoading) return;

    setState(() => _isLoading = true);

    try {
      final salesProvider = Provider.of<SalesProvider>(
        context,
        listen: false,
      );

      await salesProvider.receiveCustomerDebtPayment(
        customerId: widget.customerId,
        customerName: widget.customerName,
        amountToPay: amountToPay,
        expectedStoreId: widget.storeId,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Pagamento de R\$ ${amountToPay.toStringAsFixed(2)} abatido com sucesso!',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              debtPaymentErrorMessage(e),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final salesQuery = FirebaseFirestore.instance
        .collection('stores')
        .doc(widget.storeId)
        .collection('sales')
        .where('customerId', isEqualTo: widget.customerId)
        .where('isPaid', isEqualTo: false)
        .orderBy('createdAt', descending: false);

    return Scaffold(
      appBar: AppBar(
        title: Text('Dívidas de ${widget.customerName}'),
        actions: [TextButton(
          onPressed: _isLoading ? null : _recoverPayment,
          child: const Text('Consultar recebimento'),
        )],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: SizedBox.expand(
            child: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : StreamBuilder<QuerySnapshot>(
        stream: salesQuery.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('Ocorreu um erro.'));
          }

          _salesDocs = snapshot.data?.docs ?? [];

          if (_salesDocs.isEmpty) {
            return const Center(
                child: Text('Este cliente não possui dívidas pendentes.'));
          }

          return Column(
            children: [
              // Banner de Resumo da Dívida
              Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                padding: const EdgeInsets.all(16),
                color: Colors.red.shade50,
                child: Column(
                  children: [
                    const Text('Total em Aberto', style: TextStyle(fontSize: 16)),
                    Text(
                      'R\$ ${_totalDebt.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.red.shade800,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 88),
                  itemCount: _salesDocs.length,
                  itemBuilder: (ctx, index) {
                    final order = SaleOrder.fromFirestore(_salesDocs[index]);
                    return OrderItemWidget(order: order, storeId: widget.storeId);
                  },
                ),
              ),
            ],
          );
        },
      ),
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [FloatingActionButton.extended(
        onPressed: () {
          // Quando o usuário clica, ele verifica se a lista já carregou
          if (_salesDocs.isNotEmpty) {
            _showPaymentDialog();
          }
        },
        icon: const Icon(Icons.payments_outlined),
        label: const Text('Abater Saldo'),
        backgroundColor: Colors.green.shade600,
        foregroundColor: Colors.white,
            )],
          ),
        ),
      ),
    );
  }
}
