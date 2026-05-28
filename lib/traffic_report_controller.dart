import 'dart:async';
import 'dart:collection';

import 'native_traffic_stats_platform_interface.dart';
import 'traffic_report_data.dart';
import 'traffic_stats_snapshot.dart';

/// TrafficStats 采样函数类型。
typedef TrafficStatsSampler = Future<TrafficStatsSnapshot> Function();

/// 基于 `TrafficStats` 的实时流量报表控制器。
///
/// 控制器会按固定间隔采样 App UID 的累计流量，并转换为下行/上行增量报表。
class TrafficReportController {
  /// 创建实时流量报表控制器。
  ///
  /// [sampleTrafficStats] 可用于测试或自定义采样来源；默认调用插件平台实现。
  TrafficReportController({
    TrafficStatsSampler? sampleTrafficStats,
    this.sampleInterval = const Duration(milliseconds: 500),
    this.retention = const Duration(hours: 24),
    this.initialWindowDuration = const Duration(minutes: 30),
    this.windowStepDuration = const Duration(minutes: 30),
  }) : _sampleTrafficStats =
           sampleTrafficStats ??
           (() => NativeTrafficStatsPlatform.instance.getTrafficStats());

  /// 全局默认控制器实例。
  static final TrafficReportController instance = TrafficReportController();

  /// TrafficStats 采样函数。
  final TrafficStatsSampler _sampleTrafficStats;

  /// 采样间隔。
  final Duration sampleInterval;

  /// 内存中保留采样点的最长时间。
  final Duration retention;

  /// 实时报表图表初始显示窗口。
  final Duration initialWindowDuration;

  /// 实时报表图表窗口扩展阶梯。
  final Duration windowStepDuration;

  final ListQueue<TrafficReportPoint> _points = ListQueue<TrafficReportPoint>();
  final StreamController<TrafficReportData> _reportController =
      StreamController<TrafficReportData>.broadcast();

  Timer? _timer;
  TrafficStatsSnapshot? _previousSnapshot;
  int _rxBytes = 0;
  int _txBytes = 0;
  int _totalBytes = 0;
  bool _isSampling = false;
  bool _isPolling = false;

  /// 实时报表数据流。
  Stream<TrafficReportData> get reportStream => _reportController.stream;

  /// 当前内存中的最新报表。
  TrafficReportData get currentReport {
    return _buildReport(_points.toList(growable: false));
  }

  /// 启动定时采样。
  void start() {
    if (_isSampling) {
      return;
    }

    _isSampling = true;
    _poll();
    _timer = Timer.periodic(sampleInterval, (_) => _poll());
  }

  /// 停止定时采样。
  void stop() {
    _timer?.cancel();
    _timer = null;
    _isSampling = false;
  }

  /// 清空已有采样点并重置累计值。
  void reset() {
    _previousSnapshot = null;
    _rxBytes = 0;
    _txBytes = 0;
    _totalBytes = 0;
    _points.clear();
    _emit();
  }

  /// 从内存采样点中截取指定时间段的报表。
  TrafficReportData getReport({
    required int startTimeMillis,
    required int endTimeMillis,
  }) {
    final points = _points
        .where(
          (point) =>
              point.timestampMillis >= startTimeMillis &&
              point.timestampMillis <= endTimeMillis,
        )
        .toList(growable: false);

    return TrafficReportData(
      startTimeMillis: startTimeMillis,
      endTimeMillis: endTimeMillis,
      generatedAtMillis: DateTime.now().millisecondsSinceEpoch,
      deviceTimeZoneOffsetMinutes: DateTime.now().timeZoneOffset.inMinutes,
      sampleIntervalMillis: sampleInterval.inMilliseconds,
      windowDurationMillis: initialWindowDuration.inMilliseconds,
      windowStepDurationMillis: windowStepDuration.inMilliseconds,
      points: points,
    );
  }

  /// 导出指定时间段的报表 Map。
  Map<String, Object?> exportReport({
    required int startTimeMillis,
    required int endTimeMillis,
  }) {
    return getReport(
      startTimeMillis: startTimeMillis,
      endTimeMillis: endTimeMillis,
    ).toMap();
  }

  Future<void> _poll() async {
    if (_isPolling) {
      return;
    }

    _isPolling = true;
    try {
      final snapshot = await _sampleTrafficStats();
      _appendSnapshot(snapshot);
    } finally {
      _isPolling = false;
    }
  }

  void _appendSnapshot(TrafficStatsSnapshot snapshot) {
    final previousSnapshot = _previousSnapshot;
    _previousSnapshot = snapshot;

    if (!snapshot.supported) {
      return;
    }

    var deltaRxBytes = 0;
    var deltaTxBytes = 0;
    if (previousSnapshot != null &&
        previousSnapshot.supported &&
        snapshot.rxBytes >= previousSnapshot.rxBytes &&
        snapshot.txBytes >= previousSnapshot.txBytes) {
      deltaRxBytes = snapshot.rxBytes - previousSnapshot.rxBytes;
      deltaTxBytes = snapshot.txBytes - previousSnapshot.txBytes;
    }
    final deltaBytes = deltaRxBytes + deltaTxBytes;

    _rxBytes += deltaRxBytes;
    _txBytes += deltaTxBytes;
    _totalBytes += deltaBytes;

    _points.add(
      TrafficReportPoint(
        timestampMillis: snapshot.timestampMillis,
        rxBytes: _rxBytes,
        txBytes: _txBytes,
        totalBytes: _totalBytes,
        deltaRxBytes: deltaRxBytes,
        deltaTxBytes: deltaTxBytes,
        deltaBytes: deltaBytes,
      ),
    );
    _prune(snapshot.timestampMillis);
    _emit();
  }

  void _prune(int nowMillis) {
    final minTimeMillis = nowMillis - retention.inMilliseconds;
    while (_points.isNotEmpty &&
        _points.first.timestampMillis < minTimeMillis) {
      _points.removeFirst();
    }
  }

  void _emit() {
    if (_reportController.isClosed) {
      return;
    }
    _reportController.add(currentReport);
  }

  TrafficReportData _buildReport(List<TrafficReportPoint> points) {
    if (points.isEmpty) {
      return TrafficReportData.empty();
    }

    return TrafficReportData(
      startTimeMillis: points.first.timestampMillis,
      endTimeMillis: points.last.timestampMillis,
      generatedAtMillis: DateTime.now().millisecondsSinceEpoch,
      deviceTimeZoneOffsetMinutes: DateTime.now().timeZoneOffset.inMinutes,
      sampleIntervalMillis: sampleInterval.inMilliseconds,
      windowDurationMillis: initialWindowDuration.inMilliseconds,
      windowStepDurationMillis: windowStepDuration.inMilliseconds,
      points: points,
    );
  }

  /// 释放控制器资源。
  void dispose() {
    stop();
    _reportController.close();
  }
}
