import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'native_traffic_stats.dart';

/// NetworkStatsManager 报表的绘制模式。
enum NetworkStatsReportMode {
  /// 只展示总下行和总上行。
  total,

  /// 只展示 Wi-Fi 下行和上行。
  wifi,

  /// 只展示 Mobile 下行和上行。
  mobile,

  /// 同时展示 Wi-Fi、Mobile、Total 的下行和上行。
  all,
}

/// 基于 `NetworkStatsManager` 历史数据绘制的流量报表 Widget。
///
/// 默认按整点小时查询和绘制，适合查看低频历史报表，不适合作为实时速度曲线。
class NativeNetworkStatsReportChart extends StatefulWidget {
  /// 创建 NetworkStatsManager 历史流量报表 Widget。
  const NativeNetworkStatsReportChart({
    super.key,
    this.nativeTrafficStats,
    this.initialStartTime,
    this.initialEndTime,
    this.bucketDuration = const Duration(hours: 1),
    this.timeOptions,
    this.mode = NetworkStatsReportMode.total,
    this.height = 260,
    this.title = 'NetworkStatsManager Report',
    this.xAxisTickCount = 5,
    this.backgroundColor = const Color(0x14111111),
    this.rxColor = const Color(0xFF3BA7FF),
    this.txColor = const Color(0xFFFFA726),
    this.wifiColor = const Color(0xFF42A5F5),
    this.mobileColor = const Color(0xFFAB47BC),
    this.totalColor = const Color(0xFF66BB6A),
    this.textColor = Colors.white,
    this.subtleTextColor = const Color(0xB3FFFFFF),
  });

  /// 插件入口实例；为空时内部创建默认实例。
  final NativeTrafficStats? nativeTrafficStats;

  /// 初始查询开始时间；Widget 会向下对齐到整点。
  final DateTime? initialStartTime;

  /// 初始查询结束时间；Widget 会向下对齐到整点。
  final DateTime? initialEndTime;

  /// 报表时间桶大小，默认 1 小时。
  final Duration bucketDuration;

  /// 可选时间范围列表，例如 1 小时、2 小时、6 小时。
  final List<Duration>? timeOptions;

  /// 报表绘制模式。
  final NetworkStatsReportMode mode;

  /// Widget 总高度。
  final double height;

  /// 报表标题。
  final String title;

  /// 横轴刻度数量；小时模式下会优先按整点刻度绘制。
  final int xAxisTickCount;

  /// 报表背景色。
  final Color backgroundColor;

  /// 下行曲线颜色。
  final Color rxColor;

  /// 上行曲线颜色。
  final Color txColor;

  /// Wi-Fi 曲线颜色。
  final Color wifiColor;

  /// Mobile 曲线颜色。
  final Color mobileColor;

  /// Total 曲线颜色。
  final Color totalColor;

  /// 主要文本颜色。
  final Color textColor;

  /// 次级文本和网格线颜色。
  final Color subtleTextColor;

  @override
  State<NativeNetworkStatsReportChart> createState() =>
      _NativeNetworkStatsReportChartState();
}

class _NativeNetworkStatsReportChartState
    extends State<NativeNetworkStatsReportChart> {
  late DateTime _endTime;
  late DateTime _startTime;
  late final List<Duration> _timeOptions =
      widget.timeOptions ?? _defaultTimeOptions;

  NetworkStatsReportData? _report;
  Object? _error;
  bool _loading = false;
  bool _showStartOptions = false;
  bool _showEndOptions = false;

  static const List<Duration> _defaultTimeOptions = <Duration>[
    Duration(hours: 1),
    Duration(hours: 2),
    Duration(hours: 3),
    Duration(hours: 6),
    Duration(hours: 12),
    Duration(days: 1),
    Duration(days: 3),
    Duration(days: 7),
  ];

  @override
  void initState() {
    super.initState();
    _endTime = _floorToHour(widget.initialEndTime ?? DateTime.now());
    _startTime = _floorToHour(
      widget.initialStartTime ?? _endTime.subtract(_timeOptions.first),
    );
    _loadReport();
  }

  Future<void> _loadReport() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final report = await (widget.nativeTrafficStats ?? NativeTrafficStats())
          .getNetworkStatsReport(
            startTime: _startTime,
            endTime: _endTime,
            bucketDuration: widget.bucketDuration,
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _report = report;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error;
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    return Container(
      width: double.infinity,
      height: widget.height,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: widget.backgroundColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  style: TextStyle(
                    color: widget.textColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_loading)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: widget.subtleTextColor,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          _RangeControls(
            startTime: _startTime,
            endTime: _endTime,
            timeOptions: _timeOptions,
            textColor: widget.subtleTextColor,
            showStartOptions: _showStartOptions,
            showEndOptions: _showEndOptions,
            onRefresh: _loadReport,
            onToggleStartOptions: () {
              setState(() {
                _showStartOptions = !_showStartOptions;
                _showEndOptions = false;
              });
            },
            onToggleEndOptions: () {
              setState(() {
                _showEndOptions = !_showEndOptions;
                _showStartOptions = false;
              });
            },
            onRangeChanged: (startTime, endTime) {
              final alignedEndTime = _floorToHour(endTime);
              final alignedStartTime = _floorToHour(startTime);
              setState(() {
                _startTime = alignedStartTime;
                _endTime = alignedEndTime;
                _showStartOptions = false;
                _showEndOptions = false;
              });
              _loadReport();
            },
          ),
          const SizedBox(height: 8),
          _Legend(mode: widget.mode, widget: widget),
          const SizedBox(height: 10),
          Flexible(
            child: CustomPaint(
              painter: _NetworkStatsReportChartPainter(
                report: report,
                mode: widget.mode,
                xAxisTickCount: widget.xAxisTickCount,
                bucketDuration: widget.bucketDuration,
                rxColor: widget.rxColor,
                txColor: widget.txColor,
                wifiColor: widget.wifiColor,
                mobileColor: widget.mobileColor,
                totalColor: widget.totalColor,
                gridColor: widget.subtleTextColor.withValues(alpha: 0.18),
                labelColor: widget.subtleTextColor,
              ),
              child: _emptyState(report),
            ),
          ),
          const SizedBox(height: 8),
          _Footer(
            report: report,
            error: _error,
            textColor: widget.subtleTextColor,
          ),
        ],
      ),
    );
  }

  Widget _emptyState(NetworkStatsReportData? report) {
    final hasNonZeroData =
        report?.points.any((point) => point.totalBytes > 0) ?? false;
    if (_loading ||
        (report != null &&
            report.supported &&
            report.points.isNotEmpty &&
            hasNonZeroData)) {
      return const SizedBox.expand();
    }

    final message =
        _error?.toString() ??
        report?.error ??
        (report != null && report.supported && report.points.isNotEmpty
            ? 'No traffic data in this time range.'
            : 'No NetworkStatsManager report data.');
    return Center(
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(color: widget.subtleTextColor, fontSize: 12),
      ),
    );
  }
}

class _RangeControls extends StatelessWidget {
  const _RangeControls({
    required this.startTime,
    required this.endTime,
    required this.timeOptions,
    required this.textColor,
    required this.showStartOptions,
    required this.showEndOptions,
    required this.onRefresh,
    required this.onToggleStartOptions,
    required this.onToggleEndOptions,
    required this.onRangeChanged,
  });

  final DateTime startTime;
  final DateTime endTime;
  final List<Duration> timeOptions;
  final Color textColor;
  final bool showStartOptions;
  final bool showEndOptions;
  final VoidCallback onRefresh;
  final VoidCallback onToggleStartOptions;
  final VoidCallback onToggleEndOptions;
  final void Function(DateTime startTime, DateTime endTime) onRangeChanged;

  @override
  Widget build(BuildContext context) {
    final currentDuration = endTime.difference(startTime);
    final selectedDuration = _closestDuration(currentDuration);
    final selectedEndDuration = _closestDuration(
      _floorToHour(DateTime.now()).difference(endTime),
      allowZero: true,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _InlineSelectButton(
                label: 'Start',
                valueText: _formatDuration(selectedDuration),
                textColor: textColor,
                expanded: showStartOptions,
                onTap: onToggleStartOptions,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _InlineSelectButton(
                label: 'End',
                valueText: _formatDuration(selectedEndDuration),
                textColor: textColor,
                expanded: showEndOptions,
                onTap: onToggleEndOptions,
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 34,
              height: 30,
              child: IconButton(
                padding: EdgeInsets.zero,
                iconSize: 18,
                color: textColor,
                tooltip: 'Refresh',
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh),
              ),
            ),
          ],
        ),
        if (showStartOptions) ...[
          const SizedBox(height: 6),
          _InlineOptions(
            options: timeOptions,
            textColor: textColor,
            selectedDuration: selectedDuration,
            onSelected: (duration) {
              onRangeChanged(
                _floorToHour(endTime.subtract(duration)),
                _floorToHour(endTime),
              );
            },
          ),
        ] else if (showEndOptions) ...[
          const SizedBox(height: 6),
          _InlineOptions(
            options: <Duration>[Duration.zero, ...timeOptions],
            textColor: textColor,
            selectedDuration: selectedEndDuration,
            onSelected: (endOffset) {
              final selectedEndTime = _floorToHour(
                DateTime.now().subtract(endOffset),
              );
              var selectedStartTime = selectedEndTime.subtract(
                selectedDuration,
              );
              if (selectedStartTime.isAfter(selectedEndTime)) {
                selectedStartTime = selectedEndTime.subtract(timeOptions.first);
              }
              onRangeChanged(_floorToHour(selectedStartTime), selectedEndTime);
            },
          ),
        ],
      ],
    );
  }

  Duration _closestDuration(
    Duration currentDuration, {
    bool allowZero = false,
  }) {
    if (allowZero &&
        currentDuration.inMilliseconds.abs() <
            const Duration(minutes: 1).inMilliseconds) {
      return Duration.zero;
    }
    var closest = timeOptions.first;
    final options = allowZero
        ? <Duration>[Duration.zero, ...timeOptions]
        : timeOptions;
    closest = options.first;
    var closestDiff = (currentDuration.inMilliseconds - closest.inMilliseconds)
        .abs();
    for (final option in options.skip(1)) {
      final diff = (currentDuration.inMilliseconds - option.inMilliseconds)
          .abs();
      if (diff < closestDiff) {
        closest = option;
        closestDiff = diff;
      }
    }
    return closest;
  }
}

class _InlineSelectButton extends StatelessWidget {
  const _InlineSelectButton({
    required this.label,
    required this.valueText,
    required this.textColor,
    required this.expanded,
    required this.onTap,
  });

  final String label;
  final String valueText;
  final Color textColor;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: textColor.withValues(alpha: 0.28)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '$label: $valueText',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: textColor, fontSize: 12),
              ),
            ),
            Icon(
              expanded ? Icons.expand_less : Icons.expand_more,
              color: textColor,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineOptions extends StatelessWidget {
  const _InlineOptions({
    required this.options,
    required this.textColor,
    required this.selectedDuration,
    required this.onSelected,
  });

  final List<Duration> options;
  final Color textColor;
  final Duration selectedDuration;
  final ValueChanged<Duration> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: options.map((duration) {
        final selected = duration == selectedDuration;
        return InkWell(
          onTap: () => onSelected(duration),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: selected
                  ? textColor.withValues(alpha: 0.2)
                  : textColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              _formatDuration(duration),
              style: TextStyle(color: textColor, fontSize: 11),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _NetworkStatsReportChartPainter extends CustomPainter {
  const _NetworkStatsReportChartPainter({
    required this.report,
    required this.mode,
    required this.xAxisTickCount,
    required this.bucketDuration,
    required this.rxColor,
    required this.txColor,
    required this.wifiColor,
    required this.mobileColor,
    required this.totalColor,
    required this.gridColor,
    required this.labelColor,
  });

  final NetworkStatsReportData? report;
  final NetworkStatsReportMode mode;
  final int xAxisTickCount;
  final Duration bucketDuration;
  final Color rxColor;
  final Color txColor;
  final Color wifiColor;
  final Color mobileColor;
  final Color totalColor;
  final Color gridColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    final report = this.report;
    final points = report?.points ?? const <NetworkStatsReportPoint>[];
    if (report == null ||
        !report.supported ||
        points.isEmpty ||
        points.every((point) => point.totalBytes == 0) ||
        size.width <= 0 ||
        size.height <= 0) {
      return;
    }

    const leftPadding = 42.0;
    const bottomPadding = 30.0;
    const topPadding = 8.0;
    const rightPadding = 8.0;
    final chartRect = Rect.fromLTWH(
      leftPadding,
      topPadding,
      math.max(1, size.width - leftPadding - rightPadding),
      math.max(1, size.height - topPadding - bottomPadding),
    );
    final series = _seriesForMode();
    final maxBytes = math.max(
      1,
      points.fold<int>(
        0,
        (maxValue, point) => math.max(
          maxValue,
          series.fold<int>(
            0,
            (seriesMax, item) => math.max(seriesMax, item.valueOf(point)),
          ),
        ),
      ),
    );

    _drawGrid(canvas, chartRect, maxBytes);
    _drawTimeAxis(
      canvas,
      chartRect,
      report.startTimeMillis,
      _axisEndTimeMillis(report),
    );
    for (final item in series) {
      _drawLine(
        canvas,
        chartRect,
        points,
        report.startTimeMillis,
        _axisEndTimeMillis(report),
        maxBytes,
        item.valueOf,
        item.color,
        dashPattern: item.dashPattern,
      );
    }
  }

  List<_Series> _seriesForMode() {
    switch (mode) {
      case NetworkStatsReportMode.total:
        return <_Series>[
          _Series((point) => point.totalRxBytes, rxColor, const <double>[8, 4]),
          _Series((point) => point.totalTxBytes, txColor, null),
        ];
      case NetworkStatsReportMode.wifi:
        return <_Series>[
          _Series((point) => point.wifiRxBytes, rxColor, const <double>[8, 4]),
          _Series((point) => point.wifiTxBytes, txColor, null),
        ];
      case NetworkStatsReportMode.mobile:
        return <_Series>[
          _Series((point) => point.mobileRxBytes, rxColor, const <double>[
            8,
            4,
          ]),
          _Series((point) => point.mobileTxBytes, txColor, null),
        ];
      case NetworkStatsReportMode.all:
        return <_Series>[
          _Series((point) => point.wifiRxBytes, wifiColor, const <double>[
            8,
            4,
          ]),
          _Series((point) => point.wifiTxBytes, wifiColor, null),
          _Series((point) => point.mobileRxBytes, mobileColor, const <double>[
            3,
            4,
          ]),
          _Series((point) => point.mobileTxBytes, mobileColor, null),
          _Series((point) => point.totalRxBytes, totalColor, const <double>[
            10,
            5,
          ]),
          _Series((point) => point.totalTxBytes, totalColor, null),
        ];
    }
  }

  int _axisEndTimeMillis(NetworkStatsReportData report) {
    return report.endTimeMillis + bucketDuration.inMilliseconds;
  }

  void _drawGrid(Canvas canvas, Rect rect, int maxBytes) {
    final paint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    final textPainter = TextPainter(textDirection: TextDirection.ltr);
    for (var i = 0; i <= 3; i++) {
      final y = rect.top + rect.height * i / 3;
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), paint);
      final value = maxBytes * (3 - i) / 3;
      textPainter.text = TextSpan(
        text: _formatBytes(value),
        style: TextStyle(color: labelColor, fontSize: 10),
      );
      textPainter.layout(maxWidth: rect.left - 6);
      textPainter.paint(
        canvas,
        Offset(rect.left - textPainter.width - 6, y - textPainter.height / 2),
      );
    }
  }

  void _drawTimeAxis(
    Canvas canvas,
    Rect rect,
    int startTimeMillis,
    int endTimeMillis,
  ) {
    final paint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    final textPainter = TextPainter(textDirection: TextDirection.ltr);
    final duration = math.max(1, endTimeMillis - startTimeMillis);
    final hourlyTickMillis = _hourlyTickMillis(duration);

    if (hourlyTickMillis != null) {
      for (
        var timestampMillis = startTimeMillis;
        timestampMillis <= endTimeMillis;
        timestampMillis += hourlyTickMillis
      ) {
        final ratio = (timestampMillis - startTimeMillis) / duration;
        _drawTimeTick(canvas, rect, paint, textPainter, ratio, timestampMillis);
      }
      return;
    }

    final tickCount = math.max(2, xAxisTickCount);
    for (var i = 0; i < tickCount; i++) {
      final ratio = i / (tickCount - 1);
      final timestampMillis = startTimeMillis + (duration * ratio).round();
      _drawTimeTick(canvas, rect, paint, textPainter, ratio, timestampMillis);
    }
  }

  int? _hourlyTickMillis(int durationMillis) {
    if (bucketDuration.inMilliseconds !=
        const Duration(hours: 1).inMilliseconds) {
      return null;
    }
    final hours = (durationMillis / const Duration(hours: 1).inMilliseconds)
        .ceil()
        .clamp(1, 1000000);
    final maxHourTicks = math.max(12, xAxisTickCount);
    final stepHours = math.max(1, (hours / maxHourTicks).ceil());
    return Duration(hours: stepHours).inMilliseconds;
  }

  void _drawTimeTick(
    Canvas canvas,
    Rect rect,
    Paint paint,
    TextPainter textPainter,
    double ratio,
    int timestampMillis,
  ) {
    final x = rect.left + rect.width * ratio;
    canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), paint);
    textPainter.text = TextSpan(
      text: _formatLocalTime(timestampMillis),
      style: TextStyle(color: labelColor, fontSize: 10),
    );
    textPainter.layout(maxWidth: 48);
    final dx = (x - textPainter.width / 2).clamp(
      rect.left,
      rect.right - textPainter.width,
    );
    textPainter.paint(canvas, Offset(dx, rect.bottom + 6));
  }

  void _drawLine(
    Canvas canvas,
    Rect rect,
    List<NetworkStatsReportPoint> points,
    int startTimeMillis,
    int endTimeMillis,
    int maxBytes,
    int Function(NetworkStatsReportPoint point) valueOf,
    Color color, {
    List<double>? dashPattern,
  }) {
    final path = Path();
    final duration = math.max(1, endTimeMillis - startTimeMillis);
    Offset? firstPoint;
    Offset? lastPoint;
    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final x =
          rect.left +
          (point.timestampMillis - startTimeMillis) / duration * rect.width;
      final y = rect.bottom - valueOf(point) / maxBytes * rect.height;
      final offset = Offset(x, y);
      firstPoint ??= offset;
      lastPoint = offset;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      dashPattern == null ? path : _dashPath(path, dashPattern),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    if (firstPoint != null && firstPoint == lastPoint) {
      canvas.drawCircle(firstPoint, 3, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _NetworkStatsReportChartPainter oldDelegate) {
    return oldDelegate.report != report ||
        oldDelegate.mode != mode ||
        oldDelegate.xAxisTickCount != xAxisTickCount ||
        oldDelegate.rxColor != rxColor ||
        oldDelegate.txColor != txColor ||
        oldDelegate.wifiColor != wifiColor ||
        oldDelegate.mobileColor != mobileColor ||
        oldDelegate.totalColor != totalColor ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.labelColor != labelColor;
  }
}

class _Series {
  const _Series(this.valueOf, this.color, this.dashPattern);

  final int Function(NetworkStatsReportPoint point) valueOf;
  final Color color;
  final List<double>? dashPattern;
}

class _Legend extends StatelessWidget {
  const _Legend({required this.mode, required this.widget});

  final NetworkStatsReportMode mode;
  final NativeNetworkStatsReportChart widget;

  @override
  Widget build(BuildContext context) {
    final items = switch (mode) {
      NetworkStatsReportMode.total => <_LegendEntry>[
        _LegendEntry('Down', widget.rxColor, true),
        _LegendEntry('Up', widget.txColor, false),
      ],
      NetworkStatsReportMode.wifi => <_LegendEntry>[
        _LegendEntry('Wi-Fi Down', widget.rxColor, true),
        _LegendEntry('Wi-Fi Up', widget.txColor, false),
      ],
      NetworkStatsReportMode.mobile => <_LegendEntry>[
        _LegendEntry('Mobile Down', widget.rxColor, true),
        _LegendEntry('Mobile Up', widget.txColor, false),
      ],
      NetworkStatsReportMode.all => <_LegendEntry>[
        _LegendEntry('Wi-Fi Down', widget.wifiColor, true),
        _LegendEntry('Wi-Fi Up', widget.wifiColor, false),
        _LegendEntry('Mobile Down', widget.mobileColor, true),
        _LegendEntry('Mobile Up', widget.mobileColor, false),
        _LegendEntry('Total Down', widget.totalColor, true),
        _LegendEntry('Total Up', widget.totalColor, false),
      ],
    };
    return Wrap(
      spacing: 10,
      runSpacing: 4,
      children: items
          .map(
            (item) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 12, height: 2, color: item.color),
                if (item.dashed)
                  Padding(
                    padding: const EdgeInsets.only(left: 2),
                    child: Container(width: 4, height: 2, color: item.color),
                  ),
                const SizedBox(width: 4),
                Text(
                  item.label,
                  style: TextStyle(color: widget.subtleTextColor, fontSize: 11),
                ),
              ],
            ),
          )
          .toList(),
    );
  }
}

class _LegendEntry {
  const _LegendEntry(this.label, this.color, this.dashed);

  final String label;
  final Color color;
  final bool dashed;
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.report,
    required this.error,
    required this.textColor,
  });

  final NetworkStatsReportData? report;
  final Object? error;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final currentReport = report;
    final text =
        error?.toString() ??
        currentReport?.error ??
        (currentReport == null || currentReport.points.isEmpty
            ? 'No report data yet'
            : 'Range Down ${_formatBytes(currentReport.totalRxBytes)}  |  Range Up ${_formatBytes(currentReport.totalTxBytes)}  |  Total ${_formatBytes(currentReport.totalBytes)}');
    return Text(text, style: TextStyle(color: textColor, fontSize: 12));
  }
}

Path _dashPath(Path source, List<double> dashPattern) {
  if (dashPattern.isEmpty) {
    return source;
  }

  final destination = Path();
  for (final metric in source.computeMetrics()) {
    var distance = 0.0;
    var drawSegment = true;
    var patternIndex = 0;
    while (distance < metric.length) {
      final length = dashPattern[patternIndex % dashPattern.length];
      final nextDistance = math.min(distance + length, metric.length);
      if (drawSegment) {
        destination.addPath(
          metric.extractPath(distance, nextDistance),
          Offset.zero,
        );
      }
      distance = nextDistance;
      drawSegment = !drawSegment;
      patternIndex++;
    }
  }
  return destination;
}

String _formatLocalTime(int timestampMillis) {
  final time = DateTime.fromMillisecondsSinceEpoch(timestampMillis);
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

DateTime _floorToHour(DateTime time) {
  return DateTime(time.year, time.month, time.day, time.hour);
}

String _formatDuration(Duration duration) {
  if (duration == Duration.zero) {
    return 'Current hour';
  }
  if (duration.inDays >= 1) {
    return '${duration.inDays}d ago';
  }
  if (duration.inHours >= 1) {
    return '${duration.inHours}h ago';
  }
  return '${duration.inMinutes}m ago';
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
