# native_traffic_stats

`native_traffic_stats` is a Flutter plugin for monitoring Android app traffic.
It exposes two data sources:

- `TrafficStats`: current app UID traffic counters, suitable for realtime polling and speed calculation.
- `NetworkStatsManager`: historical traffic reports for a specified time range, suitable for low-frequency reports.

iOS native traffic monitoring is not implemented.

## Platform Support

| Platform | Support | Notes |
| --- | --- | --- |
| Android | Supported | Uses `TrafficStats` and `NetworkStatsManager`. |
| iOS | Not implemented | APIs return unsupported data. |

## Data Semantics

### TrafficStats

`TrafficStats.getUidRxBytes()` and `TrafficStats.getUidTxBytes()` return cumulative bytes for the current app UID. On Android, these counters usually accumulate from device boot.

Use this source when you need:

- realtime UI refresh
- current upload/download speed
- short-term traffic trend based on polling deltas

The realtime chart widget is `NativeTrafficReportChart`. It displays two lines:

- `Down`: download bytes
- `Up`: upload bytes

### NetworkStatsManager

`NetworkStatsManager.queryDetailsForUid()` returns historical traffic buckets for a UID and time range. It can separate Wi-Fi and Mobile data, and it can separate rx/tx bytes.

Use this source when you need:

- report data for a specified time range
- Wi-Fi and Mobile traffic split
- upload/download split
- data that can be sent to a server and rendered later

`NetworkStatsManager` is not intended for high-frequency realtime polling. Android may update or aggregate its stats with delay, and internal bucket boundaries may be coarser than the requested bucket duration.

The report chart widget is `NativeNetworkStatsReportChart`. By default it displays hourly report buckets aligned to phone-local hour boundaries.

## Permissions

The plugin does not request dangerous Android permissions for the current app UID traffic use case.

For the current app UID:

- `TrafficStats.getUidRxBytes()` / `getUidTxBytes()` can be used without dangerous permissions.
- `NetworkStatsManager.queryDetailsForUid()` for the current UID is supported on Android 7.0+ in this plugin path.

If an app later needs to query other apps or broader device-level usage, Android usage access and additional policy review may be required. That is outside the current plugin scope.

## Usage

### Get a TrafficStats Snapshot

```dart
final nativeTrafficStats = NativeTrafficStats();
final snapshot = await nativeTrafficStats.getTrafficStats();

if (snapshot.supported) {
  print('download: ${snapshot.rxBytes}');
  print('upload: ${snapshot.txBytes}');
  print('total: ${snapshot.totalBytes}');
}
```

### Subscribe to Realtime Snapshots

```dart
final subscription = NativeTrafficStats()
    .trafficStatsStream(interval: const Duration(milliseconds: 500))
    .listen((snapshot) {
  print('download bytes: ${snapshot.rxBytes}');
  print('upload bytes: ${snapshot.txBytes}');
});
```

### Show Realtime Traffic Chart

```dart
const NativeTrafficReportChart(
  title: 'Realtime Traffic',
  height: 260,
);
```

### Query a NetworkStatsManager Report

```dart
final now = DateTime.now();
final report = await NativeTrafficStats().getNetworkStatsReport(
  startTime: now.subtract(const Duration(hours: 6)),
  endTime: now,
  bucketDuration: const Duration(hours: 1),
);

if (report.supported) {
  print('down: ${report.totalRxBytes}');
  print('up: ${report.totalTxBytes}');
  print('total: ${report.totalBytes}');
}
```

### Show NetworkStatsManager Report Chart

```dart
const NativeNetworkStatsReportChart(
  title: 'NetworkStatsManager Report',
  mode: NetworkStatsReportMode.all,
  height: 280,
);
```

## Server Reporting

Both report models expose `toMap()` so callers can upload structured report data.

For realtime `TrafficStats` reports:

```dart
final data = NativeTrafficStats().exportTrafficReport(
  startTimeMillis: startMillis,
  endTimeMillis: endMillis,
);
```

For `NetworkStatsManager` reports:

```dart
final report = await NativeTrafficStats().getNetworkStatsReportByMillis(
  startTimeMillis: startMillis,
  endTimeMillis: endMillis,
  bucketDurationMillis: const Duration(hours: 1).inMilliseconds,
);

final payload = report.toMap();
```

The payload includes device timezone offset and point timestamps, so a server can reconstruct the phone-local time axis when rendering the chart.

## Notes

- `TrafficStats` cannot distinguish Wi-Fi and Mobile traffic.
- `NetworkStatsManager` can distinguish Wi-Fi and Mobile traffic, but it is historical and may not update immediately.
- `NativeNetworkStatsReportChart` aligns its UI query range to phone-local hour boundaries by default.
- The lower-level `getNetworkStatsReport` APIs still accept arbitrary start and end times.
