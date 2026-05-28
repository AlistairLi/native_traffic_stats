/// `NetworkStatsManager` 报表中的一个时间桶。
///
/// 每个点表示 [startTimeMillis] 到 [endTimeMillis] 这一段内的 Wi-Fi/Mobile
/// 下行和上行流量，而不是从报表起点开始的累计值。
class NetworkStatsReportPoint {
  /// 创建一个 NetworkStatsManager 报表点。
  const NetworkStatsReportPoint({
    required this.startTimeMillis,
    required this.endTimeMillis,
    required this.timestampMillis,
    required this.wifiRxBytes,
    required this.wifiTxBytes,
    required this.mobileRxBytes,
    required this.mobileTxBytes,
  });

  /// 从原生 MethodChannel 返回的 Map 解析报表点。
  factory NetworkStatsReportPoint.fromMap(Map<Object?, Object?> map) {
    return NetworkStatsReportPoint(
      startTimeMillis: _intValue(map['startTimeMillis']),
      endTimeMillis: _intValue(map['endTimeMillis']),
      timestampMillis: _intValue(map['timestampMillis']),
      wifiRxBytes: _intValue(map['wifiRxBytes']),
      wifiTxBytes: _intValue(map['wifiTxBytes']),
      mobileRxBytes: _intValue(map['mobileRxBytes']),
      mobileTxBytes: _intValue(map['mobileTxBytes']),
    );
  }

  /// 当前时间桶开始时间，单位为毫秒时间戳。
  final int startTimeMillis;

  /// 当前时间桶结束时间，单位为毫秒时间戳。
  final int endTimeMillis;

  /// 当前点用于绘制的时间戳，通常等于 [endTimeMillis]。
  final int timestampMillis;

  /// Wi-Fi 下行字节数。
  final int wifiRxBytes;

  /// Wi-Fi 上行字节数。
  final int wifiTxBytes;

  /// Mobile 下行字节数。
  final int mobileRxBytes;

  /// Mobile 上行字节数。
  final int mobileTxBytes;

  /// Wi-Fi 上下行合计字节数。
  int get wifiBytes => wifiRxBytes + wifiTxBytes;

  /// Mobile 上下行合计字节数。
  int get mobileBytes => mobileRxBytes + mobileTxBytes;

  /// Wi-Fi 与 Mobile 的下行合计字节数。
  int get totalRxBytes => wifiRxBytes + mobileRxBytes;

  /// Wi-Fi 与 Mobile 的上行合计字节数。
  int get totalTxBytes => wifiTxBytes + mobileTxBytes;

  /// Wi-Fi 与 Mobile 的上下行总字节数。
  int get totalBytes => totalRxBytes + totalTxBytes;

  /// 转换为可序列化 Map，便于服务端还原报表。
  Map<String, Object?> toMap() {
    return <String, Object?>{
      'startTimeMillis': startTimeMillis,
      'endTimeMillis': endTimeMillis,
      'timestampMillis': timestampMillis,
      'wifiRxBytes': wifiRxBytes,
      'wifiTxBytes': wifiTxBytes,
      'wifiBytes': wifiBytes,
      'mobileRxBytes': mobileRxBytes,
      'mobileTxBytes': mobileTxBytes,
      'mobileBytes': mobileBytes,
      'totalRxBytes': totalRxBytes,
      'totalTxBytes': totalTxBytes,
      'totalBytes': totalBytes,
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

/// `NetworkStatsManager` 历史流量报表数据。
///
/// 适合用于指定时间段的历史报表，不适合作为高频实时速度来源。
class NetworkStatsReportData {
  /// 创建 NetworkStatsManager 报表数据。
  const NetworkStatsReportData({
    required this.supported,
    required this.startTimeMillis,
    required this.endTimeMillis,
    required this.generatedAtMillis,
    required this.deviceTimeZoneOffsetMinutes,
    required this.bucketDurationMillis,
    required this.uid,
    required this.points,
    this.error,
  });

  /// 创建不支持或查询失败时使用的空报表。
  factory NetworkStatsReportData.unsupported({
    required int startTimeMillis,
    required int endTimeMillis,
    int? bucketDurationMillis,
    int? generatedAtMillis,
    int? deviceTimeZoneOffsetMinutes,
    int? uid,
    String? error,
  }) {
    final generatedAt = DateTime.now();
    return NetworkStatsReportData(
      supported: false,
      startTimeMillis: startTimeMillis,
      endTimeMillis: endTimeMillis,
      generatedAtMillis:
          generatedAtMillis ?? generatedAt.millisecondsSinceEpoch,
      deviceTimeZoneOffsetMinutes:
          deviceTimeZoneOffsetMinutes ?? generatedAt.timeZoneOffset.inMinutes,
      bucketDurationMillis:
          bucketDurationMillis ?? const Duration(hours: 1).inMilliseconds,
      uid: uid,
      points: const <NetworkStatsReportPoint>[],
      error: error,
    );
  }

  /// 从原生 MethodChannel 返回的 Map 解析报表数据。
  factory NetworkStatsReportData.fromMap(Map<Object?, Object?> map) {
    return NetworkStatsReportData(
      supported: map['supported'] == true,
      startTimeMillis: NetworkStatsReportPoint._intValue(
        map['startTimeMillis'],
      ),
      endTimeMillis: NetworkStatsReportPoint._intValue(map['endTimeMillis']),
      generatedAtMillis: NetworkStatsReportPoint._intValue(
        map['generatedAtMillis'],
        fallback: DateTime.now().millisecondsSinceEpoch,
      ),
      deviceTimeZoneOffsetMinutes: NetworkStatsReportPoint._intValue(
        map['deviceTimeZoneOffsetMinutes'],
        fallback: DateTime.now().timeZoneOffset.inMinutes,
      ),
      bucketDurationMillis: NetworkStatsReportPoint._intValue(
        map['bucketDurationMillis'],
        fallback: const Duration(hours: 1).inMilliseconds,
      ),
      uid: map.containsKey('uid')
          ? NetworkStatsReportPoint._intValue(map['uid'])
          : null,
      points: _pointList(map['points']),
      error: map['error'] as String?,
    );
  }

  /// 当前平台和设备是否支持 NetworkStatsManager 报表。
  final bool supported;

  /// 报表查询开始时间，单位为毫秒时间戳。
  final int startTimeMillis;

  /// 报表查询结束时间，单位为毫秒时间戳。
  final int endTimeMillis;

  /// 报表生成时间，单位为毫秒时间戳。
  final int generatedAtMillis;

  /// 设备当前时区相对 UTC 的分钟偏移，用于服务端还原手机本地时间轴。
  final int deviceTimeZoneOffsetMinutes;

  /// 插件输出报表 points 时使用的时间桶大小，单位为毫秒。
  ///
  /// 该值不是 Android NetworkStatsManager 原生 API 参数。
  final int bucketDurationMillis;

  /// 被查询的 App UID。
  final int? uid;

  /// 报表点列表。
  final List<NetworkStatsReportPoint> points;

  /// 查询失败或不支持时的错误信息。
  final String? error;

  /// 最新一个报表点。
  NetworkStatsReportPoint? get latestPoint {
    if (points.isEmpty) {
      return null;
    }
    return points.last;
  }

  /// 报表范围内 Wi-Fi 下行合计字节数。
  int get wifiRxBytes =>
      points.fold<int>(0, (total, point) => total + point.wifiRxBytes);

  /// 报表范围内 Wi-Fi 上行合计字节数。
  int get wifiTxBytes =>
      points.fold<int>(0, (total, point) => total + point.wifiTxBytes);

  /// 报表范围内 Mobile 下行合计字节数。
  int get mobileRxBytes =>
      points.fold<int>(0, (total, point) => total + point.mobileRxBytes);

  /// 报表范围内 Mobile 上行合计字节数。
  int get mobileTxBytes =>
      points.fold<int>(0, (total, point) => total + point.mobileTxBytes);

  /// 报表范围内总下行字节数。
  int get totalRxBytes => wifiRxBytes + mobileRxBytes;

  /// 报表范围内总上行字节数。
  int get totalTxBytes => wifiTxBytes + mobileTxBytes;

  /// 报表范围内上下行总字节数。
  int get totalBytes => totalRxBytes + totalTxBytes;

  /// 转换为可序列化 Map，便于上报服务端或持久化。
  Map<String, Object?> toMap() {
    return <String, Object?>{
      'supported': supported,
      'startTimeMillis': startTimeMillis,
      'endTimeMillis': endTimeMillis,
      'generatedAtMillis': generatedAtMillis,
      'deviceTimeZoneOffsetMinutes': deviceTimeZoneOffsetMinutes,
      'bucketDurationMillis': bucketDurationMillis,
      'uid': uid,
      'wifiRxBytes': wifiRxBytes,
      'wifiTxBytes': wifiTxBytes,
      'mobileRxBytes': mobileRxBytes,
      'mobileTxBytes': mobileTxBytes,
      'totalRxBytes': totalRxBytes,
      'totalTxBytes': totalTxBytes,
      'totalBytes': totalBytes,
      'points': points.map((point) => point.toMap()).toList(),
      'error': error,
    };
  }

  static List<NetworkStatsReportPoint> _pointList(Object? value) {
    if (value is! List) {
      return const <NetworkStatsReportPoint>[];
    }
    return value
        .whereType<Map>()
        .map(
          (point) =>
              NetworkStatsReportPoint.fromMap(point.cast<Object?, Object?>()),
        )
        .toList();
  }
}
