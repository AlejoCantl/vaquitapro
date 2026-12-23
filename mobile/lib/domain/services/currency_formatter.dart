import '../entities/models.dart';

/// Single Responsibility Principle (S):
/// Handles formatting and parsing of monetary amounts in integer minor units.
class CurrencyFormatter {
  const CurrencyFormatter();

  String format(int amountMinor, CurrencyCode currency, {bool includeCode = true}) {
    final isNegative = amountMinor < 0;
    final absVal = amountMinor.abs();
    final sign = isNegative ? '-' : '';

    String formattedNumber;
    if (currency.decimalDigits == 0) {
      formattedNumber = _addThousandsSeparators(absVal.toString());
    } else {
      final whole = absVal ~/ currency.minorFactor;
      final frac = absVal % currency.minorFactor;
      final fracStr = frac.toString().padLeft(currency.decimalDigits, '0');
      formattedNumber = '${_addThousandsSeparators(whole.toString())}.$fracStr';
    }

    final suffix = includeCode ? ' ${currency.code}' : '';
    return '$sign${currency.symbol}$formattedNumber$suffix';
  }

  int parseToMinor(String rawInput, CurrencyCode currency) {
    final cleaned = rawInput.trim().replaceAll(' ', '');
    if (cleaned.isEmpty) return 0;

    if (currency.decimalDigits == 0) {
      final digitsOnly = cleaned.replaceAll(RegExp(r'[^0-9]'), '');
      return int.tryParse(digitsOnly) ?? 0;
    }

    final normalized = cleaned.replaceAll(',', '.');
    final parsed = double.tryParse(normalized);
    if (parsed == null) return 0;
    return (parsed * currency.minorFactor).round();
  }

  String _addThousandsSeparators(String digits) {
    final buf = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final posFromRight = digits.length - i;
      buf.write(digits[i]);
      if (posFromRight > 1 && posFromRight % 3 == 1) {
        buf.write('.');
      }
    }
    return buf.toString();
  }
}
