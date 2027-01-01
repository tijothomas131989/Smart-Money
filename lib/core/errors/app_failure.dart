import 'package:equatable/equatable.dart';

/// Base sealed failure hierarchy for typed, explicit error propagation across layers.
sealed class AppFailure extends Equatable {
  const AppFailure(this.message, {this.code, this.cause});

  final String message;
  final String? code;
  final Object? cause;

  @override
  List<Object?> get props => [message, code];

  @override
  String toString() => '$runtimeType(${code ?? 'error'}): $message';
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure(super.message, {super.code = 'validation'});
}

final class DatabaseFailure extends AppFailure {
  const DatabaseFailure(super.message, {super.code = 'database', super.cause});
}

final class NotFoundFailure extends AppFailure {
  const NotFoundFailure(super.message, {super.code = 'not_found'});
}

final class ConflictFailure extends AppFailure {
  const ConflictFailure(super.message, {super.code = 'conflict'});
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure(super.message, {super.code = 'network', super.cause});
}

final class SecurityFailure extends AppFailure {
  const SecurityFailure(super.message, {super.code = 'security', super.cause});
}

final class CorruptionFailure extends AppFailure {
  const CorruptionFailure(
    super.message, {
    super.code = 'corruption',
    super.cause,
  });
}

final class CurrencyMismatchFailure extends AppFailure {
  const CurrencyMismatchFailure(
    super.message, {
    super.code = 'currency_mismatch',
  });
}

final class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure(
    super.message, {
    super.code = 'unexpected',
    super.cause,
  });
}

/// Functional Result wrapper avoiding silent failures or swallowed exceptions.
sealed class Result<T> {
  const Result();

  bool get isSuccess => this is Success<T>;
  bool get isFailure => this is FailureResult<T>;

  T? get valueOrNull => switch (this) {
    Success<T>(value: final v) => v,
    FailureResult<T>() => null,
  };

  AppFailure? get failureOrNull => switch (this) {
    Success<T>() => null,
    FailureResult<T>(failure: final f) => f,
  };

  R fold<R>({
    required R Function(T value) onSuccess,
    required R Function(AppFailure failure) onFailure,
  }) => switch (this) {
    Success<T>(value: final v) => onSuccess(v),
    FailureResult<T>(failure: final f) => onFailure(f),
  };

  Result<R> map<R>(R Function(T value) transform) => switch (this) {
    Success<T>(value: final v) => Success<R>(transform(v)),
    FailureResult<T>(failure: final f) => FailureResult<R>(f),
  };
}

final class Success<T> extends Result<T> {
  const Success(this.value);
  final T value;
}

final class FailureResult<T> extends Result<T> {
  const FailureResult(this.failure);
  final AppFailure failure;
}
