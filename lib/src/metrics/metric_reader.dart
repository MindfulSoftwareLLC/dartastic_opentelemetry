// Copyright The OpenTelemetry Authors
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';

import 'package:dartastic_opentelemetry_api/dartastic_opentelemetry_api.dart'
    show OTelLog;
import 'package:meta/meta.dart';

import 'data/metric_data.dart';
import 'meter_provider.dart';
import 'metric_exporter.dart';

/// MetricReader is responsible for collecting metrics from a MeterProvider
/// and passing them to a MetricExporter.
abstract class MetricReader {
  /// The MeterProvider this reader is associated with.
  MeterProvider? _meterProvider;

  /// Register a MeterProvider with this reader.
  ///
  /// This allows the reader to collect metrics from the provider.
  void registerMeterProvider(MeterProvider provider) {
    _meterProvider = provider;
  }

  /// Get the MeterProvider this reader is associated with.
  MeterProvider? get meterProvider => _meterProvider;

  bool _isShutdown = false;

  /// Whether [shutdown] has been called on this reader.
  @protected
  bool get isShutdown => _isShutdown;

  /// Records that this reader is shutting down.
  ///
  /// Subclasses call this first in [shutdown]. It returns false, and logs a
  /// warning, when the reader was already shut down; [shutdown] must then
  /// return false without doing any work. The spec allows `Shutdown` only
  /// once per reader.
  @protected
  bool markShutdown() {
    if (_isShutdown) {
      OTelLog.warn('$runtimeType: shutdown called more than once; ignoring.');
      return false;
    }
    _isShutdown = true;
    return true;
  }

  /// Returns true, and logs a warning, when this reader is shut down.
  ///
  /// Subclasses call this first in [collect] and [forceFlush] and return a
  /// failure when it is true. The spec does not allow `Collect` after
  /// `Shutdown`.
  @protected
  bool rejectIfShutdown(String operation) {
    if (!_isShutdown) return false;
    OTelLog.warn('$runtimeType: $operation called after shutdown; ignoring.');
    return true;
  }

  /// Collect metrics from the MeterProvider.
  ///
  /// This method triggers the collection of metrics, and returns the
  /// collected data as an object containing resource and metric information.
  Future<MetricData> collect();

  /// Force flush metrics through the associated exporter.
  ///
  /// Returns true if the flush was successful, false otherwise.
  Future<bool> forceFlush();

  /// Shutdown the metric reader.
  ///
  /// This should clean up any resources and perform final exports.
  Future<bool> shutdown();
}

/// PeriodicExportingMetricReader is a MetricReader that periodically
/// collects metrics and exports them.
class PeriodicExportingMetricReader extends MetricReader {
  /// The exporter to send metrics to.
  final MetricExporter _exporter;

  /// The configured exporter that this reader sends metrics to.
  MetricExporter get exporter => _exporter;

  /// How often to collect and export metrics.
  final Duration _interval;

  /// Maximum time to wait for export operations.
  final Duration _timeout;

  /// Timer for periodic collection.
  Timer? _timer;

  /// Creates a new PeriodicExportingMetricReader.
  ///
  /// [interval] How often to collect and export metrics (default: 60 seconds).
  /// [timeout] Maximum time to wait for export operations (default: 30 seconds).
  PeriodicExportingMetricReader(
    this._exporter, {
    Duration interval = const Duration(seconds: 60),
    Duration timeout = const Duration(seconds: 30),
  })  : _interval = interval,
        _timeout = timeout {
    // Start the timer
    _startTimer();
  }

  /// How often metrics are exported.
  Duration get interval => _interval;

  /// Maximum time to wait for each export.
  Duration get timeout => _timeout;

  /// Start the periodic collection timer.
  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(_interval, (_) => _collectAndExport());
  }

  /// Collect and export metrics.
  Future<void> _collectAndExport() async {
    if (meterProvider == null) return;

    try {
      // Collect metrics
      final data = await _collect();

      // Export metrics
      if (data.metrics.isNotEmpty) {
        final exportFuture = _exporter.export(data);

        // Apply timeout to export
        await exportFuture.timeout(
          _timeout,
          onTimeout: () {
            print('Metric export timed out after $_timeout');
            return false;
          },
        );
      }
    } catch (e) {
      print('Error during metric collection/export: $e');
    }
  }

  @override
  Future<MetricData> collect() async {
    if (rejectIfShutdown('collect')) return MetricData.empty();
    return _collect();
  }

  /// Collects without the shutdown check, so [shutdown] can run its final
  /// collection after marking the reader shut down.
  Future<MetricData> _collect() async {
    if (meterProvider == null) {
      if (OTelLog.isLogMetrics()) {
        OTelLog.logMetric(
          'PeriodicExportingMetricReader: No meter provider registered',
        );
      }
      // Return an empty container with no metrics
      return MetricData.empty();
    }

    // Get the meter provider as an SDK MeterProvider to access the metric storage
    final sdkMeterProvider = meterProvider as MeterProvider;

    // Collect metrics from all instruments in the meter provider
    final metrics = await sdkMeterProvider.collectAllMetrics();

    if (OTelLog.isLogMetrics()) {
      OTelLog.logMetric(
        'PeriodicExportingMetricReader: Collected ${metrics.length} metrics',
      );
    }

    return MetricData(resource: meterProvider!.resource, metrics: metrics);
  }

  @override
  Future<bool> forceFlush() async {
    if (rejectIfShutdown('forceFlush')) return false;
    try {
      // Collect and export immediately
      await _collectAndExport();
      return await _exporter.forceFlush();
    } catch (e) {
      print('Error during forceFlush: $e');
      return false;
    }
  }

  @override
  Future<bool> shutdown() async {
    if (!markShutdown()) return false;
    _timer?.cancel();
    _timer = null;

    try {
      // Perform one final collection and export
      await _collectAndExport();
      return await _exporter.shutdown();
    } catch (e) {
      print('Error during shutdown: $e');
      return false;
    }
  }
}
