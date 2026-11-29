// Copyright The OpenTelemetry Authors
// SPDX-License-Identifier: Apache-2.0

import '../../export/export_result.dart';
import '../span.dart';

export '../../export/export_result.dart';

/// A SpanExporter exports finished [Span]s.
abstract class SpanExporter {
  /// Exports finished [Span]s and returns the outcome.
  ///
  /// Return [ExportResult.failure] for failed exports, including after shutdown.
  Future<ExportResult> export(List<Span> spans);

  /// Flushes any pending data.
  Future<void> forceFlush();

  /// Shuts down the exporter.
  Future<void> shutdown();
}
