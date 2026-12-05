// Copyright The OpenTelemetry Authors
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';

import 'package:dartastic_opentelemetry/dartastic_opentelemetry.dart';

/// A memory-based metric exporter for testing purposes
/// This exporter stores metrics in memory instead of sending them to an endpoint
class MemoryMetricExporter implements MetricExporter {
  final List<Metric> _exportedMetrics = [];
  bool _isShutdown = false;

  // Constructor
  MemoryMetricExporter();

  // Get all exported metrics
  List<Metric> get exportedMetrics => List.unmodifiable(_exportedMetrics);

  // Clear all exported metrics
  void clear() {
    _exportedMetrics.clear();
  }

  String get name => 'MemoryMetricExporter';

  @override
  Future<bool> export(MetricData data) async {
    if (_isShutdown) {
      return false;
    }

    _exportedMetrics.addAll(data.metrics);
    return true;
  }

  @override
  Future<bool> forceFlush() async {
    return !_isShutdown;
  }

  @override
  Future<bool> shutdown() async {
    _isShutdown = true;
    return true;
  }
}

/// A memory-based metric reader for testing purposes
class MemoryMetricReader extends MetricReader {
  final MemoryMetricExporter _exporter;

  // Constructor
  MemoryMetricReader({MemoryMetricExporter? exporter})
      : _exporter = exporter ?? MemoryMetricExporter();

  // Get the underlying exporter
  MemoryMetricExporter get exporter => _exporter;

  @override
  Future<MetricData> collect() async {
    final mp = meterProvider;
    if (rejectIfShutdown('collect') || mp == null) {
      return MetricData.empty();
    }

    // Collect metrics from all instruments in the meter provider
    final metrics = await mp.collectAllMetrics();

    return MetricData(resource: mp.resource, metrics: metrics);
  }

  @override
  Future<bool> forceFlush() async {
    if (rejectIfShutdown('forceFlush') || meterProvider == null) {
      return false;
    }

    try {
      // Collect metrics
      final data = await collect();

      // Export metrics regardless if empty or not for testing purposes
      return await _exporter.export(data);
    } catch (e) {
      print('Error during MemoryMetricReader forceFlush: $e');
      return false;
    }
  }

  @override
  Future<bool> shutdown() async {
    if (!markShutdown()) return false;
    return await _exporter.shutdown();
  }
}
