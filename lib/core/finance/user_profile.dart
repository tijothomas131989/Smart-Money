import 'dart:convert';

import 'package:equatable/equatable.dart';

import 'country_catalog.dart';

/// Represents a change in residence country & its effective currency date.
/// Transactions dated on or after [effectiveDate] default to [currencyCode].
class CountryCurrencyPeriod extends Equatable {
  const CountryCurrencyPeriod({
    required this.country,
    required this.currencyCode,
    required this.effectiveDate,
  });

  final String country;
  final String currencyCode;
  final DateTime effectiveDate;

  Map<String, dynamic> toJson() => {
    'country': country,
    'currencyCode': currencyCode.toUpperCase(),
    'effectiveDate': effectiveDate.toUtc().toIso8601String(),
  };

  factory CountryCurrencyPeriod.fromJson(Map<String, dynamic> map) =>
      CountryCurrencyPeriod(
        country: (map['country'] as String?) ?? 'India',
        currencyCode: ((map['currencyCode'] as String?) ?? 'INR').toUpperCase(),
        effectiveDate:
            DateTime.tryParse((map['effectiveDate'] as String?) ?? '')
                ?.toUtc() ??
            DateTime.utc(2000, 1, 1),
      );

  @override
  List<Object?> get props => [country, currencyCode, effectiveDate];
}

/// Persistent user profile backed by `app_preferences` (and synced with the `isSelf` person row).
class UserProfile extends Equatable {
  const UserProfile({
    this.fullName = '',
    this.phone = '',
    this.email = '',
    this.countryOfOrigin = 'India',
    this.currentResidenceCountry = 'India',
    this.avatarPath = '',
    this.isOnboarded = false,
    this.currencyHistory = const [],
  });

  final String fullName;
  final String phone;
  final String email;
  final String countryOfOrigin;
  final String currentResidenceCountry;
  final String avatarPath;
  final bool isOnboarded;
  final List<CountryCurrencyPeriod> currencyHistory;

  String get currentCurrencyCode =>
      CountryCatalog.byName(currentResidenceCountry).currencyCode;

  CountryInfo get originInfo => CountryCatalog.byName(countryOfOrigin);
  CountryInfo get residenceInfo =>
      CountryCatalog.byName(currentResidenceCountry);

  String get firstName {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  String get initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'SM';
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length >= 2 ? 2 : 1)
          .toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  /// Resolves which residence currency applies on a given transaction [date].
  /// Uses the latest [CountryCurrencyPeriod] whose effective calendar day is <= [date].
  String effectiveCurrencyForDate(DateTime date, {String? fallbackCurrency}) {
    if (currencyHistory.isEmpty) {
      return fallbackCurrency ?? currentCurrencyCode;
    }
    final targetDay = DateTime.utc(date.year, date.month, date.day);
    final sorted = [...currencyHistory]
      ..sort((a, b) => a.effectiveDate.compareTo(b.effectiveDate));
    String? matched;
    for (final p in sorted) {
      final pDay = DateTime.utc(
        p.effectiveDate.year,
        p.effectiveDate.month,
        p.effectiveDate.day,
      );
      if (!pDay.isAfter(targetDay)) {
        matched = p.currencyCode;
      }
    }
    return matched ?? fallbackCurrency ?? currentCurrencyCode;
  }

  static UserProfile fromPreferences(Map<String, String> prefs) {
    final rawHistory = prefs['country_currency_history'];
    final history = <CountryCurrencyPeriod>[];
    if (rawHistory != null && rawHistory.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawHistory);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map) {
              history.add(
                CountryCurrencyPeriod.fromJson(
                  item.map((k, v) => MapEntry(k.toString(), v)),
                ),
              );
            }
          }
        }
      } catch (_) {}
    }
    final residence =
        prefs['profile_residence_country']?.trim().isNotEmpty == true
        ? prefs['profile_residence_country']!.trim()
        : CountryCatalog.primaryForCurrency(
            prefs['reporting_currency'] ?? 'INR',
          ).name;
    return UserProfile(
      fullName: prefs['profile_name'] ?? '',
      phone: prefs['profile_phone'] ?? '',
      email: prefs['profile_email'] ?? '',
      countryOfOrigin: prefs['profile_origin_country'] ?? 'India',
      currentResidenceCountry: residence,
      avatarPath: prefs['profile_avatar_path'] ?? '',
      isOnboarded: prefs['profile_onboarded'] == 'true',
      currencyHistory: history,
    );
  }

  static String encodeCurrencyHistory(List<CountryCurrencyPeriod> history) =>
      jsonEncode(history.map((h) => h.toJson()).toList());

  @override
  List<Object?> get props => [
    fullName,
    phone,
    email,
    countryOfOrigin,
    currentResidenceCountry,
    avatarPath,
    isOnboarded,
    currencyHistory,
  ];
}
