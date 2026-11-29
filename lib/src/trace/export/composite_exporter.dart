// Copyright The OpenTelemetry Authors
// SPDX-License-Identifier: Apache-2.0

import 'package:dartastic_opentelemetry_api/dartastic_opentelemetry_api.dart'
    show OTelLog;

import '../span.dart';
import 'span_exporter.dart';

/// A composite exporter that delegates export operations to multiple exporters.
///
/// This exporter combines multiple exporters, making it possible to export spans
/// to multiple backend systems simultaneously.
class CompositeExporter extends SpanExporter {
  bool _isShutdown = false;

  /// The list of exporters to delegate to.
  final List<SpanExporter> spanExporters;

  /// Creates a new CompositeExporter with the specified exporters.
  ///
  /// @param spanExporters The list of exporters to delegate to
  CompositeExporter(this.spanExporters);

  @override
  Future<ExportResult> export(List<Span> spans) async {
    if (_isShutdown) {
      OTelLog.warn('CompositeExporter: Cannot export after shutdown');
      return ExportResult.failure;
    }
    var result = ExportResult.success;
    for (final exporter in spanExporters) {
      try {
        if (await exporter.export(spans) == ExportResult.failure) {
          result = ExportResult.failure;
        }
      } catch (error) {
        OTelLog.error('CompositeExporter: Export failed: $error');
        result = ExportResult.failure;
      }
    }
    return result;
  }

  @override
  Future<void> forceFlush() async {
    for (var exporter in spanExporters) {
      await exporter.forceFlush();
    }
  }

  @override
  Future<void> shutdown() async {
    if (_isShutdown) return;
    _isShutdown = true;
    for (final exporter in spanExporters) {
      try {
        await exporter.shutdown();
      } catch (error) {
        OTelLog.error('CompositeExporter: Shutdown failed: $error');
      }
    }
  }
}
