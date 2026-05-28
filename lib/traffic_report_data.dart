/// 基于 `TrafficStats` 实时采样得到的一个报表点。
///
/// 每个点保存从控制器开始采样以来的下行、上行和总流量累计值，
/// 同时保存本次采样相对上一次采样的增量。
class TrafficReportPoint {
  /// 创建一个 TrafficStats 实时报表点。
  const TrafficReportPoint({
    required this.timestampMillis,
    required this.rxBytes,
    required this.txBytes,
    required this.totalBytes,
    required this.deltaRxBytes,
    required this.deltaTxBytes,
    required this.deltaBytes,
  });

  /// 从 Map 解析实时报表点。
  ///
  /// 兼容旧版本中的 `wifiBytes/mobileBytes` 字段，便于读取历史导出数据。
  factory TrafficReportPoint.fromMap(Map<Object?, Object?> map) {
    final rxBytes = _intValue(
      map['rxBytes'],
      fallback: _intValue(map['wifiBytes']),
    );
    final txBytes = _intValue(
      map['txBytes'],
      fallback: _intValue(map['mobileBytes']),
    );
    final totalBytes = _intValue(
      map['totalBytes'],
      fallback: rxBytes + txBytes,
    );
    final deltaRxBytes = _intValue(map['deltaRxBytes']);
    final deltaTxBytes = _intValue(map['deltaTxBytes']);
    return TrafficReportPoint(
      timestampMillis: _intValue(map['timestampMillis']),
      rxBytes: rxBytes,
      txBytes: txBytes,
      totalBytes: totalBytes,
      deltaRxBytes: deltaRxBytes,
      deltaTxBytes: deltaTxBytes,
      deltaBytes: _intValue(
        map['deltaBytes'],
        fallback: deltaRxBytes + deltaTxBytes,
      ),
    );
  }

  /// 当前采样时间，单位为毫秒时间戳。
  final int timestampMillis;

  /// 从采样开始累计的下行字节数。
  final int rxBytes;

  /// 从采样开始累计的上行字节数。
  final int txBytes;

  /// 从采样开始累计的上下行总字节数。
  final int totalBytes;

  /// 本次采样相对上一次采样的下行增量字节数。
  final int deltaRxBytes;

  /// 本次采样相对上一次采样的上行增量字节数。
  final int deltaTxBytes;

  /// 本次采样相对上一次采样的总增量字节数。
  final int deltaBytes;

  /// 转换为可序列化 Map，便于上报服务端或持久化。
  Map<String, Object?> toMap() {
    return <String, Object?>{
      'timestampMillis': timestampMillis,
      'rxBytes': rxBytes,
      'txBytes': txBytes,
      'totalBytes': totalBytes,
      'deltaRxBytes': deltaRxBytes,
      'deltaTxBytes': deltaTxBytes,
      'deltaBytes': deltaBytes,
    };
  }

  static int _intValue(Object? value, {int fallback = 0}) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return fallback;
  }
}

/// 基于 `TrafficStats` 的实时流量报表数据。
///
/// 该数据来自 App UID 累计流量的差值，适合实时曲线和短周期监控。
class TrafficReportData {
  /// 创建实时流量报表数据。
  const TrafficReportData({
    required this.startTimeMillis,
    required this.endTimeMillis,
    required this.generatedAtMillis,
    required this.deviceTimeZoneOffsetMinutes,
    required this.sampleIntervalMillis,
    required this.windowDurationMillis,
    required this.windowStepDurationMillis,
    required this.points,
  });

  /// 创建空报表，通常用于初始状态或无采样数据时。
  factory TrafficReportData.empty({
    int? startTimeMillis,
    int? endTimeMillis,
    int? generatedAtMillis,
    int? deviceTimeZoneOffsetMinutes,
    int? sampleIntervalMillis,
    int? windowDurationMillis,
    int? windowStepDurationMillis,
  }) {
    final generatedAt = DateTime.now();
    final now = generatedAt.millisecondsSinceEpoch;
    return TrafficReportData(
      startTimeMillis: startTimeMillis ?? now,
      endTimeMillis: endTimeMillis ?? now,
      generatedAtMillis: generatedAtMillis ?? now,
      deviceTimeZoneOffsetMinutes:
          deviceTimeZoneOffsetMinutes ?? generatedAt.timeZoneOffset.inMinutes,
      sampleIntervalMillis: sampleIntervalMillis ?? 500,
      windowDurationMillis:
          windowDurationMillis ?? const Duration(minutes: 30).inMilliseconds,
      windowStepDurationMillis:
          windowStepDurationMillis ??
          const Duration(minutes: 30).inMilliseconds,
      points: const <TrafficReportPoint>[],
    );
  }

  /// 从 Map 解析实时流量报表数据。
  factory TrafficReportData.fromMap(Map<Object?, Object?> map) {
    return TrafficReportData(
      startTimeMillis: TrafficReportPoint._intValue(map['startTimeMillis']),
      endTimeMillis: TrafficReportPoint._intValue(map['endTimeMillis']),
      generatedAtMillis: TrafficReportPoint._intValue(map['generatedAtMillis']),
      deviceTimeZoneOffsetMinutes: TrafficReportPoint._intValue(
        map['deviceTimeZoneOffsetMinutes'],
        fallback: DateTime.now().timeZoneOffset.inMinutes,
      ),
      sampleIntervalMillis: TrafficReportPoint._intValue(
        map['sampleIntervalMillis'],
        fallback: 500,
      ),
      windowDurationMillis: TrafficReportPoint._intValue(
        map['windowDurationMillis'],
        fallback: const Duration(minutes: 30).inMilliseconds,
      ),
      windowStepDurationMillis: TrafficReportPoint._intValue(
        map['windowStepDurationMillis'],
        fallback: const Duration(minutes: 30).inMilliseconds,
      ),
      points: _pointList(map['points']),
    );
  }

  /// 报表开始时间，单位为毫秒时间戳。
  final int startTimeMillis;

  /// 报表结束时间，单位为毫秒时间戳。
  final int endTimeMillis;

  /// 报表生成时间，单位为毫秒时间戳。
  final int generatedAtMillis;

  /// 设备当前时区相对 UTC 的分钟偏移，用于服务端还原手机本地时间轴。
  final int deviceTimeZoneOffsetMinutes;

  /// 采样间隔，单位为毫秒。
  final int sampleIntervalMillis;

  /// 图表默认显示窗口大小，单位为毫秒。
  final int windowDurationMillis;

  /// 图表窗口扩展阶梯大小，单位为毫秒。
  final int windowStepDurationMillis;

  /// 报表点列表。
  final List<TrafficReportPoint> points;

  /// 最新一个报表点。
  TrafficReportPoint? get latestPoint {
    if (points.isEmpty) {
      return null;
    }
    return points.last;
  }

  /// 转换为可序列化 Map。
  Map<String, Object?> toMap() {
    return <String, Object?>{
      'startTimeMillis': startTimeMillis,
      'endTimeMillis': endTimeMillis,
      'generatedAtMillis': generatedAtMillis,
      'deviceTimeZoneOffsetMinutes': deviceTimeZoneOffsetMinutes,
      'sampleIntervalMillis': sampleIntervalMillis,
      'windowDurationMillis': windowDurationMillis,
      'windowStepDurationMillis': windowStepDurationMillis,
      'points': points.map((point) => point.toMap()).toList(),
    };
  }

  /// 基于当前报表复制一份新数据，并替换指定字段。
  TrafficReportData copyWith({
    int? startTimeMillis,
    int? endTimeMillis,
    int? generatedAtMillis,
    int? deviceTimeZoneOffsetMinutes,
    int? sampleIntervalMillis,
    int? windowDurationMillis,
    int? windowStepDurationMillis,
    List<TrafficReportPoint>? points,
  }) {
    return TrafficReportData(
      startTimeMillis: startTimeMillis ?? this.startTimeMillis,
      endTimeMillis: endTimeMillis ?? this.endTimeMillis,
      generatedAtMillis: generatedAtMillis ?? this.generatedAtMillis,
      deviceTimeZoneOffsetMinutes:
          deviceTimeZoneOffsetMinutes ?? this.deviceTimeZoneOffsetMinutes,
      sampleIntervalMillis: sampleIntervalMillis ?? this.sampleIntervalMillis,
      windowDurationMillis: windowDurationMillis ?? this.windowDurationMillis,
      windowStepDurationMillis:
          windowStepDurationMillis ?? this.windowStepDurationMillis,
      points: points ?? this.points,
    );
  }

  static List<TrafficReportPoint> _pointList(Object? value) {
    if (value is! List) {
      return const <TrafficReportPoint>[];
    }
    return value
        .whereType<Map>()
        .map(
          (point) => TrafficReportPoint.fromMap(point.cast<Object?, Object?>()),
        )
        .toList();
  }
}
