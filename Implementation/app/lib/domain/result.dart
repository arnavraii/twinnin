/// The error / loading / offline framework, at the type level.
///
/// Milestones 6 requires error, empty and offline states on **every** surface a
/// milestone delivers. Making the client return [Result] rather than throwing is
/// what makes that checkable: a screen cannot forget the failure branch, because
/// the switch will not compile without it.
///
/// [DomainFailure] carries a [FailureKind] and an opaque [code], never server
/// prose. Two reasons, and the second is the load-bearing one:
///
/// * Raw server text is unlocalised, and a surface is not complete until it is
///   complete in every required locale (rule 9).
/// * **Disclosure parity.** The backend returns constant-shape responses behind a
///   timing floor precisely so that a refusal does not leak why. Echoing a
///   detailed reason into the UI would undo that at the last step.
library;

sealed class Result<T> {
  const Result();

  const factory Result.ok(T value) = Ok<T>;
  const factory Result.failure(DomainFailure failure) = Failure<T>;

  bool get isOk => this is Ok<T>;

  /// The value, or null on failure. For the common case where a screen wants to
  /// render both branches it should `switch` instead, which the sealed hierarchy
  /// makes exhaustive.
  T? get valueOrNull => switch (this) {
    Ok<T>(:final value) => value,
    Failure<T>() => null,
  };

  /// Parses a success into something else, carrying a failure through untouched.
  ///
  /// It exists so a client's parsing lives in one expression rather than an
  /// `if (res.isOk)` whose else-branch somebody has to remember to write — the
  /// same reason [Result] exists at all.
  Result<R> map<R>(R Function(T value) transform) => switch (this) {
    Ok<T>(:final value) => Result.ok(transform(value)),
    Failure<T>(:final failure) => Result.failure(failure),
  };
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);
  final T value;
}

final class Failure<T> extends Result<T> {
  const Failure(this.failure);
  final DomainFailure failure;
}

enum FailureKind {
  /// No usable connection. Distinct from [unavailable]: the device is the
  /// problem, so the copy offers a retry rather than an apology.
  offline,

  /// Reached the server; it could not serve this.
  unavailable,

  /// The server understood and declined. Carries no reason by design.
  rejected,

  /// Signed out or the session expired.
  unauthenticated,
}

class DomainFailure {
  const DomainFailure({required this.kind, required this.code});

  final FailureKind kind;

  /// An opaque code for the correlation id trail and for choosing a localised
  /// string. Never rendered raw.
  final String code;
}

/// The three states any asynchronous surface can be in.
///
/// `empty` is deliberately not one of them: emptiness is a property of a loaded
/// value, and collapsing "no results yet" into "nothing here" is how a loading
/// spinner becomes a permanent empty state.
sealed class Async<T> {
  const Async();

  const factory Async.loading() = AsyncLoading<T>;
  const factory Async.data(T value) = AsyncData<T>;
  const factory Async.error(DomainFailure failure) = AsyncError<T>;
}

final class AsyncLoading<T> extends Async<T> {
  const AsyncLoading();
}

final class AsyncData<T> extends Async<T> {
  const AsyncData(this.value);
  final T value;
}

final class AsyncError<T> extends Async<T> {
  const AsyncError(this.failure);
  final DomainFailure failure;
}
