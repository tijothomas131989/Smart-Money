import 'package:equatable/equatable.dart';

/// Pure Dart arbitrary-precision fixed-point decimal with scale = 12.
/// Used for exchange rates, item quantities, interest rates, and percentages
/// without binary floating-point drift.
class ScaledDecimal extends Equatable implements Comparable<ScaledDecimal> {
  const ScaledDecimal._(this.raw);

  static const int scale = 12;
  static final BigInt factor = BigInt.from(10).pow(scale);
  static final ScaledDecimal zero = ScaledDecimal._(BigInt.zero);
  static final ScaledDecimal one = ScaledDecimal._(factor);
  static final ScaledDecimal hundred = ScaledDecimal._(
    factor * BigInt.from(100),
  );

  final BigInt raw;

  factory ScaledDecimal.fromRaw(BigInt raw) => ScaledDecimal._(raw);

  factory ScaledDecimal.fromInt(int value) =>
      ScaledDecimal._(BigInt.from(value) * factor);

  factory ScaledDecimal.fromBigInt(BigInt value) =>
      ScaledDecimal._(value * factor);

  factory ScaledDecimal.fromBasisPoints(int bps) {
    // 1 bps = 0.0001 = 10^(scale - 4)
    return ScaledDecimal._(BigInt.from(bps) * BigInt.from(10).pow(scale - 4));
  }

  /// Parses decimal strings like "83.425", "-0.005", "1,250.5", "1e-4".
  factory ScaledDecimal.parse(String input) {
    final cleaned = input.trim().replaceAll(',', '');
    if (cleaned.isEmpty) {
      throw const FormatException('Decimal string cannot be empty.');
    }
    // Support simple scientific notation returned by JSON FX APIs (e.g. 1.23e-5).
    final expIdx = cleaned.toLowerCase().indexOf('e');
    if (expIdx != -1) {
      final mantissa = cleaned.substring(0, expIdx);
      final exponent = int.parse(cleaned.substring(expIdx + 1));
      final base = ScaledDecimal.parse(mantissa);
      if (exponent == 0) return base;
      if (exponent > 0) {
        return ScaledDecimal._(base.raw * BigInt.from(10).pow(exponent));
      } else {
        final div = BigInt.from(10).pow(-exponent);
        return ScaledDecimal._(_divHalfUp(base.raw, div));
      }
    }

    final negative = cleaned.startsWith('-');
    final unsigned = (cleaned.startsWith('-') || cleaned.startsWith('+'))
        ? cleaned.substring(1)
        : cleaned;
    final parts = unsigned.split('.');
    if (parts.length > 2) {
      throw FormatException('Invalid decimal format: $input');
    }
    final intPartStr = parts[0].isEmpty ? '0' : parts[0];
    final fracPartStr = parts.length == 2 ? parts[1] : '';

    final intPart = BigInt.parse(intPartStr);
    BigInt scaledFrac;
    if (fracPartStr.length <= scale) {
      scaledFrac = BigInt.parse(fracPartStr.padRight(scale, '0'));
    } else {
      final keep = fracPartStr.substring(0, scale);
      final nextDigit = int.parse(fracPartStr[scale]);
      scaledFrac = BigInt.parse(keep);
      if (nextDigit >= 5) {
        scaledFrac += BigInt.one;
      }
    }
    final combined = intPart * factor + scaledFrac;
    return ScaledDecimal._(negative ? -combined : combined);
  }

  /// Safe conversion from a remote JSON number (only at ingestion boundary).
  factory ScaledDecimal.fromJsonNum(num value) =>
      ScaledDecimal.parse(value.toString());

  static ScaledDecimal? tryParse(String? input) {
    if (input == null || input.trim().isEmpty) return null;
    try {
      return ScaledDecimal.parse(input);
    } on FormatException {
      return null;
    }
  }

  bool get isZero => raw == BigInt.zero;
  bool get isPositive => raw > BigInt.zero;
  bool get isNegative => raw < BigInt.zero;

  ScaledDecimal abs() => raw.isNegative ? ScaledDecimal._(-raw) : this;
  ScaledDecimal operator -() => ScaledDecimal._(-raw);
  ScaledDecimal operator +(ScaledDecimal other) =>
      ScaledDecimal._(raw + other.raw);
  ScaledDecimal operator -(ScaledDecimal other) =>
      ScaledDecimal._(raw - other.raw);

  ScaledDecimal operator *(ScaledDecimal other) =>
      ScaledDecimal._(_divHalfUp(raw * other.raw, factor));

  ScaledDecimal operator /(ScaledDecimal other) {
    if (other.raw == BigInt.zero) {
      throw ArgumentError('Division by zero in ScaledDecimal.');
    }
    return ScaledDecimal._(_divHalfUp(raw * factor, other.raw));
  }

  ScaledDecimal divideByInt(int divisor) {
    if (divisor == 0) {
      throw ArgumentError('Division by zero in ScaledDecimal.');
    }
    return ScaledDecimal._(_divHalfUp(raw, BigInt.from(divisor)));
  }

  ScaledDecimal multiplyByInt(int multiplier) =>
      ScaledDecimal._(raw * BigInt.from(multiplier));

  /// Converts to exact integer minor units at [targetPrecision] using half-up rounding.
  BigInt toMinorUnits(int targetPrecision) {
    if (targetPrecision == scale) return raw;
    if (targetPrecision < scale) {
      final div = BigInt.from(10).pow(scale - targetPrecision);
      return _divHalfUp(raw, div);
    }
    final mul = BigInt.from(10).pow(targetPrecision - scale);
    return raw * mul;
  }

  /// Display-only double conversion (NEVER use for authoritative money math).
  double toDisplayDouble() => double.tryParse(toFixed(6)) ?? 0.0;

  String toFixed(int decimals, {bool trimTrailingZeros = false}) {
    final negative = raw.isNegative;
    final absRaw = raw.abs();
    BigInt scaled;
    if (decimals < scale) {
      final div = BigInt.from(10).pow(scale - decimals);
      scaled = _divHalfUp(absRaw, div);
    } else if (decimals > scale) {
      scaled = absRaw * BigInt.from(10).pow(decimals - scale);
    } else {
      scaled = absRaw;
    }
    final unit = BigInt.from(10).pow(decimals);
    final intPart = scaled ~/ unit;
    if (decimals == 0) {
      return '${negative && scaled != BigInt.zero ? '-' : ''}$intPart';
    }
    var fracPart = (scaled % unit).toString().padLeft(decimals, '0');
    if (trimTrailingZeros) {
      fracPart = fracPart.replaceFirst(RegExp(r'0+$'), '');
    }
    final sign = negative && scaled != BigInt.zero ? '-' : '';
    return fracPart.isEmpty ? '$sign$intPart' : '$sign$intPart.$fracPart';
  }

  String toCompactString() => toFixed(6, trimTrailingZeros: true);

  /// Lossless raw integer string for SQLite storage.
  String toStorageString() => raw.toString();

  factory ScaledDecimal.fromStorageString(String value) =>
      ScaledDecimal._(BigInt.parse(value));

  static BigInt _divHalfUp(BigInt numerator, BigInt denominator) {
    final negative = numerator.isNegative != denominator.isNegative;
    final numAbs = numerator.abs();
    final denAbs = denominator.abs();
    final q = numAbs ~/ denAbs;
    final r = numAbs % denAbs;
    final rounded = (r * BigInt.two >= denAbs) ? q + BigInt.one : q;
    return negative && rounded != BigInt.zero ? -rounded : rounded;
  }

  @override
  int compareTo(ScaledDecimal other) => raw.compareTo(other.raw);

  bool operator <(ScaledDecimal other) => raw < other.raw;
  bool operator <=(ScaledDecimal other) => raw <= other.raw;
  bool operator >(ScaledDecimal other) => raw > other.raw;
  bool operator >=(ScaledDecimal other) => raw >= other.raw;

  @override
  List<Object?> get props => [raw];

  @override
  String toString() => toCompactString();
}
