import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'traffic_report_controller.dart';
import 'traffic_report_data.dart';

/// 基于 `TrafficStats` 实时采样数据绘制的流量报表 Widget。
///
/// 图表展示下行和上行两条曲线，适合实时监控当前 App UID 的流量变化。
class NativeTrafficReportChart extends StatefulWidget {
  /// 创建实时 TrafficStats 流量报表 Widget。
  const NativeTrafficReportChart({
    super.key,
    this.controller,
    this.height = 220,
    this.title = 'Traffic Report',
    this.showLegend = true,
    this.showLatestValues = true,
    this.autoStart = true,
    this.initialWindowDuration = const Duration(minutes: 30),
    this.windowStepDuration = const Duration(minutes: 30),
    this.maxWindowDuration,
    this.xAxisTickCount = 5,
    this.separateOverlappingLines = true,
    this.downColor,
    this.upColor,
    this.backgroundColor = const Color(0x14111111),
    this.wifiColor = const Color(0xFF3BA7FF),
    this.mobileColor = const Color(0xFFFFA726),
    this.totalColor = const Color(0xFF66BB6A),
    this.textColor = Colors.white,
    this.subtleTextColor = const Color(0xB3FFFFFF),
  });

  /// 使用的报表控制器；为空时使用全局单例控制器。
  final TrafficReportController? controller;

  /// Widget 总高度。
  final double height;

  /// 报表标题。
  final String title;

  /// 是否显示图例。
  final bool showLegend;

  /// 是否显示底部最新累计值。
  final bool showLatestValues;

  /// Widget 初始化时是否自动启动采样。
  final bool autoStart;

  /// 横轴初始显示窗口。
  final Duration initialWindowDuration;

  /// 横轴自动扩展时的阶梯大小。
  final Duration windowStepDuration;

  /// 横轴最大显示窗口；为空表示不限制。
  final Duration? maxWindowDuration;

  /// 横轴刻度数量。
  final int xAxisTickCount;

  /// 下行和上行曲线完全重叠时是否做轻微偏移。
  final bool separateOverlappingLines;

  /// 下行曲线颜色；为空时使用 [wifiColor] 兼容旧调用方。
  final Color? downColor;

  /// 上行曲线颜色；为空时使用 [mobileColor] 兼容旧调用方。
  final Color? upColor;

  /// 报表背景色。
  final Color backgroundColor;

  /// 兼容旧版本的 Wi-Fi 颜色参数，现在默认作为下行颜色。
  final Color wifiColor;

  /// 兼容旧版本的 Mobile 颜色参数，现在默认作为上行颜色。
  final Color mobileColor;

  /// 兼容旧版本的 Total 颜色参数，当前实时图表不再绘制 Total 曲线。
  final Color totalColor;

  /// 主要文本颜色。
  final Color textColor;

  /// 次级文本和网格线颜色。
  final Color subtleTextColor;

  @override
  State<NativeTrafficReportChart> createState() =>
      _NativeTrafficReportChartState();
}

class _NativeTrafficReportChartState extends State<NativeTrafficReportChart> {
  late final TrafficReportController _controller =
      widget.controller ?? TrafficReportController.instance;

  @override
  void initState() {
    super.initState();
    if (widget.autoStart) {
      _controller.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<TrafficReportData>(
      stream: _controller.reportStream,
      initialData: _controller.currentReport,
      builder: (context, snapshot) {
        final report = snapshot.data ?? TrafficReportData.empty();
        final downColor = widget.downColor ?? widget.wifiColor;
        final upColor = widget.upColor ?? widget.mobileColor;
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
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.title,
                style: TextStyle(
                  color: widget.textColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (widget.showLegend) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    _LegendItem(
                      color: downColor,
                      label: 'Down',
                      textColor: widget.subtleTextColor,
                    ),
                    _LegendItem(
                      color: upColor,
                      label: 'Up',
                      textColor: widget.subtleTextColor,
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Flexible(
                child: CustomPaint(
                  painter: _TrafficReportChartPainter(
                    report: report,
                    initialWindowDuration: widget.initialWindowDuration,
                    windowStepDuration: widget.windowStepDuration,
                    maxWindowDuration: widget.maxWindowDuration,
                    xAxisTickCount: widget.xAxisTickCount,
                    separateOverlappingLines: widget.separateOverlappingLines,
                    downColor: downColor,
                    upColor: upColor,
                    gridColor: widget.subtleTextColor.withValues(alpha: 0.18),
                    labelColor: widget.subtleTextColor,
                  ),
                  child: report.points.length < 2
                      ? Center(
                          child: Text(
                            'Collecting traffic data...',
                            style: TextStyle(
                              color: widget.subtleTextColor,
                              fontSize: 12,
                            ),
                          ),
                        )
                      : const SizedBox.expand(),
                ),
              ),
              if (widget.showLatestValues) ...[
                const SizedBox(height: 10),
                Flexible(
                  flex: 0,
                  child: _LatestValues(
                    report: report,
                    textColor: widget.subtleTextColor,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _TrafficReportChartPainter extends CustomPainter {
  const _TrafficReportChartPainter({
    required this.report,
    required this.initialWindowDuration,
    required this.windowStepDuration,
    required this.maxWindowDuration,
    required this.xAxisTickCount,
    required this.separateOverlappingLines,
    required this.downColor,
    required this.upColor,
    required this.gridColor,
    required this.labelColor,
  });

  final TrafficReportData report;
  final Duration initialWindowDuration;
  final Duration windowStepDuration;
  final Duration? maxWindowDuration;
  final int xAxisTickCount;
  final bool separateOverlappingLines;
  final Color downColor;
  final Color upColor;
  final Color gridColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    final points = report.points;
    if (points.length < 2 || size.width <= 0 || size.height <= 0) {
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

    final maxBytes = points.fold<int>(
      1,
      (maxValue, point) =>
          math.max(maxValue, math.max(point.rxBytes, point.txBytes)),
    );
    final window = _ChartTimeWindow.fromPoints(
      points,
      initialWindowDuration: initialWindowDuration,
      windowStepDuration: windowStepDuration,
      maxWindowDuration: maxWindowDuration,
    );

    _drawGrid(canvas, chartRect, maxBytes);
    _drawTimeAxis(canvas, chartRect, window);
    _drawLine(
      canvas,
      chartRect,
      points,
      window,
      maxBytes,
      (point) => point.rxBytes,
      downColor,
      dashPattern: const <double>[5, 4],
      yOffset: _lineOffset(points, 1),
    );
    _drawLine(
      canvas,
      chartRect,
      points,
      window,
      maxBytes,
      (point) => point.txBytes,
      upColor,
      strokeWidth: 2.4,
      yOffset: _lineOffset(points, -1),
    );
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

  void _drawTimeAxis(Canvas canvas, Rect rect, _ChartTimeWindow window) {
    final paint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    final textPainter = TextPainter(textDirection: TextDirection.ltr);
    final tickCount = math.max(2, xAxisTickCount);

    for (var i = 0; i < tickCount; i++) {
      final ratio = tickCount == 1 ? 0.0 : i / (tickCount - 1);
      final x = rect.left + rect.width * ratio;
      final timestampMillis =
          window.startTimeMillis + (window.durationMillis * ratio).round();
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
  }

  void _drawLine(
    Canvas canvas,
    Rect rect,
    List<TrafficReportPoint> points,
    _ChartTimeWindow window,
    int maxBytes,
    int Function(TrafficReportPoint point) valueOf,
    Color color, {
    List<double>? dashPattern,
    double yOffset = 0,
    double strokeWidth = 2,
  }) {
    final path = Path();
    var hasStarted = false;
    for (final point in points) {
      if (point.timestampMillis < window.startTimeMillis ||
          point.timestampMillis > window.endTimeMillis) {
        continue;
      }
      final x =
          rect.left +
          (point.timestampMillis - window.startTimeMillis) /
              window.durationMillis *
              rect.width;
      final y = rect.bottom - valueOf(point) / maxBytes * rect.height + yOffset;
      if (!hasStarted) {
        path.moveTo(x, y);
        hasStarted = true;
      } else {
        path.lineTo(x, y);
      }
    }
    if (!hasStarted) {
      return;
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(
      dashPattern == null ? path : _dashPath(path, dashPattern),
      paint,
    );
  }

  double _lineOffset(List<TrafficReportPoint> points, double direction) {
    if (!separateOverlappingLines) {
      return 0;
    }
    final overlapsOtherLine =
        points.isNotEmpty &&
        points.every((point) => point.rxBytes == point.txBytes);
    return overlapsOtherLine ? direction * 2 : 0;
  }

  @override
  bool shouldRepaint(covariant _TrafficReportChartPainter oldDelegate) {
    return oldDelegate.report != report ||
        oldDelegate.initialWindowDuration != initialWindowDuration ||
        oldDelegate.windowStepDuration != windowStepDuration ||
        oldDelegate.maxWindowDuration != maxWindowDuration ||
        oldDelegate.xAxisTickCount != xAxisTickCount ||
        oldDelegate.separateOverlappingLines != separateOverlappingLines ||
        oldDelegate.downColor != downColor ||
        oldDelegate.upColor != upColor ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.labelColor != labelColor;
  }
}

class _ChartTimeWindow {
  const _ChartTimeWindow({
    required this.startTimeMillis,
    required this.endTimeMillis,
    required this.durationMillis,
  });

  factory _ChartTimeWindow.fromPoints(
    List<TrafficReportPoint> points, {
    required Duration initialWindowDuration,
    required Duration windowStepDuration,
    required Duration? maxWindowDuration,
  }) {
    final firstTime = points.first.timestampMillis;
    final lastTime = points.last.timestampMillis;
    final dataDurationMillis = math.max(1, lastTime - firstTime);
    final stepMillis = math.max(1, windowStepDuration.inMilliseconds);
    final initialMillis = math.max(1, initialWindowDuration.inMilliseconds);
    var durationMillis = initialMillis;

    while (durationMillis < dataDurationMillis) {
      durationMillis += stepMillis;
    }

    final maxMillis = maxWindowDuration?.inMilliseconds;
    if (maxMillis != null && maxMillis > 0) {
      durationMillis = math.min(durationMillis, maxMillis);
    }

    return _ChartTimeWindow(
      startTimeMillis: lastTime - durationMillis,
      endTimeMillis: lastTime,
      durationMillis: durationMillis,
    );
  }

  final int startTimeMillis;
  final int endTimeMillis;
  final int durationMillis;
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

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    required this.textColor,
  });

  final Color color;
  final String label;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(color: textColor, fontSize: 12)),
      ],
    );
  }
}

class _LatestValues extends StatelessWidget {
  const _LatestValues({required this.report, required this.textColor});

  final TrafficReportData report;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final latestPoint = report.latestPoint;
    if (latestPoint == null) {
      return Text(
        'No report data yet',
        style: TextStyle(color: textColor, fontSize: 12),
      );
    }

    return Text(
      'Down ${_formatBytes(latestPoint.rxBytes)}  |  '
      'Up ${_formatBytes(latestPoint.txBytes)}  |  '
      'Total ${_formatBytes(latestPoint.totalBytes)}',
      style: TextStyle(color: textColor, fontSize: 12),
    );
  }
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
