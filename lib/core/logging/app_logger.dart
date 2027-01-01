import 'dart:collection';

enum LogSeverity { info, warning, error, critical }

class LogEntry {
  const LogEntry({
    required this.severity,
    required this.area,
    required this.message,
    required this.occurredAt,
    this.likelyCause,
    this.resolutionHint,
  });

  final LogSeverity severity;
  final String area;
  final String message;
  final DateTime occurredAt;
  final String? likelyCause;
  final String? resolutionHint;
}

typedef IncidentSink = Future<void> Function(LogEntry entry);

/// Structured application logger that redacts credentials, secrets, PINs,
/// passphrases, and raw sensitive fields before storage or diagnostic export.
class AppLogger {
  AppLogger({int maxMemoryEntries = 200}) : _maxEntries = maxMemoryEntries;

  final int _maxEntries;
  final Queue<LogEntry> _recent = Queue<LogEntry>();
  IncidentSink? _sink;

  static final List<RegExp> _redactionPatterns = [
    RegExp(
      r'(password|passphrase|pin|secret|token|api[_-]?key|keystore|authorization)\s*[:=]\s*[^\s,;]+',
      caseSensitive: false,
    ),
    RegExp(r'Bearer\s+[A-Za-z0-9\-._~+/]+=*', caseSensitive: false),
    // Mask long continuous digit strings (account/card numbers >= 8 digits)
    RegExp(r'\b\d{8,19}\b'),
  ];

  void attachIncidentSink(IncidentSink sink) {
    _sink = sink;
  }

  List<LogEntry> get recentEntries => List.unmodifiable(_recent);

  static String redact(String input) {
    var result = input;
    for (final pattern in _redactionPatterns) {
      result = result.replaceAllMapped(pattern, (match) {
        final full = match.group(0) ?? '';
        final sepIdx = full.indexOf(RegExp(r'[:=]'));
        if (sepIdx != -1) {
          return '${full.substring(0, sepIdx + 1)}[REDACTED]';
        }
        if (full.toLowerCase().startsWith('bearer ')) {
          return 'Bearer [REDACTED]';
        }
        return '[REDACTED_NUMBER]';
      });
    }
    return result;
  }

  void info(String area, String message) {
    _record(LogSeverity.info, area, message);
  }

  void warning(
    String area,
    String message, {
    String? likelyCause,
    String? resolutionHint,
  }) {
    _record(
      LogSeverity.warning,
      area,
      message,
      likelyCause: likelyCause,
      resolutionHint: resolutionHint,
    );
  }

  void error(
    String area,
    String message, {
    Object? cause,
    String? likelyCause,
    String? resolutionHint,
  }) {
    final full = cause == null ? message : '$message | cause: $cause';
    _record(
      LogSeverity.error,
      area,
      full,
      likelyCause: likelyCause,
      resolutionHint: resolutionHint,
    );
  }

  void critical(
    String area,
    String message, {
    Object? cause,
    String? likelyCause,
    String? resolutionHint,
  }) {
    final full = cause == null ? message : '$message | cause: $cause';
    _record(
      LogSeverity.critical,
      area,
      full,
      likelyCause: likelyCause,
      resolutionHint: resolutionHint,
    );
  }

  void _record(
    LogSeverity severity,
    String area,
    String message, {
    String? likelyCause,
    String? resolutionHint,
  }) {
    final entry = LogEntry(
      severity: severity,
      area: area,
      message: redact(message),
      occurredAt: DateTime.now().toUtc(),
      likelyCause: likelyCause == null ? null : redact(likelyCause),
      resolutionHint: resolutionHint == null ? null : redact(resolutionHint),
    );
    _recent.addLast(entry);
    while (_recent.length > _maxEntries) {
      _recent.removeFirst();
    }
    if (severity != LogSeverity.info && _sink != null) {
      _sink!(entry).ignore();
    }
  }
}
