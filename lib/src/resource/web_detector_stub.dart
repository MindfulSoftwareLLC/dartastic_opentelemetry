// Copyright The OpenTelemetry Authors
// SPDX-License-Identifier: Apache-2.0

import 'package:dartastic_opentelemetry_api/dartastic_opentelemetry_api.dart';

import 'resource.dart';
import 'resource_detector.dart';

/// Returns an empty resource on platforms without a browser.
class WebResourceDetector implements ResourceDetector {
  @override
  Future<Resource> detect() async {
    OTelLog.warn('WebResourceDetector requires a browser.');
    return Resource.empty;
  }
}
