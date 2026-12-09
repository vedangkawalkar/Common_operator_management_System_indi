import 'package:intl/intl.dart';

final _currencyNoDecimals = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);

final _currencyWithDecimals = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
);

final _shortDateFormat = DateFormat('dd MMM yyyy');
final _shortDateTimeFormat = DateFormat('dd MMM yyyy, hh:mm a');
final _monthLabelFormat = DateFormat('MMM yy');

String formatCurrency(double amount) {
  final rounded = amount.roundToDouble();
  if ((amount - rounded).abs() < 0.01) {
    return _currencyNoDecimals.format(rounded);
  }
  return _currencyWithDecimals.format(amount);
}

String formatCompactCurrency(double amount) {
  if (amount.abs() >= 100000) {
    return '₹${(amount / 100000).toStringAsFixed(1)}L';
  }
  if (amount.abs() >= 1000) {
    final k = amount / 1000;
    final text = k == k.roundToDouble()
        ? k.toStringAsFixed(0)
        : k.toStringAsFixed(1);
    return '₹${text}k';
  }
  return formatCurrency(amount);
}

String formatDate(DateTime date) => _shortDateFormat.format(date);

String formatDateTime(DateTime date) => _shortDateTimeFormat.format(date);

String formatMonthLabel(DateTime month) => _monthLabelFormat.format(month);
