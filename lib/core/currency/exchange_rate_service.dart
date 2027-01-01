import 'dart:convert';

import 'package:http/http.dart' as http;

import '../errors/app_failure.dart';
import '../finance/money.dart';
import '../finance/repository_contract.dart';
import '../finance/scaled_decimal.dart';
import '../logging/app_logger.dart';

/// Real HTTPS exchange-rate provider with primary + fallback endpoints.
/// Never invents exchange rates; returns typed failures when offline/unavailable.
class ExchangeRateService {
  ExchangeRateService({
    required this.repository,
    required this.logger,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final SmartMoneyRepository repository;
  final AppLogger logger;
  final http.Client _client;

  static const Duration _timeout = Duration(seconds: 10);

  /// Fetches live rates for [baseCurrency] over HTTPS and persists them with
  /// exact timestamp and provider provenance.
  Future<Result<List<ExchangeRateRecord>>> refreshRates(
    String baseCurrency,
  ) async {
    final base = baseCurrency.trim().toUpperCase();
    // Primary provider: open.er-api.com (no API key, supports INR/AED/SAR/SGD/ZAR/MYR/BRL/EUR/USD/GBP/JPY/AUD/CAD+)
    final primary = await _fetchOpenErApi(base);
    if (primary.isSuccess) {
      final rates = primary.valueOrNull!;
      await repository.upsertExchangeRates(rates);
      logger.info(
        'fx',
        'Updated ${rates.length} live FX rates for $base from open.er-api.com.',
      );
      return primary;
    }
    // Secondary fallback: api.frankfurter.dev
    final fallback = await _fetchFrankfurter(base);
    if (fallback.isSuccess) {
      final rates = fallback.valueOrNull!;
      await repository.upsertExchangeRates(rates);
      logger.info(
        'fx',
        'Updated ${rates.length} live FX rates for $base from api.frankfurter.dev.',
      );
      return fallback;
    }
    logger.warning(
      'fx',
      'Unable to fetch live exchange rates for $base.',
      likelyCause:
          'Device offline or exchange-rate provider temporarily unavailable.',
      resolutionHint:
          'Cached rates remain labelled as cached/stale. Retry when online.',
    );
    return primary;
  }

  Future<Result<List<ExchangeRateRecord>>> _fetchOpenErApi(String base) async {
    try {
      final uri = Uri.https('open.er-api.com', '/v6/latest/$base');
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode != 200) {
        return FailureResult(
          NetworkFailure(
            'open.er-api.com returned HTTP ${response.statusCode}.',
          ),
        );
      }
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['result'] != 'success' || body['rates'] is! Map) {
        return const FailureResult(
          NetworkFailure('Unexpected response payload from open.er-api.com.'),
        );
      }
      final rawRates = body['rates'] as Map<String, dynamic>;
      final fetchedAt = DateTime.now().toUtc();
      final out = <ExchangeRateRecord>[];
      for (final entry in rawRates.entries) {
        final quote = entry.key.trim().toUpperCase();
        if (entry.value is num) {
          final val = (entry.value as num);
          if (val > 0) {
            out.add(
              ExchangeRateRecord(
                baseCurrency: base,
                quoteCurrency: quote,
                rate: ScaledDecimal.fromJsonNum(val),
                provider: 'open.er-api.com',
                fetchedAt: fetchedAt,
                sourceType: 'remote',
              ),
            );
          }
        }
      }
      if (out.isEmpty) {
        return const FailureResult(NetworkFailure('No valid rates returned.'));
      }
      return Success(out);
    } catch (e) {
      return FailureResult(
        NetworkFailure('Could not reach open.er-api.com.', cause: e),
      );
    }
  }

  Future<Result<List<ExchangeRateRecord>>> _fetchFrankfurter(
    String base,
  ) async {
    try {
      final uri = Uri.https('api.frankfurter.dev', '/v1/latest', {
        'base': base,
      });
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode != 200) {
        return FailureResult(
          NetworkFailure(
            'api.frankfurter.dev returned HTTP ${response.statusCode}.',
          ),
        );
      }
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['rates'] is! Map) {
        return const FailureResult(
          NetworkFailure(
            'Unexpected response payload from api.frankfurter.dev.',
          ),
        );
      }
      final rawRates = body['rates'] as Map<String, dynamic>;
      final fetchedAt = DateTime.now().toUtc();
      final out = <ExchangeRateRecord>[
        ExchangeRateRecord.identity(base, at: fetchedAt),
      ];
      for (final entry in rawRates.entries) {
        final quote = entry.key.trim().toUpperCase();
        if (entry.value is num) {
          final val = (entry.value as num);
          if (val > 0) {
            out.add(
              ExchangeRateRecord(
                baseCurrency: base,
                quoteCurrency: quote,
                rate: ScaledDecimal.fromJsonNum(val),
                provider: 'api.frankfurter.dev',
                fetchedAt: fetchedAt,
                sourceType: 'remote',
              ),
            );
          }
        }
      }
      return Success(out);
    } catch (e) {
      return FailureResult(
        NetworkFailure('Could not reach api.frankfurter.dev.', cause: e),
      );
    }
  }

  void dispose() => _client.close();
}
