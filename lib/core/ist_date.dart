class IstDate {
  IstDate._();

  static const Duration _istOffset = Duration(hours: 5, minutes: 30);

  static const List<String> _monthsShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const List<String> _monthsFull = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> _weekdaysShort = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static DateTime? parseToIst(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) return null;
    return parsed.toUtc().add(_istOffset);
  }

  static DateTime nowIst() => DateTime.now().toUtc().add(_istOffset);

  static String formatTodayHeader() {
    final d = nowIst();
    return '${d.day} ${_monthsShort[d.month - 1]} ${d.year}';
  }

  static String formatDateTime(String? raw) {
    final d = parseToIst(raw);
    if (d == null) return '—';
    final hour12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final min = d.minute.toString().padLeft(2, '0');
    final ampm = d.hour >= 12 ? 'pm' : 'am';
    return '${d.day} ${_monthsShort[d.month - 1]}, $hour12:$min $ampm';
  }

  static String toDateKey(String? raw) {
    final d = parseToIst(raw);
    if (d == null) return '';
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  static String toDateKeyFromDate(DateTime istDate) {
    return '${istDate.year.toString().padLeft(4, '0')}-'
        '${istDate.month.toString().padLeft(2, '0')}-'
        '${istDate.day.toString().padLeft(2, '0')}';
  }

  static String toMonthKey(String? raw) {
    final k = toDateKey(raw);
    return k.length >= 7 ? k.substring(0, 7) : '';
  }

  static String shortDayLabel(String dayKey) {
    final d = DateTime.tryParse(dayKey);
    if (d == null) return dayKey;
    return '${d.day} ${_monthsShort[d.month - 1]}';
  }

  static String fullDayLabel(String dayKey) {
    final d = DateTime.tryParse(dayKey);
    if (d == null) return dayKey;
    final wd = _weekdaysShort[d.weekday - 1];
    return '$wd, ${d.day} ${_monthsShort[d.month - 1]}';
  }

  static String shortMonthLabel(String monthKey) {
    final d = DateTime.tryParse('$monthKey-15');
    if (d == null) return monthKey;
    return _monthsShort[d.month - 1];
  }

  static String fullMonthLabel(String monthKey) {
    final d = DateTime.tryParse('$monthKey-15');
    if (d == null) return monthKey;
    return '${_monthsFull[d.month - 1]} ${d.year}';
  }

  static String formatRupees(double amount) => '₹${amount.round()}';
}
