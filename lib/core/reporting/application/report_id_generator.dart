/// Generates collision-safe traceable report IDs: `SM-REP-YYYYMMDD-NNNN`.
class ReportIdGenerator {
  ReportIdGenerator._();

  static String format(DateTime now, int sequenceNumber) {
    final d = now.toUtc();
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    final seq = (sequenceNumber < 1 ? 1 : sequenceNumber).toString().padLeft(
      4,
      '0',
    );
    return 'SM-REP-$y$m$day-$seq';
  }

  /// Parses the next sequence integer stored in `app_preferences['report_sequence']`.
  static int nextSequence(Map<String, String> preferences) {
    final current = int.tryParse(preferences['report_sequence'] ?? '0') ?? 0;
    return current + 1;
  }
}
