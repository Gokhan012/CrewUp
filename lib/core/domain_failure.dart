/// Marks the app's own failure types (EventFailure, AuthFailure, ...): what
/// a repository throws after mapping a raw exception. Pure Dart, so every
/// feature's domain can implement it; the logger uses it to keep the raw
/// cause as the debug hint (see AppLogger.error).
abstract interface class DomainFailure implements Exception {}
