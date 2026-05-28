/// `TrafficStats` 的一次采样快照。
///
/// Android 端数据来自当前 App UID 的累计收发字节数，通常从设备本次开机开始累计。
class TrafficStatsSnapshot {
  /// 创建一条 TrafficStats 快照。
  const TrafficStatsSnapshot({
    required this.rxBytes,
    required this.txBytes,
    required this.totalBytes,
    required this.timestampMillis,
    required this.supported,
    this.uid,
    this.activeNetworkType,
    this.networkStats,
  });

  /// 创建一个不支持当前平台或当前设备能力时使用的空快照。
  factory TrafficStatsSnapshot.unsupported({int? timestampMillis}) {
    return TrafficStatsSnapshot(
      rxBytes: 0,
      txBytes: 0,
      totalBytes: 0,
      timestampMillis: timestampMillis ?? DateTime.now().millisecondsSinceEpoch,
      supported: false,
      activeNetworkType: TrafficNetworkType.unknown,
      networkStats: NetworkStatsSnapshot.unsupported(),
    );
  }

  /// 从原生 MethodChannel 返回的 Map 解析 TrafficStats 快照。
  factory TrafficStatsSnapshot.fromMap(Map<Object?, Object?> map) {
    final rxBytes = _intValue(map['rxBytes']);
    final txBytes = _intValue(map['txBytes']);

    return TrafficStatsSnapshot(
      rxBytes: rxBytes,
      txBytes: txBytes,
      totalBytes: _intValue(map['totalBytes'], fallback: rxBytes + txBytes),
      timestampMillis: _intValue(
        map['timestampMillis'],
        fallback: DateTime.now().millisecondsSinceEpoch,
      ),
      supported: map['supported'] == true,
      uid: map.containsKey('uid') ? _intValue(map['uid']) : null,
      activeNetworkType: TrafficNetworkType.fromValue(map['activeNetworkType']),
      networkStats: _networkStatsValue(map['networkStats']),
    );
  }

  /// 下行累计字节数。
  final int rxBytes;

  /// 上行累计字节数。
  final int txBytes;

  /// 上下行累计总字节数。
  final int totalBytes;

  /// 采样时间，单位为毫秒时间戳。
  final int timestampMillis;

  /// 当前平台和设备是否支持该统计。
  final bool supported;

  /// 当前 App 进程所属 UID。
  final int? uid;

  /// 当前活跃网络类型，仅用于辅助判断，不代表 TrafficStats 能区分网络类型。
  final TrafficNetworkType? activeNetworkType;

  /// 同一次采样附带的今日 NetworkStatsManager 汇总数据。
  final NetworkStatsSnapshot? networkStats;

  /// 转换为可序列化 Map，便于日志、调试或上报。
  Map<String, Object?> toMap() {
    return <String, Object?>{
      'rxBytes': rxBytes,
      'txBytes': txBytes,
      'totalBytes': totalBytes,
      'timestampMillis': timestampMillis,
      'supported': supported,
      'uid': uid,
      'activeNetworkType': activeNetworkType?.value,
      'networkStats': networkStats?.toMap(),
    };
  }

  static NetworkStatsSnapshot? _networkStatsValue(Object? value) {
    if (value is Map<Object?, Object?>) {
      return NetworkStatsSnapshot.fromMap(value);
    }
    return null;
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

/// 当前活跃网络类型。
enum TrafficNetworkType {
  /// Wi-Fi 网络。
  wifi('wifi'),

  /// 蜂窝移动网络。
  mobile('mobile'),

  /// 其他网络类型。
  other('other'),

  /// 当前无活跃网络。
  none('none'),

  /// 无法识别或获取失败。
  unknown('unknown');

  /// 创建网络类型枚举。
  const TrafficNetworkType(this.value);

  /// 原生层返回的字符串值。
  final String value;

  /// 根据原生字符串解析网络类型，无法匹配时返回 [TrafficNetworkType.unknown]。
  static TrafficNetworkType fromValue(Object? value) {
    final text = value?.toString();
    for (final type in TrafficNetworkType.values) {
      if (type.value == text) {
        return type;
      }
    }
    return TrafficNetworkType.unknown;
  }
}

/// `NetworkStatsManager` 查询得到的一段时间流量汇总。
///
/// 当前主要用于 Debug 页展示“今天”的 Wi-Fi、Mobile 和总流量。
class NetworkStatsSnapshot {
  /// 创建 NetworkStatsManager 汇总快照。
  const NetworkStatsSnapshot({
    required this.supported,
    required this.startTimeMillis,
    required this.endTimeMillis,
    required this.uid,
    required this.wifi,
    required this.mobile,
    required this.total,
    this.error,
  });

  /// 创建不支持或查询失败时使用的空汇总快照。
  factory NetworkStatsSnapshot.unsupported({
    int? startTimeMillis,
    int? endTimeMillis,
    int? uid,
    String? error,
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return NetworkStatsSnapshot(
      supported: false,
      startTimeMillis: startTimeMillis ?? now,
      endTimeMillis: endTimeMillis ?? now,
      uid: uid,
      wifi: NetworkStatsBytes.zero,
      mobile: NetworkStatsBytes.zero,
      total: NetworkStatsBytes.zero,
      error: error,
    );
  }

  /// 从原生 MethodChannel 返回的 Map 解析汇总快照。
  factory NetworkStatsSnapshot.fromMap(Map<Object?, Object?> map) {
    final wifi = NetworkStatsBytes.fromMap(_mapValue(map['wifi']));
    final mobile = NetworkStatsBytes.fromMap(_mapValue(map['mobile']));

    return NetworkStatsSnapshot(
      supported: map['supported'] == true,
      startTimeMillis: TrafficStatsSnapshot._intValue(map['startTimeMillis']),
      endTimeMillis: TrafficStatsSnapshot._intValue(map['endTimeMillis']),
      uid: map.containsKey('uid')
          ? TrafficStatsSnapshot._intValue(map['uid'])
          : null,
      wifi: wifi,
      mobile: mobile,
      total: NetworkStatsBytes.fromMap(
        _mapValue(
          map['total'],
          fallback: <Object?, Object?>{
            'rxBytes': wifi.rxBytes + mobile.rxBytes,
            'txBytes': wifi.txBytes + mobile.txBytes,
            'rxPackets': wifi.rxPackets + mobile.rxPackets,
            'txPackets': wifi.txPackets + mobile.txPackets,
          },
        ),
      ),
      error: map['error'] as String?,
    );
  }

  /// 当前平台和设备是否支持该统计。
  final bool supported;

  /// 查询开始时间，单位为毫秒时间戳。
  final int startTimeMillis;

  /// 查询结束时间，单位为毫秒时间戳。
  final int endTimeMillis;

  /// 被查询的 App UID。
  final int? uid;

  /// Wi-Fi 网络下的流量汇总。
  final NetworkStatsBytes wifi;

  /// 蜂窝移动网络下的流量汇总。
  final NetworkStatsBytes mobile;

  /// Wi-Fi 与 Mobile 合并后的总流量。
  final NetworkStatsBytes total;

  /// 查询失败或不支持时的错误信息。
  final String? error;

  /// 转换为可序列化 Map。
  Map<String, Object?> toMap() {
    return <String, Object?>{
      'supported': supported,
      'startTimeMillis': startTimeMillis,
      'endTimeMillis': endTimeMillis,
      'uid': uid,
      'wifi': wifi.toMap(),
      'mobile': mobile.toMap(),
      'total': total.toMap(),
      'error': error,
    };
  }

  static Map<Object?, Object?> _mapValue(
    Object? value, {
    Map<Object?, Object?> fallback = const <Object?, Object?>{},
  }) {
    if (value is Map<Object?, Object?>) {
      return value;
    }
    return fallback;
  }
}

/// 一段网络统计中的字节数和包数。
class NetworkStatsBytes {
  /// 创建网络字节和包数统计。
  const NetworkStatsBytes({
    required this.rxBytes,
    required this.txBytes,
    required this.rxPackets,
    required this.txPackets,
  });

  /// 空统计值。
  static const zero = NetworkStatsBytes(
    rxBytes: 0,
    txBytes: 0,
    rxPackets: 0,
    txPackets: 0,
  );

  /// 从原生 MethodChannel 返回的 Map 解析字节和包数统计。
  factory NetworkStatsBytes.fromMap(Map<Object?, Object?> map) {
    return NetworkStatsBytes(
      rxBytes: TrafficStatsSnapshot._intValue(map['rxBytes']),
      txBytes: TrafficStatsSnapshot._intValue(map['txBytes']),
      rxPackets: TrafficStatsSnapshot._intValue(map['rxPackets']),
      txPackets: TrafficStatsSnapshot._intValue(map['txPackets']),
    );
  }

  /// 下行字节数。
  final int rxBytes;

  /// 上行字节数。
  final int txBytes;

  /// 下行包数。
  final int rxPackets;

  /// 上行包数。
  final int txPackets;

  /// 上下行合计字节数。
  int get totalBytes => rxBytes + txBytes;

  /// 转换为可序列化 Map。
  Map<String, Object?> toMap() {
    return <String, Object?>{
      'rxBytes': rxBytes,
      'txBytes': txBytes,
      'rxPackets': rxPackets,
      'txPackets': txPackets,
      'totalBytes': totalBytes,
    };
  }
}
