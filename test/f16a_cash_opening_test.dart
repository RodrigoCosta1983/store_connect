import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/services/cash_management.dart';
import 'package:store_connect/services/cash_management_pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final day=CashPeriod(DateTime(2026,12,18),DateTime(2026,12,18));
  CashSummary local()=>CashSummary.project(project:'store-connect-hml',storeId:'store',period:day,records:[]);
  Map<String,dynamic> reference({int? opening=0,int? net=1200,int? expected=1200})=> {
    'sales':{'Dinheiro':1200,'PIX':0,'Cartão de crédito':0,'Cartão de débito':3400,'Fiado':0,'Não classificado':0},
    'debtByMethod':{'Dinheiro':0,'PIX':0,'Cartão de crédito':0,'Cartão de débito':0,'Não classificado':0},
    'manualInByMethod':{'Dinheiro':0,'PIX':0,'Cartão de crédito':0,'Cartão de débito':0,'Não classificado':0},
    'manualOutByMethod':{'Dinheiro':0,'PIX':0,'Cartão de crédito':0,'Cartão de débito':0,'Não classificado':0},
    'totalSales':4600,'debtReceived':0,'cashSales':1200,'cashDebt':0,'otherCashIn':0,'cashOut':0,
    'unclassifiedMovements':0,'openingCents':opening,'netCash':net,'expectedCash':expected,
  };
  test('resumo e conferência usam a referência autoritativa sem declaração',() {
    final s=CashSummary.authoritative(local(),reference());
    expect(s.openingCents,0);expect(s.expectedCash,1200);
    expect(CashCountPreview(1200,s.expectedCash).difference,0);
    expect(s.sales['Cartão de débito'],3400);
    expect(s.sales['PIX'],0);
  });
  test('declaração preservada e referência incompleta permanece desconhecida',() {
    final declared=CashSummary.authoritative(local(),reference(opening:5000,expected:6200));
    expect(declared.expectedCash,6200);
    final incomplete=CashSummary.authoritative(local(),reference(opening:null,net:null,expected:null));
    expect(incomplete.expectedCash,isNull);
    expect(CashCountPreview(1200,incomplete.expectedCash).difference,isNull);
    expect(()=>CashSummary.authoritative(local(),reference(expected:0)),throwsFormatException);
  });
  test('PDF aceita a mesma referência do resumo',()async {
    final s=CashSummary.authoritative(local(),reference());
    final bytes=await cashManagementPdf(summary:s,period:day,storeName:'Loja Modelo');
    expect(String.fromCharCodes(bytes.take(4)),'%PDF');
    expect(s.expectedCash,1200);
  });
}
