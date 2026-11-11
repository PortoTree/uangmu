import 'package:intl/intl.dart';

class CurrencyFormatter {
  static final _idrFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static String format(double amount) {
    return _idrFormat.format(amount);
  }
}

