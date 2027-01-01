/// Pure-Dart ISO country catalog with flag emoji, currency code & symbol.
/// Used across Profile, Onboarding, Currency Converter, and Legacy Backup import.
class CountryInfo {
  const CountryInfo({
    required this.name,
    required this.iso2,
    required this.flag,
    required this.currencyCode,
    required this.currencySymbol,
  });

  final String name;
  final String iso2;
  final String flag;
  final String currencyCode;
  final String currencySymbol;
}

class CountryCatalog {
  CountryCatalog._();

  static const List<CountryInfo> countries = [
    CountryInfo(
      name: 'India',
      iso2: 'IN',
      flag: '🇮🇳',
      currencyCode: 'INR',
      currencySymbol: '₹',
    ),
    CountryInfo(
      name: 'Montenegro',
      iso2: 'ME',
      flag: '🇲🇪',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'United States',
      iso2: 'US',
      flag: '🇺🇸',
      currencyCode: 'USD',
      currencySymbol: r'$',
    ),
    CountryInfo(
      name: 'United Kingdom',
      iso2: 'GB',
      flag: '🇬🇧',
      currencyCode: 'GBP',
      currencySymbol: '£',
    ),
    CountryInfo(
      name: 'United Arab Emirates',
      iso2: 'AE',
      flag: '🇦🇪',
      currencyCode: 'AED',
      currencySymbol: 'AED',
    ),
    CountryInfo(
      name: 'Saudi Arabia',
      iso2: 'SA',
      flag: '🇸🇦',
      currencyCode: 'SAR',
      currencySymbol: 'SAR',
    ),
    CountryInfo(
      name: 'Germany',
      iso2: 'DE',
      flag: '🇩🇪',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'France',
      iso2: 'FR',
      flag: '🇫🇷',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Italy',
      iso2: 'IT',
      flag: '🇮🇹',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Spain',
      iso2: 'ES',
      flag: '🇪🇸',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Netherlands',
      iso2: 'NL',
      flag: '🇳🇱',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Ireland',
      iso2: 'IE',
      flag: '🇮🇪',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Portugal',
      iso2: 'PT',
      flag: '🇵🇹',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Austria',
      iso2: 'AT',
      flag: '🇦🇹',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Belgium',
      iso2: 'BE',
      flag: '🇧🇪',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Finland',
      iso2: 'FI',
      flag: '🇫🇮',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Greece',
      iso2: 'GR',
      flag: '🇬🇷',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Croatia',
      iso2: 'HR',
      flag: '🇭🇷',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Slovenia',
      iso2: 'SI',
      flag: '🇸🇮',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Cyprus',
      iso2: 'CY',
      flag: '🇨🇾',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Malta',
      iso2: 'MT',
      flag: '🇲🇹',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Slovakia',
      iso2: 'SK',
      flag: '🇸🇰',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Luxembourg',
      iso2: 'LU',
      flag: '🇱🇺',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Estonia',
      iso2: 'EE',
      flag: '🇪🇪',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Latvia',
      iso2: 'LV',
      flag: '🇱🇻',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Lithuania',
      iso2: 'LT',
      flag: '🇱🇹',
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
    CountryInfo(
      name: 'Switzerland',
      iso2: 'CH',
      flag: '🇨🇭',
      currencyCode: 'CHF',
      currencySymbol: 'CHF',
    ),
    CountryInfo(
      name: 'Singapore',
      iso2: 'SG',
      flag: '🇸🇬',
      currencyCode: 'SGD',
      currencySymbol: r'S$',
    ),
    CountryInfo(
      name: 'Australia',
      iso2: 'AU',
      flag: '🇦🇺',
      currencyCode: 'AUD',
      currencySymbol: r'A$',
    ),
    CountryInfo(
      name: 'Canada',
      iso2: 'CA',
      flag: '🇨🇦',
      currencyCode: 'CAD',
      currencySymbol: r'C$',
    ),
    CountryInfo(
      name: 'New Zealand',
      iso2: 'NZ',
      flag: '🇳🇿',
      currencyCode: 'NZD',
      currencySymbol: r'NZ$',
    ),
    CountryInfo(
      name: 'Japan',
      iso2: 'JP',
      flag: '🇯🇵',
      currencyCode: 'JPY',
      currencySymbol: '¥',
    ),
    CountryInfo(
      name: 'China',
      iso2: 'CN',
      flag: '🇨🇳',
      currencyCode: 'CNY',
      currencySymbol: '¥',
    ),
    CountryInfo(
      name: 'Hong Kong',
      iso2: 'HK',
      flag: '🇭🇰',
      currencyCode: 'HKD',
      currencySymbol: r'HK$',
    ),
    CountryInfo(
      name: 'Malaysia',
      iso2: 'MY',
      flag: '🇲🇾',
      currencyCode: 'MYR',
      currencySymbol: 'RM',
    ),
    CountryInfo(
      name: 'South Africa',
      iso2: 'ZA',
      flag: '🇿🇦',
      currencyCode: 'ZAR',
      currencySymbol: 'R',
    ),
    CountryInfo(
      name: 'Brazil',
      iso2: 'BR',
      flag: '🇧🇷',
      currencyCode: 'BRL',
      currencySymbol: r'R$',
    ),
    CountryInfo(
      name: 'Kuwait',
      iso2: 'KW',
      flag: '🇰🇼',
      currencyCode: 'KWD',
      currencySymbol: 'KWD',
    ),
    CountryInfo(
      name: 'Bahrain',
      iso2: 'BH',
      flag: '🇧🇭',
      currencyCode: 'BHD',
      currencySymbol: 'BHD',
    ),
    CountryInfo(
      name: 'Oman',
      iso2: 'OM',
      flag: '🇴🇲',
      currencyCode: 'OMR',
      currencySymbol: 'OMR',
    ),
    CountryInfo(
      name: 'Qatar',
      iso2: 'QA',
      flag: '🇶🇦',
      currencyCode: 'QAR',
      currencySymbol: 'QAR',
    ),
    CountryInfo(
      name: 'South Korea',
      iso2: 'KR',
      flag: '🇰🇷',
      currencyCode: 'KRW',
      currencySymbol: '₩',
    ),
    CountryInfo(
      name: 'Thailand',
      iso2: 'TH',
      flag: '🇹🇭',
      currencyCode: 'THB',
      currencySymbol: '฿',
    ),
    CountryInfo(
      name: 'Indonesia',
      iso2: 'ID',
      flag: '🇮🇩',
      currencyCode: 'IDR',
      currencySymbol: 'Rp',
    ),
    CountryInfo(
      name: 'Philippines',
      iso2: 'PH',
      flag: '🇵🇭',
      currencyCode: 'PHP',
      currencySymbol: '₱',
    ),
    CountryInfo(
      name: 'Vietnam',
      iso2: 'VN',
      flag: '🇻🇳',
      currencyCode: 'VND',
      currencySymbol: '₫',
    ),
    CountryInfo(
      name: 'Pakistan',
      iso2: 'PK',
      flag: '🇵🇰',
      currencyCode: 'PKR',
      currencySymbol: 'Rs',
    ),
    CountryInfo(
      name: 'Bangladesh',
      iso2: 'BD',
      flag: '🇧🇩',
      currencyCode: 'BDT',
      currencySymbol: '৳',
    ),
    CountryInfo(
      name: 'Sri Lanka',
      iso2: 'LK',
      flag: '🇱🇰',
      currencyCode: 'LKR',
      currencySymbol: 'Rs',
    ),
    CountryInfo(
      name: 'Nepal',
      iso2: 'NP',
      flag: '🇳🇵',
      currencyCode: 'NPR',
      currencySymbol: 'Rs',
    ),
    CountryInfo(
      name: 'Russia',
      iso2: 'RU',
      flag: '🇷🇺',
      currencyCode: 'RUB',
      currencySymbol: '₽',
    ),
    CountryInfo(
      name: 'Turkey',
      iso2: 'TR',
      flag: '🇹🇷',
      currencyCode: 'TRY',
      currencySymbol: '₺',
    ),
    CountryInfo(
      name: 'Poland',
      iso2: 'PL',
      flag: '🇵🇱',
      currencyCode: 'PLN',
      currencySymbol: 'zł',
    ),
    CountryInfo(
      name: 'Sweden',
      iso2: 'SE',
      flag: '🇸🇪',
      currencyCode: 'SEK',
      currencySymbol: 'kr',
    ),
    CountryInfo(
      name: 'Norway',
      iso2: 'NO',
      flag: '🇳🇴',
      currencyCode: 'NOK',
      currencySymbol: 'kr',
    ),
    CountryInfo(
      name: 'Denmark',
      iso2: 'DK',
      flag: '🇩🇰',
      currencyCode: 'DKK',
      currencySymbol: 'kr',
    ),
    CountryInfo(
      name: 'Czechia',
      iso2: 'CZ',
      flag: '🇨🇿',
      currencyCode: 'CZK',
      currencySymbol: 'Kč',
    ),
    CountryInfo(
      name: 'Hungary',
      iso2: 'HU',
      flag: '🇭🇺',
      currencyCode: 'HUF',
      currencySymbol: 'Ft',
    ),
    CountryInfo(
      name: 'Romania',
      iso2: 'RO',
      flag: '🇷🇴',
      currencyCode: 'RON',
      currencySymbol: 'lei',
    ),
    CountryInfo(
      name: 'Serbia',
      iso2: 'RS',
      flag: '🇷🇸',
      currencyCode: 'RSD',
      currencySymbol: 'RSD',
    ),
    CountryInfo(
      name: 'Mexico',
      iso2: 'MX',
      flag: '🇲🇽',
      currencyCode: 'MXN',
      currencySymbol: r'$',
    ),
    CountryInfo(
      name: 'Egypt',
      iso2: 'EG',
      flag: '🇪🇬',
      currencyCode: 'EGP',
      currencySymbol: 'E£',
    ),
    CountryInfo(
      name: 'Nigeria',
      iso2: 'NG',
      flag: '🇳🇬',
      currencyCode: 'NGN',
      currencySymbol: '₦',
    ),
    CountryInfo(
      name: 'Kenya',
      iso2: 'KE',
      flag: '🇰🇪',
      currencyCode: 'KES',
      currencySymbol: 'KSh',
    ),
    CountryInfo(
      name: 'Israel',
      iso2: 'IL',
      flag: '🇮🇱',
      currencyCode: 'ILS',
      currencySymbol: '₪',
    ),
  ];

  static CountryInfo byName(String? name) {
    if (name == null || name.trim().isEmpty) return countries.first;
    final lower = name.trim().toLowerCase();
    return countries.firstWhere(
      (c) => c.name.toLowerCase() == lower,
      orElse: () => countries.first,
    );
  }

  static CountryInfo? tryByName(String? name) {
    if (name == null || name.trim().isEmpty) return null;
    final lower = name.trim().toLowerCase();
    for (final c in countries) {
      if (c.name.toLowerCase() == lower) return c;
    }
    return null;
  }

  static CountryInfo primaryForCurrency(String code) {
    final upper = code.trim().toUpperCase();
    if (upper == 'EUR') {
      return const CountryInfo(
        name: 'Eurozone',
        iso2: 'EU',
        flag: '🇪🇺',
        currencyCode: 'EUR',
        currencySymbol: '€',
      );
    }
    for (final c in countries) {
      if (c.currencyCode == upper) return c;
    }
    return CountryInfo(
      name: upper,
      iso2: upper.length >= 2 ? upper.substring(0, 2) : upper,
      flag: '🌐',
      currencyCode: upper,
      currencySymbol: upper,
    );
  }

  /// Resolves a currency code from a raw symbol or ISO code (e.g. "₹" -> "INR", "€" -> "EUR").
  static String resolveCurrencyCode(String? raw, {String fallback = 'INR'}) {
    if (raw == null || raw.trim().isEmpty) return fallback;
    final s = raw.trim();
    final upper = s.toUpperCase();
    if (RegExp(r'^[A-Z]{3}$').hasMatch(upper)) return upper;
    return switch (s) {
      '₹' || 'Rs' || 'Rs.' => 'INR',
      '€' => 'EUR',
      r'$' || r'US$' => 'USD',
      '£' => 'GBP',
      '¥' => 'JPY',
      r'S$' => 'SGD',
      r'A$' => 'AUD',
      r'C$' => 'CAD',
      r'NZ$' => 'NZD',
      r'HK$' => 'HKD',
      'RM' => 'MYR',
      'R' => 'ZAR',
      r'R$' => 'BRL',
      '₩' => 'KRW',
      '฿' => 'THB',
      '₱' => 'PHP',
      '₫' => 'VND',
      '₺' => 'TRY',
      '₽' => 'RUB',
      '₪' => 'ILS',
      '₦' => 'NGN',
      '৳' => 'BDT',
      'zł' => 'PLN',
      _ => fallback,
    };
  }
}
