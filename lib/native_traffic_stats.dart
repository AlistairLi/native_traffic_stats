import 'dart:async';

import 'native_traffic_stats_platform_interface.dart';
import 'network_stats_report_data.dart';
import 'traffic_report_controller.dart';
import 'traffic_report_data.dart';
import 'traffic_stats_snapshot.dart';

export 'network_stats_report_chart.dart';
export 'network_stats_report_data.dart';
export 'traffic_report_chart.dart';
export 'traffic_report_controller.dart';
export 'traffic_report_data.dart';
export 'traffic_stats_snapshot.dart';

/// 原生流量统计插件的统一入口。
///
/// Android 端通过 `TrafficStats` 获取当前 App UID 的实时累计流量，
/// 通过 `NetworkStatsManager` 获取指定时间段的历史流量报表。
/// iOS 原生端当前不提供实现，会返回 unsupported 数据。
class NativeTrafficStats {
  /// 获取当前平台版本，主要用于调试和插件联通性检查。
  Future<String?> getPlatformVersion() {
    return NativeTrafficStatsPlatform.instance.getPlatformVersion();
  }

  /// 获取当前 App UID 的 `TrafficStats` 快照。
  ///
  /// 返回值通常表示设备本次开机以来当前 UID 的累计下行、上行和总流量。
  /// 该接口适合高频轮询并计算实时速度。
  Future<TrafficStatsSnapshot> getTrafficStats() {
    return NativeTrafficStatsPlatform.instance.getTrafficStats();
  }

  /// 使用 `NetworkStatsManager` 查询指定时间段的历史流量报表。
  ///
  /// [startTime] 和 [endTime] 使用手机本地时间转换得到的毫秒时间戳；
  /// [bucketDuration] 不是 NetworkStatsManager 原生 API 参数，而是插件用于
  /// 将系统返回的历史统计重新拆成报表点的时间桶大小。
  /// Android 系统内部统计粒度通常较粗，默认按 1 小时报表更接近系统统计口径。
  Future<NetworkStatsReportData> getNetworkStatsReport({
    required DateTime startTime,
    required DateTime endTime,
    Duration bucketDuration = const Duration(hours: 1),
  }) {
    return getNetworkStatsReportByMillis(
      startTimeMillis: startTime.millisecondsSinceEpoch,
      endTimeMillis: endTime.millisecondsSinceEpoch,
      bucketDurationMillis: bucketDuration.inMilliseconds,
    );
  }

  /// 使用毫秒时间戳查询 `NetworkStatsManager` 历史流量报表。
  ///
  /// 调用方可以传任意开始和结束时间；报表 Widget 可能会额外做整点对齐，
  /// 但该底层 API 本身不强制时间对齐。[bucketDurationMillis] 仅控制插件输出
  /// points 的分桶大小，不会传给 Android NetworkStatsManager API。
  Future<NetworkStatsReportData> getNetworkStatsReportByMillis({
    required int startTimeMillis,
    required int endTimeMillis,
    int bucketDurationMillis = 3600000,
  }) {
    return NativeTrafficStatsPlatform.instance.getNetworkStatsReport(
      startTimeMillis: startTimeMillis,
      endTimeMillis: endTimeMillis,
      bucketDurationMillis: bucketDurationMillis,
    );
  }

  /// 启动基于 `TrafficStats` 的实时采样。
  ///
  /// 如果未传入 [controller]，会使用全局单例控制器。
  void startTrafficReportSampling({TrafficReportController? controller}) {
    (controller ?? TrafficReportController.instance).start();
  }

  /// 停止基于 `TrafficStats` 的实时采样。
  void stopTrafficReportSampling({TrafficReportController? controller}) {
    (controller ?? TrafficReportController.instance).stop();
  }

  /// 获取实时 TrafficStats 报表流。
  ///
  /// 调用后会自动启动控制器采样，流中数据可用于绘制实时下行/上行报表。
  Stream<TrafficReportData> trafficReportStream({
    TrafficReportController? trafficReportController,
  }) {
    final controller =
        trafficReportController ?? TrafficReportController.instance;
    controller.start();
    return controller.reportStream;
  }

  /// 获取当前内存中已采样的 TrafficStats 报表数据。
  TrafficReportData getCurrentTrafficReport() {
    return TrafficReportController.instance.currentReport;
  }

  /// 从当前内存采样数据中截取指定时间段的 TrafficStats 报表。
  TrafficReportData getTrafficReport({
    required DateTime startTime,
    required DateTime endTime,
  }) {
    return getTrafficReportByMillis(
      startTimeMillis: startTime.millisecondsSinceEpoch,
      endTimeMillis: endTime.millisecondsSinceEpoch,
    );
  }

  /// 使用毫秒时间戳从当前内存采样数据中截取 TrafficStats 报表。
  TrafficReportData getTrafficReportByMillis({
    required int startTimeMillis,
    required int endTimeMillis,
  }) {
    return TrafficReportController.instance.getReport(
      startTimeMillis: startTimeMillis,
      endTimeMillis: endTimeMillis,
    );
  }

  /// 导出指定时间段的 TrafficStats 报表 Map。
  ///
  /// 返回结构可直接用于上报服务端，服务端可根据时间戳和 points 还原报表。
  Map<String, Object?> exportTrafficReport({
    required int startTimeMillis,
    required int endTimeMillis,
  }) {
    return TrafficReportController.instance.exportReport(
      startTimeMillis: startTimeMillis,
      endTimeMillis: endTimeMillis,
    );
  }

  /// 按固定间隔轮询 `TrafficStats` 快照。
  ///
  /// 默认每 500ms 采样一次，适合 Debug 页实时显示当前累计流量和速度。
  Stream<TrafficStatsSnapshot> trafficStatsStream({
    Duration interval = const Duration(milliseconds: 500),
  }) {
    late final StreamController<TrafficStatsSnapshot> controller;
    Timer? timer;
    var isPolling = false;

    Future<void> poll() async {
      if (isPolling || controller.isClosed) {
        return;
      }

      isPolling = true;
      try {
        final stats = await getTrafficStats();
        if (!controller.isClosed) {
          controller.add(stats);
        }
      } catch (error, stackTrace) {
        if (!controller.isClosed) {
          controller.addError(error, stackTrace);
        }
      } finally {
        isPolling = false;
      }
    }

    controller = StreamController<TrafficStatsSnapshot>(
      onListen: () {
        poll();
        timer = Timer.periodic(interval, (_) => poll());
      },
      onCancel: () {
        timer?.cancel();
      },
    );

    return controller.stream;
  }
}
