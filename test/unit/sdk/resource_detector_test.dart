// Copyright The OpenTelemetry Authors
// SPDX-License-Identifier: Apache-2.0

import 'dart:io' as io;

import 'package:dartastic_opentelemetry/dartastic_opentelemetry.dart';
import 'package:dartastic_opentelemetry/src/resource/native_detectors_io.dart'
    as native;
import 'package:dartastic_opentelemetry/src/resource/resource.dart';
import 'package:test/test.dart';

/// A custom detector that returns a resource with the given attributes.
class _TestDetector implements ResourceDetector {
  final Map<String, Object> attrs;
  _TestDetector(this.attrs);

  @override
  Future<Resource> detect() async {
    return ResourceCreate.create(
      OTelFactory.otelFactory!.attributesFromMap(attrs),
    );
  }
}

/// A detector that always throws, used to test error handling in
/// CompositeResourceDetector.
class _FailingDetector implements ResourceDetector {
  @override
  Future<Resource> detect() async {
    throw Exception('Simulated detector failure');
  }
}

void main() {
  group('ResourceDetector Tests', () {
    setUp(() async {
      await OTel.reset();
      await OTel.initialize(
        serviceName: 'test',
        detectPlatformResources: false,
      );
    });

    tearDown(() async {
      await OTel.shutdown();
      await OTel.reset();
    });

    // ---------------------------------------------------------------
    // ProcessResourceDetector
    // ---------------------------------------------------------------
    group('ProcessResourceDetector', () {
      test('detect() returns resource with process attributes', () async {
        final detector = ProcessResourceDetector();
        final resource = await detector.detect();
        final attrs = resource.attributes.toMap();

        expect(attrs, isNotEmpty);
        expect(attrs.containsKey('process.executable.name'), isTrue);
        expect(attrs.containsKey('process.command_line'), isTrue);
        expect(attrs.containsKey('process.runtime.name'), isTrue);
        expect(attrs.containsKey('process.runtime.version'), isTrue);
      });

      test('detect() includes process.executable.name', () async {
        final detector = ProcessResourceDetector();
        final resource = await detector.detect();
        final attrs = resource.attributes.toMap();

        // The executable name should be a non-empty string matching
        // Platform.executable (the dart binary path).
        final executableName = attrs['process.executable.name']?.value;
        expect(executableName, isA<String>());
        expect((executableName as String).isNotEmpty, isTrue);
        expect(executableName, equals(io.Platform.executable));
      });

      test('detect() includes process.runtime.name as dart', () async {
        final detector = ProcessResourceDetector();
        final resource = await detector.detect();
        final attrs = resource.attributes.toMap();

        expect(attrs['process.runtime.name']?.value, equals('dart'));
      });

      test('detect() includes process.runtime.version', () async {
        final detector = ProcessResourceDetector();
        final resource = await detector.detect();
        final attrs = resource.attributes.toMap();

        final version = attrs['process.runtime.version']?.value;
        expect(version, isA<String>());
        expect(version, equals(io.Platform.version));
      });

      test('detect() includes process.command_line', () async {
        final detector = ProcessResourceDetector();
        final resource = await detector.detect();
        final attrs = resource.attributes.toMap();

        // command_line is the joined executable arguments; it may be empty
        // in a test context but should be present.
        expect(attrs.containsKey('process.command_line'), isTrue);
        expect(attrs['process.command_line']?.value, isA<String>());
      });
    });

    // ---------------------------------------------------------------
    // HostResourceDetector
    // ---------------------------------------------------------------
    group('HostResourceDetector', () {
      test('detect() returns resource with host attributes', () async {
        final detector = HostResourceDetector();
        final resource = await detector.detect();
        final attrs = resource.attributes.toMap();

        expect(attrs, isNotEmpty);
        expect(attrs.containsKey('host.name'), isTrue);
        // host.arch is a registry CPU-arch value, never the hostname (#90).
        expect(attrs.containsKey('host.arch'), isTrue);
        expect(
          const {
            'amd64',
            'arm32',
            'arm64',
            'ia64',
            'ppc32',
            'ppc64',
            'riscv32',
            'riscv64',
            's390x',
            'x86'
          },
          contains(attrs['host.arch']?.value),
          reason: 'host.arch must be a registry architecture, not the hostname',
        );
        expect(attrs['host.arch']?.value,
            isNot(equals(io.Platform.localHostname)));
        // os.name (registry), not the malformed 'host.os.name' (#90).
        expect(attrs.containsKey('os.name'), isTrue);
        expect(attrs.containsKey('os.version'), isTrue);
      });

      test('detect() includes host.name', () async {
        final detector = HostResourceDetector();
        final resource = await detector.detect();
        final attrs = resource.attributes.toMap();

        final hostName = attrs['host.name']?.value;
        expect(hostName, isA<String>());
        expect((hostName as String).isNotEmpty, isTrue);
        expect(hostName, equals(io.Platform.localHostname));
      });

      test('hostname failure preserves independent attributes', () async {
        final detector = native.HostResourceDetector.withHostnameLookup(
          () => throw const io.OSError('Hostname unavailable'),
        );
        final resource = await CompositeResourceDetector([detector]).detect();
        final attributes = resource.attributes.toMap();

        expect(
            attributes.keys,
            unorderedEquals([
              'host.arch',
              'os.name',
              'os.version',
              'os.type',
            ]));
        expect(attributes['host.arch']?.value, isNotEmpty);
        expect(attributes['os.name']?.value, io.Platform.operatingSystem);
        expect(attributes['os.version']?.value,
            io.Platform.operatingSystemVersion);
        expect(attributes['os.type']?.value, isNotEmpty);
      });

      test('detect() includes os.type matching the current platform', () async {
        final detector = HostResourceDetector();
        final resource = await detector.detect();
        final attrs = resource.attributes.toMap();

        expect(attrs.containsKey('os.type'), isTrue);
        final osType = attrs['os.type']?.value as String;

        if (io.Platform.isLinux) {
          expect(osType, equals('linux'));
        } else if (io.Platform.isWindows) {
          expect(osType, equals('windows'));
        } else if (io.Platform.isMacOS) {
          expect(osType, equals('darwin'));
        } else if (io.Platform.isAndroid) {
          expect(osType, equals('android'));
        } else if (io.Platform.isIOS) {
          expect(osType, equals('darwin'));
        }
      });

      test('detect() includes os.name', () async {
        final detector = HostResourceDetector();
        final resource = await detector.detect();
        final attrs = resource.attributes.toMap();

        final osName = attrs['os.name']?.value;
        expect(osName, isA<String>());
        expect((osName as String).isNotEmpty, isTrue);
        expect(osName, equals(io.Platform.operatingSystem));
      });

      test('detect() includes os.version', () async {
        final detector = HostResourceDetector();
        final resource = await detector.detect();
        final attrs = resource.attributes.toMap();

        final osVersion = attrs['os.version']?.value;
        expect(osVersion, isA<String>());
        expect((osVersion as String).isNotEmpty, isTrue);
        expect(osVersion, equals(io.Platform.operatingSystemVersion));
      });
    });

    // ---------------------------------------------------------------
    // EnvVarResourceDetector
    // ---------------------------------------------------------------
    group('EnvVarResourceDetector', () {
      test('detect() returns empty resource when env var is not set', () async {
        // In a typical test run, OTEL_RESOURCE_ATTRIBUTES is not set.
        final detector = EnvVarResourceDetector();
        final resource = await detector.detect();

        // When no env var is set, should return Resource.empty.
        expect(resource.attributes.isEmpty, isTrue);
      });

      test('detect() uses the default EnvironmentService singleton', () async {
        // Calling without an argument should not throw.
        final detector = EnvVarResourceDetector();
        final resource = await detector.detect();
        expect(resource, isNotNull);
      });

      test('detect() uses provided EnvironmentService instance', () async {
        // Pass the singleton explicitly to exercise the constructor parameter.
        final detector = EnvVarResourceDetector(EnvironmentService.instance);
        final resource = await detector.detect();
        // Should behave identically to the default.
        expect(resource, isNotNull);
      });
    });

    // ---------------------------------------------------------------
    // CompositeResourceDetector
    // ---------------------------------------------------------------
    group('CompositeResourceDetector', () {
      test(
        'detect() with empty detector list returns empty resource',
        () async {
          final detector = CompositeResourceDetector([]);
          final resource = await detector.detect();

          expect(resource.attributes.isEmpty, isTrue);
        },
      );

      test('detect() merges resources from multiple detectors', () async {
        final detector1 = _TestDetector({
          'key1': 'value1',
          'shared': 'from-first',
        });
        final detector2 = _TestDetector({
          'key2': 'value2',
          'shared': 'from-second',
        });

        final composite = CompositeResourceDetector([detector1, detector2]);
        final resource = await composite.detect();
        final attrs = resource.attributes.toMap();

        // Both detectors' unique keys should be present.
        expect(attrs['key1']?.value, equals('value1'));
        expect(attrs['key2']?.value, equals('value2'));

        // When keys overlap, the later detector's value takes precedence
        // (because Resource.merge gives precedence to the "other" resource).
        expect(attrs['shared']?.value, equals('from-second'));
      });

      test('detect() merges resources from three detectors', () async {
        final detector1 = _TestDetector({'a': 'alpha'});
        final detector2 = _TestDetector({'b': 'bravo'});
        final detector3 = _TestDetector({'c': 'charlie'});

        final composite = CompositeResourceDetector([
          detector1,
          detector2,
          detector3,
        ]);
        final resource = await composite.detect();
        final attrs = resource.attributes.toMap();

        expect(attrs['a']?.value, equals('alpha'));
        expect(attrs['b']?.value, equals('bravo'));
        expect(attrs['c']?.value, equals('charlie'));
      });

      test('detect() continues even if one detector throws', () async {
        final failing = _FailingDetector();
        final working = _TestDetector({'survived': 'yes', 'answer': 42});

        final composite = CompositeResourceDetector([failing, working]);
        final resource = await composite.detect();
        final attrs = resource.attributes.toMap();

        // The working detector's attributes should still be present.
        expect(attrs['survived']?.value, equals('yes'));
        expect(attrs['answer']?.value, equals(42));
      });

      test(
        'detect() continues when failing detector is in the middle',
        () async {
          final first = _TestDetector({'first': 'one'});
          final failing = _FailingDetector();
          final last = _TestDetector({'last': 'three'});

          final composite = CompositeResourceDetector([first, failing, last]);
          final resource = await composite.detect();
          final attrs = resource.attributes.toMap();

          expect(attrs['first']?.value, equals('one'));
          expect(attrs['last']?.value, equals('three'));
        },
      );

      test('detect() returns empty resource when all detectors fail', () async {
        final composite = CompositeResourceDetector([
          _FailingDetector(),
          _FailingDetector(),
        ]);
        final resource = await composite.detect();

        expect(resource.attributes.isEmpty, isTrue);
      });

      test(
        'detect() with single detector returns that detector result',
        () async {
          final single = _TestDetector({'solo': 'value'});
          final composite = CompositeResourceDetector([single]);
          final resource = await composite.detect();

          expect(resource.attributes.toMap()['solo']?.value, equals('value'));
        },
      );

      test('detect() combines real process and host detectors', () async {
        final composite = CompositeResourceDetector([
          ProcessResourceDetector(),
          HostResourceDetector(),
        ]);

        final resource = await composite.detect();
        final attrs = resource.attributes.toMap();

        // Process attributes present.
        expect(attrs['process.runtime.name']?.value, equals('dart'));
        expect(attrs['process.executable.name']?.value, isNotEmpty);

        // Host attributes present.
        expect(attrs['host.name']?.value, isNotEmpty);
        expect(attrs.containsKey('os.type'), isTrue);
      });
    });

    // ---------------------------------------------------------------
    // Detection without SDK initialization
    // ---------------------------------------------------------------
    test('detectors warn and return empty resources before initialization',
        () async {
      await OTel.reset();
      final previousLogFunction = OTelLog.logFunction;
      final previousLogLevel = OTelLog.currentLevel;
      addTearDown(() {
        OTelLog.logFunction = previousLogFunction;
        OTelLog.currentLevel = previousLogLevel;
      });
      final warnings = <String>[];
      OTelLog.logFunction = warnings.add;
      OTelLog.currentLevel = LogLevel.warn;

      for (final detector in [
        PlatformResourceDetector.create(),
        EnvVarResourceDetector(),
        ProcessResourceDetector(),
        HostResourceDetector(),
        WebResourceDetector(),
      ]) {
        final resource = await detector.detect();
        expect(resource.attributes.toMap(), isEmpty);
      }
      expect(warnings, [
        contains('[WARN] CompositeResourceDetector'),
        contains('[WARN] EnvVarResourceDetector'),
        contains('[WARN] ProcessResourceDetector'),
        contains('[WARN] HostResourceDetector'),
        contains('[WARN] WebResourceDetector'),
      ]);
    });

    // ---------------------------------------------------------------
    // PlatformResourceDetector
    // ---------------------------------------------------------------
    group('PlatformResourceDetector', () {
      test('create() returns a ResourceDetector', () {
        final detector = PlatformResourceDetector.create();
        expect(detector, isA<ResourceDetector>());
      });

      test('create() returns a CompositeResourceDetector', () {
        final detector = PlatformResourceDetector.create();
        expect(detector, isA<CompositeResourceDetector>());
      });

      test('SDK initialization includes native resources by default', () async {
        await OTel.reset();
        await OTel.initialize(serviceName: 'platform-detector-test');
        final attrs = OTel.defaultResource!.attributes.toMap();

        expect(attrs['process.runtime.name']?.value, equals('dart'));
        expect(attrs['host.name']?.value, isNotEmpty);
      });

      test('create() result includes EnvVarResourceDetector output', () async {
        // The composite from PlatformResourceDetector always includes
        // EnvVarResourceDetector. When OTEL_RESOURCE_ATTRIBUTES is not set,
        // it contributes an empty resource, so the merged result should
        // still work (just no env-var-based attrs).
        final detector = PlatformResourceDetector.create();
        final resource = await detector.detect();
        expect(resource, isNotNull);
      });
    });

    // ---------------------------------------------------------------
    // ResourceDetector interface contract
    // ---------------------------------------------------------------
    group('ResourceDetector interface', () {
      test('custom detector implementing ResourceDetector works', () async {
        final custom = _TestDetector({'custom.key': 'custom.value'});
        final resource = await custom.detect();

        expect(
          resource.attributes.toMap()['custom.key']?.value,
          equals('custom.value'),
        );
      });

      test('custom detector with multiple attribute types', () async {
        final custom = _TestDetector({
          'string.attr': 'hello',
          'int.attr': 42,
          'double.attr': 3.14,
          'bool.attr': true,
        });
        final resource = await custom.detect();
        final attrs = resource.attributes.toMap();

        expect(attrs['string.attr']?.value, equals('hello'));
        expect(attrs['int.attr']?.value, equals(42));
        expect(attrs['double.attr']?.value, equals(3.14));
        expect(attrs['bool.attr']?.value, equals(true));
      });

      test('failing detector throws as expected', () async {
        final failing = _FailingDetector();
        expect(failing.detect, throwsA(isA<Exception>()));
      });
    });
  });
}
