import 'package:flutter/services.dart';

/// Exception thrown when a dynamic-icon operation fails.
class DynamicIconException implements Exception {
  DynamicIconException(this.message, {this.code, this.details});

  /// Creates a [DynamicIconException] from a native [PlatformException],
  /// preserving its error [code] (e.g. `ICON_NOT_FOUND`) and [details].
  factory DynamicIconException.fromPlatformException(PlatformException e) =>
      DynamicIconException(
        e.message ?? e.code,
        code: e.code,
        details: e.details,
      );

  /// Machine-readable error code (e.g. `ICON_NOT_FOUND`).
  final String? code;

  /// Human-readable description of the error.
  final String message;

  /// Optional extra information supplied by the native side.
  final Object? details;

  @override
  String toString() => code != null
      ? 'DynamicIconException($code): $message'
      : 'DynamicIconException: $message';
}
