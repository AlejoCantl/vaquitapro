import '../entities/models.dart';
import 'currency_formatter.dart';

/// Single Responsibility Principle (S):
/// Formats a WhatsApp-ready settlement summary for a group.
class ShareSummaryFormatter {
  const ShareSummaryFormatter(this._currencyFormatter);

  final CurrencyFormatter _currencyFormatter;

  String formatWhatsAppSummary(GroupSummary summary) {
    final c = summary.group.currency;
    final buf = StringBuffer()
      ..writeln('Resumen VaquitaPro — ${summary.group.name}')
      ..writeln('Total gastado: ${_currencyFormatter.format(summary.totalSpentMinor, c)}')
      ..writeln('Gastos registrados: ${summary.group.expenses.length}')
      ..writeln('');

    if (summary.transfers.isEmpty) {
      buf.writeln('Todo está saldado. No hay deudas pendientes.');
    } else {
      buf.writeln('Pagos mínimos para quedar a paz y salvo:');
      for (final t in summary.transfers) {
        final amt = _currencyFormatter.format(t.amountMinor, c);
        buf.writeln('• ${t.fromMember.name} → ${t.toMember.name}: $amt');
      }
    }

    return buf.toString().trim();
  }
}
