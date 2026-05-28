import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:native_traffic_stats/native_traffic_stats.dart';

void main() {
  test(
    'TrafficReportController records realtime points by down and up bytes',
    () async {
      var index = 0;
      final snapshots = <TrafficStatsSnapshot>[
        _snapshot(timestampMillis: 1000, rxBytes: 1000, txBytes: 500),
        _snapshot(timestampMillis: 1500, rxBytes: 1300, txBytes: 650),
        _snapshot(timestampMillis: 2000, rxBytes: 1800, txBytes: 900),
      ];
      final controller = TrafficReportController(
        sampleTrafficStats: () async {
          final snapshot = snapshots[math.min(index, snapshots.length - 1)];
          index++;
          return snapshot;
        },
        sampleInterval: const Duration(milliseconds: 5),
      );

      controller.start();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      controller.stop();

      final report = controller.currentReport;
      final latestPoint = report.latestPoint;
      final changedPoint = report.points.firstWhere(
        (point) =>
            point.timestampMillis == 2000 &&
            point.deltaRxBytes == 500 &&
            point.deltaTxBytes == 250,
      );

      expect(report.points.length, greaterThanOrEqualTo(3));
      expect(latestPoint, isNotNull);
      expect(latestPoint!.rxBytes, 800);
      expect(latestPoint.txBytes, 400);
      expect(latestPoint.totalBytes, 1200);
      expect(changedPoint.deltaBytes, 750);

      final rangedReport = controller.getReport(
        startTimeMillis: 1500,
        endTimeMillis: 2000,
      );
      expect(rangedReport.points, isNotEmpty);
      expect(
        rangedReport.points.every(
          (point) =>
              point.timestampMillis >= 1500 && point.timestampMillis <= 2000,
        ),
        isTrue,
      );

      controller.dispose();
    },
  );
}

TrafficStatsSnapshot _snapshot({
  required int timestampMillis,
  required int rxBytes,
  required int txBytes,
}) {
  return TrafficStatsSnapshot(
    rxBytes: rxBytes,
    txBytes: txBytes,
    totalBytes: rxBytes + txBytes,
    timestampMillis: timestampMillis,
    supported: true,
  );
}
