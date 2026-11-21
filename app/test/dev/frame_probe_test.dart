// The frame-source probe (DSH_FRAME_PROBE): off unless built with the define,
// and each 5-second report goes out as numbered lines short enough for
// logcat (about 4 KB per line), which join back into the report's JSON.

import 'dart:async';
import 'dart:convert';

import 'package:dsh_app/dev/frame_probe.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('timing window', () {
    test('empty window has no invented durations or frame budget', () {
      final report = FrameProbeTimingWindow().takeReport();
      expect(report['deliveredFrames'], 0);
      expect(report['sampledFrames'], 0);
      expect(report['truncated'], isFalse);
      expect(report['buildUs'], isNull);
      expect(report['rasterUs'], isNull);
      expect(report['budgetStatus'], 'no-frames');
      expect(report, isNot(contains('overBudgetFraction')));
    });

    test('one frame and 120 Hz use the observed budget', () {
      final window = FrameProbeTimingWindow();
      window.add(buildUs: 8000, rasterUs: 1000, refreshRateHz: 120);
      final first = window.takeReport();
      expect(first['buildUs'], {'p50': 8000, 'p95': 8000, 'max': 8000});
      expect(first['frameBudgetUs'], closeTo(8333.333, 0.001));
      expect(first['overBudgetFrames'], 0);
      window.add(buildUs: 1000, rasterUs: 9000, refreshRateHz: 120);
      expect(window.takeReport()['overBudgetFrames'], 1);
    });

    test('nearest-rank percentiles sort UI and raster samples separately', () {
      final window = FrameProbeTimingWindow();
      for (var i = 100; i >= 1; i--) {
        window.add(buildUs: i * 100, rasterUs: (101 - i) * 200, refreshRateHz: 60);
      }
      final report = window.takeReport();
      expect(report['deliveredFrames'], 100);
      expect(report['buildUs'], {'p50': 5000, 'p95': 9500, 'max': 10000});
      expect(report['rasterUs'], {'p50': 10000, 'p95': 19000, 'max': 20000});
      expect(report['overBudgetFrames'], 17);
      expect(report['overBudgetFraction'], closeTo(0.17, 0.000001));
    });

    test('budget is strict, counts each frame once and does not sum stages', () {
      final window = FrameProbeTimingWindow();
      window.add(buildUs: 10000, rasterUs: 10000, refreshRateHz: 100);
      window.add(buildUs: 6000, rasterUs: 6000, refreshRateHz: 100);
      window.add(buildUs: 11000, rasterUs: 2000, refreshRateHz: 100);
      window.add(buildUs: 11000, rasterUs: 11000, refreshRateHz: 100);
      final report = window.takeReport();
      expect(report['overBudgetFrames'], 2);
      expect(report['overBudgetFraction'], 0.5);
    });

    test('unknown or invalid rates keep timings but omit budget claims', () {
      for (final rate in <double?>[null, 0, -1, double.nan, double.infinity]) {
        final window = FrameProbeTimingWindow();
        window.add(buildUs: 1000, rasterUs: 2000, refreshRateHz: rate);
        window.add(buildUs: 3000, rasterUs: 4000, refreshRateHz: 60);
        final report = window.takeReport();
        expect(report['budgetStatus'], 'unknown');
        expect(report['sampledFrames'], 2);
        expect(report, isNot(contains('refreshRateHz')));
        expect(report, isNot(contains('frameBudgetUs')));
        expect(report, isNot(contains('overBudgetFrames')));
        expect(report, isNot(contains('overBudgetFraction')));
        expect(() => jsonEncode(report), returnsNormally);
      }
    });

    test('mixed rates omit a misleading combined budget', () {
      final window = FrameProbeTimingWindow();
      window.add(buildUs: 1000, rasterUs: 1000, refreshRateHz: 60);
      window.add(buildUs: 1000, rasterUs: 1000, refreshRateHz: 120);
      final report = window.takeReport();
      expect(report['budgetStatus'], 'mixed');
      expect(report, isNot(contains('overBudgetFraction')));
      expect(report, isNot(contains('refreshRateHz')));
    });

    test('sample cap bounds storage while maxima and budget counts include overflow', () {
      final window = FrameProbeTimingWindow();
      for (var i = 0; i < FrameProbeTimingWindow.sampleLimit; i++) {
        window.add(buildUs: 1, rasterUs: 2, refreshRateHz: 60);
      }
      window.add(buildUs: 50000, rasterUs: 60000, refreshRateHz: 60);
      final report = window.takeReport();
      expect(report['sampledFrames'], FrameProbeTimingWindow.sampleLimit);
      expect(report['deliveredFrames'], FrameProbeTimingWindow.sampleLimit + 1);
      expect(report['truncated'], isTrue);
      expect(report['buildUs'], {'p50': 1, 'p95': 1, 'max': 50000});
      expect(report['rasterUs'], {'p50': 2, 'p95': 2, 'max': 60000});
      expect(report['overBudgetFrames'], 1);
      expect(report['overBudgetFraction'], 1 / (FrameProbeTimingWindow.sampleLimit + 1));
      final next = window.takeReport();
      expect(next['deliveredFrames'], 0);
      expect(next['buildUs'], isNull);
      expect(next['truncated'], isFalse);
    });

    test('report clears unknown and mixed rate state for the next window', () {
      final window = FrameProbeTimingWindow();
      window.add(buildUs: 20000, rasterUs: 30000);
      window.add(buildUs: 1000, rasterUs: 1000, refreshRateHz: 60);
      window.add(buildUs: 1000, rasterUs: 1000, refreshRateHz: 120);
      window.takeReport();
      window.add(buildUs: 500, rasterUs: 600, refreshRateHz: 120);
      final report = window.takeReport();
      expect(report['budgetStatus'], 'known');
      expect(report['deliveredFrames'], 1);
      expect(report['buildUs'], {'p50': 500, 'p95': 500, 'max': 500});
      expect(report['rasterUs'], {'p50': 600, 'p95': 600, 'max': 600});
      expect(report['overBudgetFrames'], 0);
      expect(report['refreshRateHz'], 120);
    });
  });

  test('off by default: the app starts as is and nothing is logged', () async {
    final printed = <String>[];
    var started = 0;
    await runZoned(
      () => runWithFrameProbe(() async => started++),
      zoneSpecification: ZoneSpecification(print: (_, _, _, line) => printed.add(line)),
    );
    expect(started, 1);
    expect(printed, isEmpty);
  });

  test('a short report is one line', () {
    final lines = frameProbeLines(7, '{"elapsedMs":5000}');
    expect(lines, ['DSH_FRAME_PROBE 7 1/1 {"elapsedMs":5000}']);
  });

  test('a long report splits into lines under 3 KB that join back', () {
    final timings = FrameProbeTimingWindow()..add(buildUs: 1000, rasterUs: 2000, refreshRateHz: 60);
    final report = {
      'elapsedMs': 120000,
      'timings': timings.takeReport(),
      'counts': {for (var i = 0; i < 40; i++) 'request.kind$i': i},
      'top': [
        for (var i = 0; i < 4; i++)
          {
            'site': 'package:dsh_app/ui/chat/chat_list.dart 812:7 <- 工作区/笔记 ${'x' * 900} $i',
            'samples': [i, 0, 1],
            'timer': [1, 2, 3, 4, 5, 6],
          },
      ],
      'activeTimerTop': [
        for (var i = 0; i < 2; i++)
          {
            'site': '宠物 ${'y' * 400} $i',
            'active': [1, 0],
          },
      ],
    };
    final json = jsonEncode(report);
    expect(utf8.encode(json).length, greaterThan(4096), reason: 'what logcat used to cut');

    final lines = frameProbeLines(42, json);
    expect(lines.length, greaterThan(1));
    final pattern = RegExp(r'^DSH_FRAME_PROBE 42 (\d+)/(\d+) (.*)$', dotAll: true);
    final parts = <String>[];
    for (var i = 0; i < lines.length; i++) {
      expect(utf8.encode(lines[i]).length, lessThan(3000), reason: 'line ${i + 1}');
      expect(lines[i], isNot(contains('\n')));
      final match = pattern.firstMatch(lines[i])!;
      expect(int.parse(match[1]!), i + 1);
      expect(int.parse(match[2]!), lines.length);
      parts.add(match[3]!);
    }
    expect(parts.join(), json);
    expect(jsonDecode(parts.join()), report);
  });

  test('multi-byte text never splits inside a character', () {
    final json = jsonEncode({'site': '帧' * 3000});
    final lines = frameProbeLines(1, json, maxBytes: 500);
    for (final line in lines) {
      expect(utf8.encode(line).length, lessThan(500));
    }
    final joined = lines.map((l) => l.replaceFirst(RegExp(r'^DSH_FRAME_PROBE 1 \d+/\d+ '), '')).join();
    expect(joined, json);
  });
}
