import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:native_traffic_stats/native_traffic_stats_method_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  MethodChannelNativeTrafficStats platform = MethodChannelNativeTrafficStats();
  const MethodChannel channel = MethodChannel('native_traffic_stats');

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
          if (methodCall.method == 'getTrafficStats') {
            return <String, Object?>{
              'rxBytes': 1024,
              'txBytes': 2048,
              'totalBytes': 3072,
              'timestampMillis': 1000,
              'supported': true,
              'uid': 12345,
            };
          }
          if (methodCall.method == 'getNetworkStatsReport') {
            return <String, Object?>{
              'supported': true,
              'startTimeMillis': methodCall.arguments['startTimeMillis'],
              'endTimeMillis': methodCall.arguments['endTimeMillis'],
              'generatedAtMillis': 3000,
              'deviceTimeZoneOffsetMinutes': 480,
              'bucketDurationMillis':
                  methodCall.arguments['bucketDurationMillis'],
              'uid': 12345,
              'points': <Map<String, Object?>>[
                <String, Object?>{
                  'startTimeMillis': 1000,
                  'endTimeMillis': 2000,
                  'timestampMillis': 2000,
                  'wifiRxBytes': 100,
                  'wifiTxBytes': 10,
                  'mobileRxBytes': 50,
                  'mobileTxBytes': 5,
                },
              ],
            };
          }

          return '42';
        });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('getPlatformVersion', () async {
    expect(await platform.getPlatformVersion(), '42');
  });

  test('getTrafficStats', () async {
    final stats = await platform.getTrafficStats();

    expect(stats.supported, isTrue);
    expect(stats.rxBytes, 1024);
    expect(stats.txBytes, 2048);
    expect(stats.totalBytes, 3072);
    expect(stats.timestampMillis, 1000);
    expect(stats.uid, 12345);
  });

  test('getTrafficStats returns unsupported outside Android', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

    final stats = await platform.getTrafficStats();

    expect(stats.supported, isFalse);
  });

  test('getNetworkStatsReport', () async {
    final report = await platform.getNetworkStatsReport(
      startTimeMillis: 1000,
      endTimeMillis: 2000,
      bucketDurationMillis: 1000,
    );

    expect(report.supported, isTrue);
    expect(report.points.single.wifiRxBytes, 100);
    expect(report.points.single.wifiTxBytes, 10);
    expect(report.points.single.mobileRxBytes, 50);
    expect(report.points.single.mobileTxBytes, 5);
    expect(report.points.single.totalBytes, 165);
  });

  test('getNetworkStatsReport returns unsupported outside Android', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

    final report = await platform.getNetworkStatsReport(
      startTimeMillis: 1000,
      endTimeMillis: 2000,
      bucketDurationMillis: 1000,
    );

    expect(report.supported, isFalse);
  });
}
