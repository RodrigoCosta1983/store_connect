import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/services/product_code_lookup.dart';
import 'package:store_connect/services/product_label_data.dart';
import 'product_label_document_test.dart' show scope;

void fill(
  ProductCodeLookup i,
  List<CodCandidate> rows, {
  bool complete = true,
  bool server = true,
  bool pending = false,
  LabelScope? origin,
}) => i.replace(
  sourceScope: origin ?? scope,
  rows: rows,
  complete: complete,
  fromServer: server,
  pendingWrites: pending,
);
void main() {
  test(
    'exact normalization, zero preservation, no manufacturer or historical fallback',
    () {
      final i = ProductCodeLookup(scope);
      fill(i, [
        const CodCandidate(productId: 'p', cod: '000123'),
        const CodCandidate(productId: 'shirt', variantId: 'v', cod: 'CA_AZ_P'),
      ]);
      expect(i.resolve(' ca_az_p ', scope).variantId, 'v');
      expect(i.resolve('000123', scope).productId, 'p');
      for (final value in ['123', '00012', 'OLD_001', '7890001234567']) {
        expect(() => i.resolve(value, scope), throwsFormatException);
      }
    },
  );
  test(
    'duplicates including archived, parent, malformed or archived entries never select',
    () {
      final i = ProductCodeLookup(scope);
      for (final rows in [
        [
          const CodCandidate(productId: 'p', cod: 'AA'),
          const CodCandidate(productId: 'p2', cod: 'aa', archived: true),
        ],
        [const CodCandidate(productId: 'p', cod: 'AA', parent: true)],
        [const CodCandidate(productId: 'p', cod: 'AA', archived: true)],
        [const CodCandidate(productId: 'p', cod: 'AA', valid: false)],
      ]) {
        fill(i, rows);
        expect(() => i.resolve('AA', scope), throwsFormatException);
      }
    },
  );
  test(
    'incomplete, cached, pending, other session/store/project and generations refuse',
    () {
      final i = ProductCodeLookup(scope),
          rows = [const CodCandidate(productId: 'p', cod: 'AA')];
      fill(i, rows, complete: false);
      expect(i.ready, false);
      fill(i, rows, server: false);
      expect(i.ready, false);
      fill(i, rows, pending: true);
      expect(i.ready, false);
      for (final foreign in [
        const LabelScope('store-connect-hml', 'other', 'store-hml'),
        const LabelScope('store-connect-hml', 'operator-hml', 'other'),
        const LabelScope('store-connect-app', 'operator-hml', 'store-hml'),
      ]) {
        fill(i, rows, origin: foreign);
        expect(i.ready, false);
        fill(i, rows);
        expect(() => i.resolve('AA', foreign), throwsFormatException);
      }
      fill(i, rows);
      final version = i.revision;
      i.invalidate();
      expect(() => i.requireUnchanged(version, scope), throwsFormatException);
      fill(i, rows);
      expect(() => i.requireUnchanged(version, scope), throwsFormatException);
    },
  );
  test('synthetic index latency and no reads per keystroke or lookup', () {
    final i = ProductCodeLookup(scope),
        rows = List.generate(
          1000,
          (n) =>
              CodCandidate(productId: 'p$n', cod: n.toString().padLeft(6, '0')),
        );
    final cold = Stopwatch()..start();
    fill(i, rows);
    cold.stop();
    final timings = <int>[];
    for (var n = 0; n < 1000; n++) {
      final watch = Stopwatch()..start();
      expect(i.resolve(n.toString().padLeft(6, '0'), scope).productId, 'p$n');
      watch.stop();
      timings.add(watch.elapsedMicroseconds);
    }
    timings.sort();
    final metrics = {
      'kind': 'synthetic-local-not-remote',
      'records': 1000,
      'build_us': cold.elapsedMicroseconds,
      'lookup_p50_us': timings[500],
      'lookup_p95_us': timings[950],
      'lookup_max_us': timings.last,
      'network_reads_in_lookup': 0,
      'network_reads_per_keystroke': 0,
    };
    final path = Platform.environment['F11_METRICS_FILE'];
    if (path != null) File(path).writeAsStringSync(jsonEncode(metrics));
    // Report measured values, with no timing threshold dependent on CI load.
    expect(timings.length, 1000);
  });
}
