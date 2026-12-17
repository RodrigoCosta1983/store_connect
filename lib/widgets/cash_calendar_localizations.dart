import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

// F15 calendar scope only. Reuses the already locked intl dependency; does not
// change the app locale, date queries, time zone or financial date contracts.
Widget cashCalendarPtBr(BuildContext context, Widget? child) =>
    Localizations.override(
      context: context,
      locale: const Locale('pt', 'BR'),
      delegates: const [_CashCalendarDelegate()],
      child: child ?? const SizedBox.shrink(),
    );

class _CashCalendarDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _CashCalendarDelegate();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'pt';
  @override
  Future<MaterialLocalizations> load(Locale locale) async {
    await initializeDateFormatting('pt_BR');
    return const _CashCalendarPortuguese();
  }
  @override
  bool shouldReload(_CashCalendarDelegate old) => false;
}

class _CashCalendarPortuguese extends DefaultMaterialLocalizations {
  const _CashCalendarPortuguese();
  String _format(DateTime value, String pattern) =>
      DateFormat(pattern, 'pt_BR').format(value);
  @override
  String formatCompactDate(DateTime date) => _format(date, 'dd/MM/yyyy');
  @override
  String formatShortDate(DateTime date) => formatCompactDate(date);
  @override
  String formatMediumDate(DateTime date) => _format(date, 'EEE, d MMM');
  @override
  String formatFullDate(DateTime date) => _format(date, "EEEE, d 'de' MMMM 'de' y");
  @override
  String formatMonthYear(DateTime date) => _format(date, 'MMMM yyyy');
  @override
  String formatShortMonthDay(DateTime date) => _format(date, 'd MMM');
  @override
  List<String> get narrowWeekdays => DateFormat('', 'pt_BR').dateSymbols.NARROWWEEKDAYS;
  @override
  DateTime? parseCompactDate(String? inputString) {
    if (inputString == null || !RegExp(r'^\d{2}/\d{2}/\d{4}$').hasMatch(inputString) ||
        int.parse(inputString.substring(6)) < 1) return null;
    try { return DateFormat('dd/MM/yyyy', 'pt_BR').parseStrict(inputString); }
    on FormatException { return null; }
  }
  @override
  String get dateHelpText => 'dd/mm/aaaa';
  @override
  String get selectYearSemanticsLabel => 'Selecionar ano';
  @override
  String get unspecifiedDate => 'Data';
  @override
  String get unspecifiedDateRange => 'Período';
  @override
  String get dateInputLabel => 'Inserir data';
  @override
  String get dateRangeStartLabel => 'Data inicial';
  @override
  String get dateRangeEndLabel => 'Data final';
  @override
  String dateRangeStartDateSemanticLabel(String date) => 'Data inicial $date';
  @override
  String dateRangeEndDateSemanticLabel(String date) => 'Data final $date';
  @override
  String get invalidDateFormatLabel => 'Formato inválido.';
  @override
  String get invalidDateRangeLabel => 'Período inválido.';
  @override
  String get dateOutOfRangeLabel => 'Data fora do intervalo permitido.';
  @override
  String get saveButtonLabel => 'Salvar';
  @override
  String get datePickerHelpText => 'Selecionar data';
  @override
  String get dateRangePickerHelpText => 'Selecionar período';
  @override
  String get calendarModeButtonLabel => 'Alternar para calendário';
  @override
  String get inputDateModeButtonLabel => 'Digitar data';
  @override
  String get cancelButtonLabel => 'Cancelar';
  @override
  String get closeButtonLabel => 'Fechar';
  @override
  String get currentDateLabel => 'Hoje';
  @override
  String get selectedDateLabel => 'Selecionada';
  @override
  String get nextMonthTooltip => 'Próximo mês';
  @override
  String get previousMonthTooltip => 'Mês anterior';
  @override
  String get backButtonTooltip => 'Voltar';
  @override
  String get closeButtonTooltip => 'Fechar';
  @override
  String get modalBarrierDismissLabel => 'Fechar';
  @override
  String get keyboardKeyEscape => 'Esc';
}
