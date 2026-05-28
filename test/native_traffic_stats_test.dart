import 'package:flutter_test/flutter_test.dart';
import 'package:native_traffic_stats/native_traffic_stats.dart';
import 'package:native_traffic_stats/native_traffic_stats_platform_interface.dart';
import 'package:native_traffic_stats/native_traffic_stats_method_channel.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockNativeTrafficStatsPlatform
    with MockPlatformInterfaceMixin
    implements NativeTrafficStatsPlatform {
  @override
  Future<String?> getPlatformVersion() => Future.value('42');

  @override
  Future<TrafficStatsSnapshot> getTrafficStats() {
    return Future.value(
      const TrafficStatsSnapshot(
        rxBytes: 1024,
        txBytes: 2048,
        totalBytes: 3072,
        timestampMillis: 1000,
        supported: true,
        uid: 12345,
      ),
    );
  }

  @override
  Future<NetworkStatsReportData> getNetworkStatsReport({
    required int startTimeMillis,
    required int endTimeMillis,
    required int bucketDurationMillis,
  }) {
    return Future.value(
      NetworkStatsReportData(
        supported: true,
        startTimeMillis: startTimeMillis,
        endTimeMillis: endTimeMillis,
        generatedAtMillis: 3000,
        deviceTimeZoneOffsetMinutes: 480,
        bucketDurationMillis: bucketDurationMillis,
        uid: 12345,
        points: const <NetworkStatsReportPoint>[
          NetworkStatsReportPoint(
            startTimeMillis: 1000,
            endTimeMillis: 2000,
            timestampMillis: 2000,
            wifiRxBytes: 100,
            wifiTxBytes: 10,
            mobileRxBytes: 50,
            mobileTxBytes: 5,
          ),
        ],
      ),
    );
  }
}

void main() {
  final NativeTrafficStatsPlatform initialPlatform =
      NativeTrafficStatsPlatform.instance;

  test('$MethodChannelNativeTrafficStats is the default instance', () {
    expect(initialPlatform, isInstanceOf<MethodChannelNativeTrafficStats>());
  });

  test('getPlatformVersion', () async {
    NativeTrafficStats nativeTrafficStatsPlugin = NativeTrafficStats();
    MockNativeTrafficStatsPlatform fakePlatform =
        MockNativeTrafficStatsPlatform();
    NativeTrafficStatsPlatform.instance = fakePlatform;

    expect(await nativeTrafficStatsPlugin.getPlatformVersion(), '42');
  });

  test('getTrafficStats', () async {
    NativeTrafficStats nativeTrafficStatsPlugin = NativeTrafficStats();
    MockNativeTrafficStatsPlatform fakePlatform =
        MockNativeTrafficStatsPlatform();
    NativeTrafficStatsPlatform.instance = fakePlatform;

    final stats = await nativeTrafficStatsPlugin.getTrafficStats();

    expect(stats.supported, isTrue);
    expect(stats.rxBytes, 1024);
    expect(stats.txBytes, 2048);
    expect(stats.totalBytes, 3072);
    expect(stats.uid, 12345);
  });

  test('getNetworkStatsReport', () async {
    NativeTrafficStats nativeTrafficStatsPlugin = NativeTrafficStats();
    MockNativeTrafficStatsPlatform fakePlatform =
        MockNativeTrafficStatsPlatform();
    NativeTrafficStatsPlatform.instance = fakePlatform;

    final report = await nativeTrafficStatsPlugin.getNetworkStatsReportByMillis(
      startTimeMillis: 1000,
      endTimeMillis: 2000,
      bucketDurationMillis: 1000,
    );

    expect(report.supported, isTrue);
    expect(report.points.single.totalRxBytes, 150);
    expect(report.points.single.totalTxBytes, 15);
  });
}
