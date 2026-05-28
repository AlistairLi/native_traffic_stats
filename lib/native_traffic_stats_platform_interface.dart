import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'native_traffic_stats_method_channel.dart';
import 'network_stats_report_data.dart';
import 'traffic_stats_snapshot.dart';

/// 原生流量统计插件的平台接口。
///
/// Flutter 层通过该接口屏蔽 MethodChannel 和平台差异。
abstract class NativeTrafficStatsPlatform extends PlatformInterface {
  /// 创建平台接口实例。
  NativeTrafficStatsPlatform() : super(token: _token);

  static final Object _token = Object();

  static NativeTrafficStatsPlatform _instance =
      MethodChannelNativeTrafficStats();

  /// 当前默认的平台实现实例。
  ///
  /// 默认使用 [MethodChannelNativeTrafficStats]。
  static NativeTrafficStatsPlatform get instance => _instance;

  /// 注册平台实现实例。
  static set instance(NativeTrafficStatsPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  /// 获取平台版本。
  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }

  /// 获取当前 App UID 的 TrafficStats 快照。
  Future<TrafficStatsSnapshot> getTrafficStats() {
    throw UnimplementedError('getTrafficStats() has not been implemented.');
  }

  /// 获取指定时间段的 NetworkStatsManager 历史报表。
  Future<NetworkStatsReportData> getNetworkStatsReport({
    required int startTimeMillis,
    required int endTimeMillis,
    required int bucketDurationMillis,
  }) {
    throw UnimplementedError(
      'getNetworkStatsReport() has not been implemented.',
    );
  }
}
