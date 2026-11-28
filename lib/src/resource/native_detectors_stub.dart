// Copyright The OpenTelemetry Authors
// SPDX-License-Identifier: Apache-2.0

import 'package:dartastic_opentelemetry_api/dartastic_opentelemetry_api.dart';

import 'resource.dart';
import 'resource_detector.dart';

/// Returns an empty resource on platforms without dart:io.
class ProcessResourceDetector implements ResourceDetector {
  @override
  Future<Resource> detect() async {
    OTelLog.warn('ProcessResourceDetector requires dart:io.');
    return Resource.empty;
  }
}

/// Returns an empty resource on platforms without dart:io.
class HostResourceDetector implements ResourceDetector {
  @override
  Future<Resource> detect() async {
    OTelLog.warn('HostResourceDetector requires dart:io.');
    return Resource.empty;
  }
}
