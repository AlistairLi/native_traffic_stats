import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'native_traffic_stats_platform_interface.dart';
import 'network_stats_report_data.dart';
import 'traffic_stats_snapshot.dart';

/// 基于 MethodChannel 的默认平台实现。
class MethodChannelNativeTrafficStats extends NativeTrafficStatsPlatform {
  /// 与原生平台通信的 MethodChannel。
  @visibleForTesting
  final methodChannel = const MethodChannel('native_traffic_stats');

  /// 获取平台版本。
  @override
  Future<String?> getPlatformVersion() async {
    final version = await methodChannel.invokeMethod<String>(
      'getPlatformVersion',
    );
    return version;
  }

  /// 获取当前 App UID 的 TrafficStats 快照。
  @override
  Future<TrafficStatsSnapshot> getTrafficStats() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return TrafficStatsSnapshot.unsupported();
    }

    final stats = await methodChannel.invokeMapMethod<Object?, Object?>(
      'getTrafficStats',
    );
    if (stats == null) {
      return TrafficStatsSnapshot.unsupported();
    }

    return TrafficStatsSnapshot.fromMap(stats);
  }

  /// 获取指定时间段的 NetworkStatsManager 历史报表。
  @override
  Future<NetworkStatsReportData> getNetworkStatsReport({
    required int startTimeMillis,
    required int endTimeMillis,
    required int bucketDurationMillis,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return NetworkStatsReportData.unsupported(
        startTimeMillis: startTimeMillis,
        endTimeMillis: endTimeMillis,
        bucketDurationMillis: bucketDurationMillis,
        error: 'NetworkStatsManager is only available on Android.',
      );
    }

    final report = await methodChannel.invokeMapMethod<Object?, Object?>(
      'getNetworkStatsReport',
      <String, Object?>{
        'startTimeMillis': startTimeMillis,
        'endTimeMillis': endTimeMillis,
        'bucketDurationMillis': bucketDurationMillis,
      },
    );
    if (report == null) {
      return NetworkStatsReportData.unsupported(
        startTimeMillis: startTimeMillis,
        endTimeMillis: endTimeMillis,
        bucketDurationMillis: bucketDurationMillis,
        error: 'NetworkStatsManager returned empty report.',
      );
    }

    return NetworkStatsReportData.fromMap(report);
  }
}
