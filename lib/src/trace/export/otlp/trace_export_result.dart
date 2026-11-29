// Copyright The OpenTelemetry Authors
// SPDX-License-Identifier: Apache-2.0

import 'package:dartastic_opentelemetry_api/dartastic_opentelemetry_api.dart'
    show OTelLog;

import '../../../../proto/collector/trace/v1/trace_service.pb.dart';
import '../../../export/export_result.dart';

/// Reports a collector's partial rejection without resending accepted spans.
ExportResult traceExportResult(ExportTraceServiceResponse response) {
  final partial = response.partialSuccess;
  if (!partial.rejectedSpans.isZero || partial.errorMessage.isNotEmpty) {
    OTelLog.warn(
      'OTLP trace export: collector rejected ${partial.rejectedSpans} spans: '
      '${partial.errorMessage}',
    );
  }
  return partial.rejectedSpans.isZero
      ? ExportResult.success
      : ExportResult.failure;
}
