import 'package:flutter_test/flutter_test.dart';
import 'package:smart_money/core/finance/country_catalog.dart';
import 'package:smart_money/core/finance/user_profile.dart';
import 'package:smart_money/core/finance/welcome_messages.dart';

void main() {
  test('20 personalized welcome messages are short and distinct', () {
    expect(WelcomeMessages.count, 20);
    final seen = <String>{};
    for (var i = 0; i < WelcomeMessages.count; i++) {
      final msg = WelcomeMessages.formatAt(i, 'Thomas K Thomas');
      expect(msg.contains('Thomas'), isTrue);
      expect(
        msg.length,
        lessThanOrEqualTo(32),
        reason: 'Message too long: $msg',
      );
      seen.add(msg);
    }
    expect(seen.length, 20);
    expect(WelcomeMessages.formatAt(0, '').contains('Friend'), isTrue);
  });

  test('CountryCatalog resolves flags and legacy symbols accurately', () {
    expect(CountryCatalog.byName('India').currencyCode, 'INR');
    expect(CountryCatalog.byName('Montenegro').currencyCode, 'EUR');
    expect(CountryCatalog.byName('Germany').currencyCode, 'EUR');
    expect(CountryCatalog.resolveCurrencyCode('₹'), 'INR');
    expect(CountryCatalog.resolveCurrencyCode('€'), 'EUR');
    expect(CountryCatalog.resolveCurrencyCode('USD'), 'USD');
  });

  test('UserProfile resolves effective currency by residence change date', () {
    final profile = UserProfile(
      fullName: 'Asha Menon',
      countryOfOrigin: 'India',
      currentResidenceCountry: 'Montenegro',
      currencyHistory: [
        CountryCurrencyPeriod(
          country: 'India',
          currencyCode: 'INR',
          effectiveDate: DateTime.utc(2026, 1, 1),
        ),
        CountryCurrencyPeriod(
          country: 'Montenegro',
          currencyCode: 'EUR',
          effectiveDate: DateTime.utc(2026, 7, 1),
        ),
      ],
    );

    expect(profile.effectiveCurrencyForDate(DateTime.utc(2026, 6, 30)), 'INR');
    expect(profile.effectiveCurrencyForDate(DateTime.utc(2026, 7, 1)), 'EUR');
    expect(profile.effectiveCurrencyForDate(DateTime.utc(2027, 1, 1)), 'EUR');
    expect(profile.initials, 'AM');
  });
}
