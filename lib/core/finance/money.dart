import 'package:equatable/equatable.dart';

import 'scaled_decimal.dart';

/// Authoritative currency metadata specification.
class CurrencySpec extends Equatable {
  const CurrencySpec({
    required this.code,
    required this.name,
    required this.symbol,
    required this.precision,
    this.isCommon = true,
  });

  final String code;
  final String name;
  final String symbol;
  final int precision;
  final bool isCommon;

  BigInt get minorUnitFactor => BigInt.from(10).pow(precision);

  @override
  List<Object?> get props => [code, precision];
}

/// Authoritative catalog including all Constitution-required currencies
/// plus major global ISO currencies. Extensible at runtime via DB rows.
class CurrencyCatalog {
  CurrencyCatalog._();

  static const List<CurrencySpec> defaultCurrencies = [
    CurrencySpec(code: 'INR', name: 'Indian Rupee', symbol: '₹', precision: 2),
    CurrencySpec(code: 'USD', name: 'US Dollar', symbol: r'$', precision: 2),
    CurrencySpec(code: 'EUR', name: 'Euro', symbol: '€', precision: 2),
    CurrencySpec(code: 'GBP', name: 'British Pound', symbol: '£', precision: 2),
    CurrencySpec(code: 'AED', name: 'UAE Dirham', symbol: 'AED ', precision: 2),
    CurrencySpec(
      code: 'SAR',
      name: 'Saudi Riyal',
      symbol: 'SAR ',
      precision: 2,
    ),
    CurrencySpec(
      code: 'SGD',
      name: 'Singapore Dollar',
      symbol: r'S$',
      precision: 2,
    ),
    CurrencySpec(
      code: 'AUD',
      name: 'Australian Dollar',
      symbol: r'A$',
      precision: 2,
    ),
    CurrencySpec(
      code: 'CAD',
      name: 'Canadian Dollar',
      symbol: r'C$',
      precision: 2,
    ),
    CurrencySpec(code: 'JPY', name: 'Japanese Yen', symbol: '¥', precision: 0),
    CurrencySpec(
      code: 'ZAR',
      name: 'South African Rand',
      symbol: 'R',
      precision: 2,
    ),
    CurrencySpec(
      code: 'MYR',
      name: 'Malaysian Ringgit',
      symbol: 'RM',
      precision: 2,
    ),
    CurrencySpec(
      code: 'BRL',
      name: 'Brazilian Real',
      symbol: r'R$',
      precision: 2,
    ),
    CurrencySpec(
      code: 'CHF',
      name: 'Swiss Franc',
      symbol: 'CHF ',
      precision: 2,
      isCommon: false,
    ),
    CurrencySpec(
      code: 'CNY',
      name: 'Chinese Yuan',
      symbol: '¥',
      precision: 2,
      isCommon: false,
    ),
    CurrencySpec(
      code: 'HKD',
      name: 'Hong Kong Dollar',
      symbol: r'HK$',
      precision: 2,
      isCommon: false,
    ),
    CurrencySpec(
      code: 'NZD',
      name: 'New Zealand Dollar',
      symbol: r'NZ$',
      precision: 2,
      isCommon: false,
    ),
    CurrencySpec(
      code: 'KWD',
      name: 'Kuwaiti Dinar',
      symbol: 'KWD ',
      precision: 3,
      isCommon: false,
    ),
    CurrencySpec(
      code: 'BHD',
      name: 'Bahraini Dinar',
      symbol: 'BHD ',
      precision: 3,
      isCommon: false,
    ),
    CurrencySpec(
      code: 'OMR',
      name: 'Omani Rial',
      symbol: 'OMR ',
      precision: 3,
      isCommon: false,
    ),
    CurrencySpec(
      code: 'QAR',
      name: 'Qatari Riyal',
      symbol: 'QAR ',
      precision: 2,
      isCommon: false,
    ),
    CurrencySpec(
      code: 'THB',
      name: 'Thai Baht',
      symbol: '฿',
      precision: 2,
      isCommon: false,
    ),
    CurrencySpec(
      code: 'PHP',
      name: 'Philippine Peso',
      symbol: '₱',
      precision: 2,
      isCommon: false,
    ),
    CurrencySpec(
      code: 'IDR',
      name: 'Indonesian Rupiah',
      symbol: 'Rp',
      precision: 0,
      isCommon: false,
    ),
    CurrencySpec(
      code: 'KRW',
      name: 'South Korean Won',
      symbol: '₩',
      precision: 0,
      isCommon: false,
    ),
    CurrencySpec(
      code: 'TRY',
      name: 'Turkish Lira',
      symbol: '₺',
      precision: 2,
      isCommon: false,
    ),
  ];

  static final Map<String, CurrencySpec> _byCode = {
    for (final c in defaultCurrencies) c.code: c,
  };

  static CurrencySpec lookup(String code) {
    final normalized = code.trim().toUpperCase();
    return _byCode[normalized] ??
        CurrencySpec(
          code: normalized,
          name: normalized,
          symbol: '$normalized ',
          precision: 2,
          isCommon: false,
        );
  }

  static int precisionOf(String code) => lookup(code).precision;
  static String symbolOf(String code) => lookup(code).symbol;
}

/// Thrown whenever code attempts to combine unlike currencies without conversion.
class CurrencyMismatchError extends StateError {
  CurrencyMismatchError(String a, String b)
    : super(
        'Cannot combine unlike currencies ($a and $b) without an explicit conversion rate.',
      );
}

/// Authoritative monetary value backed by exact [BigInt] minor units.
class Money extends Equatable implements Comparable<Money> {
  const Money._(this.minorUnits, this.currencyCode, this.precision);

  final BigInt minorUnits;
  final String currencyCode;
  final int precision;

  factory Money.fromMinor(
    BigInt minorUnits,
    String currencyCode, {
    int? precision,
  }) {
    final code = currencyCode.trim().toUpperCase();
    final p = precision ?? CurrencyCatalog.precisionOf(code);
    return Money._(minorUnits, code, p);
  }

  factory Money.fromIntMinor(
    int minorUnits,
    String currencyCode, {
    int? precision,
  }) => Money.fromMinor(
    BigInt.from(minorUnits),
    currencyCode,
    precision: precision,
  );

  factory Money.zero(String currencyCode, {int? precision}) =>
      Money.fromMinor(BigInt.zero, currencyCode, precision: precision);

  /// Parses major-unit user input like "1,250.50" or "-45.2" into exact minor units.
  factory Money.parse(String input, String currencyCode, {int? precision}) {
    final code = currencyCode.trim().toUpperCase();
    final p = precision ?? CurrencyCatalog.precisionOf(code);
    final dec = ScaledDecimal.parse(input);
    return Money._(dec.toMinorUnits(p), code, p);
  }

  static Money? tryParse(String? input, String currencyCode, {int? precision}) {
    if (input == null || input.trim().isEmpty) return null;
    try {
      return Money.parse(input, currencyCode, precision: precision);
    } on FormatException {
      return null;
    }
  }

  bool get isZero => minorUnits == BigInt.zero;
  bool get isPositive => minorUnits > BigInt.zero;
  bool get isNegative => minorUnits < BigInt.zero;

  ScaledDecimal toScaledDecimal() {
    final diff = ScaledDecimal.scale - precision;
    if (diff >= 0) {
      return ScaledDecimal.fromRaw(minorUnits * BigInt.from(10).pow(diff));
    }
    return ScaledDecimal.fromRaw(minorUnits ~/ BigInt.from(10).pow(-diff));
  }

  Money abs() => minorUnits.isNegative
      ? Money._(-minorUnits, currencyCode, precision)
      : this;

  Money operator -() => Money._(-minorUnits, currencyCode, precision);

  Money operator +(Money other) {
    _ensureSameCurrency(other);
    return Money._(minorUnits + other.minorUnits, currencyCode, precision);
  }

  Money operator -(Money other) {
    _ensureSameCurrency(other);
    return Money._(minorUnits - other.minorUnits, currencyCode, precision);
  }

  Money multiplyByDecimal(ScaledDecimal factor) {
    final product = toScaledDecimal() * factor;
    return Money._(product.toMinorUnits(precision), currencyCode, precision);
  }

  Money multiplyByInt(int factor) =>
      Money._(minorUnits * BigInt.from(factor), currencyCode, precision);

  /// Converts this money to [targetCurrency] using an explicit [rate]
  /// where 1 [currencyCode] = [rate] [targetCurrency].
  ConvertedMoney convertUsing(ExchangeRateRecord rate) {
    if (rate.baseCurrency != currencyCode) {
      throw CurrencyMismatchError(currencyCode, rate.baseCurrency);
    }
    final targetPrecision = CurrencyCatalog.precisionOf(rate.quoteCurrency);
    final convertedScaled = toScaledDecimal() * rate.rate;
    final convertedMoney = Money.fromMinor(
      convertedScaled.toMinorUnits(targetPrecision),
      rate.quoteCurrency,
      precision: targetPrecision,
    );
    return ConvertedMoney(source: this, converted: convertedMoney, rate: rate);
  }

  /// Plain major-unit numeric string without symbol (e.g. "1250.50").
  String toPlainString() {
    final negative = minorUnits.isNegative;
    final absVal = minorUnits.abs();
    if (precision == 0) {
      return '${negative ? '-' : ''}$absVal';
    }
    final factor = BigInt.from(10).pow(precision);
    final whole = absVal ~/ factor;
    final frac = (absVal % factor).toString().padLeft(precision, '0');
    return '${negative ? '-' : ''}$whole.$frac';
  }

  /// Formatted human-readable currency string with thousands grouping.
  /// Uses Indian grouping (1,00,000) for INR, standard 3-digit grouping otherwise.
  String format({
    bool showSymbol = true,
    bool showSign = false,
    bool compactZero = false,
  }) {
    final negative = minorUnits.isNegative;
    final absVal = minorUnits.abs();
    final factor = BigInt.from(10).pow(precision);
    final whole = (absVal ~/ factor).toString();
    final grouped = currencyCode == 'INR'
        ? _groupIndian(whole)
        : _groupStandard(whole);
    final frac = precision == 0
        ? ''
        : '.${(absVal % factor).toString().padLeft(precision, '0')}';
    final spec = CurrencyCatalog.lookup(currencyCode);
    final sign = negative
        ? '-'
        : (showSign && minorUnits > BigInt.zero ? '+' : '');
    final sym = showSymbol ? spec.symbol : '';
    if (compactZero && isZero) {
      return '$sym'
          '0';
    }
    return '$sign$sym$grouped$frac';
  }

  static String _groupStandard(String digits) {
    final sb = StringBuffer();
    final len = digits.length;
    for (var i = 0; i < len; i++) {
      if (i > 0 && (len - i) % 3 == 0) sb.write(',');
      sb.write(digits[i]);
    }
    return sb.toString();
  }

  static String _groupIndian(String digits) {
    if (digits.length <= 3) return digits;
    final last3 = digits.substring(digits.length - 3);
    final rest = digits.substring(0, digits.length - 3);
    final sb = StringBuffer();
    final len = rest.length;
    for (var i = 0; i < len; i++) {
      if (i > 0 && (len - i) % 2 == 0) sb.write(',');
      sb.write(rest[i]);
    }
    return '${sb.toString()},$last3';
  }

  /// Display-only double (NEVER use for financial persistence or calculations).
  double toDisplayDouble() => double.tryParse(toPlainString()) ?? 0.0;

  void _ensureSameCurrency(Money other) {
    if (currencyCode != other.currencyCode) {
      throw CurrencyMismatchError(currencyCode, other.currencyCode);
    }
  }

  @override
  int compareTo(Money other) {
    _ensureSameCurrency(other);
    return minorUnits.compareTo(other.minorUnits);
  }

  bool operator <(Money other) {
    _ensureSameCurrency(other);
    return minorUnits < other.minorUnits;
  }

  bool operator <=(Money other) {
    _ensureSameCurrency(other);
    return minorUnits <= other.minorUnits;
  }

  bool operator >(Money other) {
    _ensureSameCurrency(other);
    return minorUnits > other.minorUnits;
  }

  bool operator >=(Money other) {
    _ensureSameCurrency(other);
    return minorUnits >= other.minorUnits;
  }

  @override
  List<Object?> get props => [minorUnits, currencyCode, precision];

  @override
  String toString() => '$currencyCode ${toPlainString()}';
}

/// Truthful freshness classification for exchange rates.
/// Cached rates are NEVER labelled as live.
enum RateFreshness { live, cached, stale, unavailable }

class ExchangeRateRecord extends Equatable {
  const ExchangeRateRecord({
    required this.baseCurrency,
    required this.quoteCurrency,
    required this.rate,
    required this.provider,
    required this.fetchedAt,
    required this.sourceType,
  });

  final String baseCurrency;
  final String quoteCurrency;
  final ScaledDecimal rate;
  final String provider;
  final DateTime fetchedAt;
  final String sourceType; // 'remote' or 'manual'

  /// Evaluates freshness truthfully at [now].
  RateFreshness freshnessAt(DateTime now) {
    final age = now.toUtc().difference(fetchedAt.toUtc());
    if (sourceType == 'remote' && age.inHours < 12) {
      return RateFreshness.live;
    }
    if (age.inDays < 7) {
      return RateFreshness.cached;
    }
    return RateFreshness.stale;
  }

  ExchangeRateRecord inverted() {
    if (rate.isZero) {
      throw StateError('Cannot invert zero exchange rate.');
    }
    return ExchangeRateRecord(
      baseCurrency: quoteCurrency,
      quoteCurrency: baseCurrency,
      rate: ScaledDecimal.one / rate,
      provider: provider,
      fetchedAt: fetchedAt,
      sourceType: sourceType,
    );
  }

  static ExchangeRateRecord identity(String currencyCode, {DateTime? at}) {
    final code = currencyCode.trim().toUpperCase();
    return ExchangeRateRecord(
      baseCurrency: code,
      quoteCurrency: code,
      rate: ScaledDecimal.one,
      provider: 'identity',
      fetchedAt: (at ?? DateTime.now()).toUtc(),
      sourceType: 'remote',
    );
  }

  @override
  List<Object?> get props => [
    baseCurrency,
    quoteCurrency,
    rate,
    provider,
    fetchedAt,
  ];
}

class ConvertedMoney extends Equatable {
  const ConvertedMoney({
    required this.source,
    required this.converted,
    required this.rate,
  });

  final Money source;
  final Money converted;
  final ExchangeRateRecord rate;

  @override
  List<Object?> get props => [source, converted, rate];
}
