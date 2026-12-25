import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_core/tenun_core.dart';

// Public barrel compatibility checks for APIs consumed by package users.
// Characterize the stable barrel API consumed by downstream packages.
void main() {
  group('tenun_core public API compatibility', () {
    test('exports the canonical chart error boundary', () {
      // Constructor tear-off is a compile-time contract for this public type.
      expect(ChartErrorBoundary.new, isA<Function>());
    });

    test('parses Flutter font weight names and numeric aliases', () {
      const aliases = <String, ui.FontWeight>{
        'w700': ui.FontWeight.w700,
        'bold': ui.FontWeight.w700,
        '700': ui.FontWeight.w700,
        'normal': ui.FontWeight.w400,
      };

      for (final entry in aliases.entries) {
        final style = ChartTextStyle.fromJson({'fontWeight': entry.key});
        expect(style.fontWeight, entry.value, reason: entry.key);
      }
    });

    test('parses Flutter font weights from JSON without a runtime cast', () {
      final style = ChartTextStyle.fromJson(const <String, Object?>{
        'fontWeight': 'w700',
      });

      expect(style.fontWeight, ui.FontWeight.w700);
    });

    test('keeps the singular completion model constructible', () {
      final schema = ChartJsonOptionSchemas.runtimePerformancePolicy;
      final reference = schema.fieldReferenceFor(
        'largeDatasetPointThreshold',
      );

      expect(reference, isNotNull);

      final completion = ChartJsonOptionCompletion.fromReference(
        reference!,
        containerPath: 'diagnostics.performancePolicy',
      );

      expect(completion.canonicalField, 'largeDatasetPointThreshold');
      expect(
        completion.jsonPath,
        'diagnostics.performancePolicy.largeDatasetPointThreshold',
      );
      expect(completion.toJson()['canonicalField'], completion.canonicalField);
    });

    test('keeps the plural completion query API available', () {
      final completions = ChartJsonOptionCompletions.all(
        schemaName: ChartJsonOptionSchemas.runtimePerformancePolicyName,
        containerPath: 'diagnostics.performancePolicy',
      );

      expect(completions, isNotEmpty);
      expect(
        completions.any(
          (completion) =>
              completion.canonicalField == 'largeDatasetPointThreshold',
        ),
        isTrue,
      );
      expect(
        ChartJsonOptionCompletions.json(
          schemaName: ChartJsonOptionSchemas.runtimePerformancePolicyName,
          containerPath: 'diagnostics.performancePolicy',
        ),
        isNotEmpty,
      );
      expect(
        ChartJsonOptionCompletions.first(
          schemaName: ChartJsonOptionSchemas.runtimePerformancePolicyName,
          containerPath: 'diagnostics.performancePolicy',
        ),
        isNotNull,
      );

      final patch = ChartJsonOptionCompletions.patchReport(
        const <String, dynamic>{},
        schemaName: ChartJsonOptionSchemas.runtimePerformancePolicyName,
        containerPath: 'diagnostics.performancePolicy',
        fieldName: 'largeDatasetPointThreshold',
        values: const <String, Object?>{
          'largeDatasetPointThreshold': 5000,
        },
      );
      expect(patch.entries, hasLength(1));
      expect(patch.entries.single.usedOverride, isTrue);
      expect(patch.entries.single.value, 5000);
    });
  });
}
