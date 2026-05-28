import 'package:flutter/material.dart';
import 'dart:async';

import 'package:native_traffic_stats/native_traffic_stats.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  String _platformVersion = 'Unknown';
  TrafficStatsSnapshot? _snapshot;
  double _rxBytesPerSecond = 0;
  double _txBytesPerSecond = 0;
  StreamSubscription<TrafficStatsSnapshot>? _trafficSubscription;
  final _nativeTrafficStatsPlugin = NativeTrafficStats();

  @override
  void initState() {
    super.initState();
    _initPlatformState();
    _trafficSubscription = _nativeTrafficStatsPlugin
        .trafficStatsStream()
        .listen(
          _updateTrafficStats,
          onError: (_, _) {
            if (!mounted) return;
            setState(() {
              _snapshot = TrafficStatsSnapshot.unsupported();
            });
          },
        );
  }

  Future<void> _initPlatformState() async {
    String platformVersion;
    try {
      platformVersion =
          await _nativeTrafficStatsPlugin.getPlatformVersion() ??
          'Unknown platform version';
    } catch (_) {
      platformVersion = 'Failed to get platform version.';
    }

    if (!mounted) return;

    setState(() {
      _platformVersion = platformVersion;
    });
  }

  void _updateTrafficStats(TrafficStatsSnapshot snapshot) {
    final previous = _snapshot;

    if (previous != null && previous.supported && snapshot.supported) {
      final elapsedMillis = snapshot.timestampMillis - previous.timestampMillis;
      if (elapsedMillis > 0) {
        _rxBytesPerSecond =
            (snapshot.rxBytes - previous.rxBytes) * 1000 / elapsedMillis;
        _txBytesPerSecond =
            (snapshot.txBytes - previous.txBytes) * 1000 / elapsedMillis;
      }
    }

    if (!mounted) return;

    setState(() {
      _snapshot = snapshot;
    });
  }

  @override
  void dispose() {
    _trafficSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;

    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('Native traffic stats')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Running on: $_platformVersion'),
              const SizedBox(height: 24),
              if (snapshot == null)
                const Center(child: CircularProgressIndicator())
              else if (!snapshot.supported)
                const Text('TrafficStats is not supported on this platform.')
              else ...[
                _TrafficRow(
                  label: 'Download',
                  value: _formatBytes(snapshot.rxBytes),
                  rate: '${_formatBytes(_rxBytesPerSecond)}/s',
                ),
                _TrafficRow(
                  label: 'Upload',
                  value: _formatBytes(snapshot.txBytes),
                  rate: '${_formatBytes(_txBytesPerSecond)}/s',
                ),
                _TrafficRow(
                  label: 'Total',
                  value: _formatBytes(snapshot.totalBytes),
                  rate:
                      '${_formatBytes(_rxBytesPerSecond + _txBytesPerSecond)}/s',
                ),
                if (snapshot.uid != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text('UID: ${snapshot.uid}'),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatBytes(num bytes) {
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var value = bytes.toDouble();
    var unitIndex = 0;

    while (value >= 1024 && unitIndex < units.length - 1) {
      value /= 1024;
      unitIndex++;
    }

    final digits = value >= 100 || unitIndex == 0 ? 0 : 2;
    return '${value.toStringAsFixed(digits)} ${units[unitIndex]}';
  }
}

class _TrafficRow extends StatelessWidget {
  const _TrafficRow({
    required this.label,
    required this.value,
    required this.rate,
  });

  final String label;
  final String value;
  final String rate;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(label, style: textTheme.titleMedium)),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(value, style: textTheme.titleMedium),
              Text(rate, style: textTheme.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}
