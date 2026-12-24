import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../data/models/oil_models.dart';
import '../../utils/oil_format.dart';
import '../../utils/oil_theme.dart';

/// 最近 10 个工作日预估油价折线图（ECharts 风格的端侧原生实现）。
///
/// - 两条序列分别对应 92 号 / 95 号汽油的预估油价（元/升），不是涨跌幅度；
///   跨调价窗口时基价已随调价更新，走势连续可比；
/// - 横轴按发布日期展示；默认不选中任何日期，点击或横向滑动后显示该日说明块，
///   与 ECharts 悬停提示一致，避免说明块长期遮挡折线。
class OilTrendChart extends StatefulWidget {
  const OilTrendChart({
    super.key,
    required this.points,
    this.height = OilSize.chartHeight,
  });

  /// 已按发布日期升序排列的趋势点，且至少包含 92 号或 95 号之一的预估油价。
  final List<OilTrendPoint> points;
  final double height;

  @override
  State<OilTrendChart> createState() => _OilTrendChartState();
}

class _OilTrendChartState extends State<OilTrendChart> {
  /// 当前选中日期下标；为 null 表示未点选，不显示说明块与高亮。
  int? _selected;

  @override
  void didUpdateWidget(covariant OilTrendChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    final int? selected = _selected;
    if (selected != null && selected >= widget.points.length) {
      _selected = null;
    }
  }

  void _select(_TrendGeometry geometry, Offset position) {
    if (widget.points.isEmpty) return;
    int bestIndex = 0;
    double bestDistance = double.infinity;
    for (int i = 0; i < widget.points.length; i++) {
      final double distance = (geometry.xAt(i) - position.dx).abs();
      if (distance < bestDistance) {
        bestDistance = distance;
        bestIndex = i;
      }
    }
    if (_selected != bestIndex) setState(() => _selected = bestIndex);
  }

  @override
  Widget build(BuildContext context) {
    final List<OilTrendPoint> points = widget.points;
    if (points.isEmpty) return SizedBox(height: widget.height);
    final List<_TrendSeries> series = <_TrendSeries>[
      _TrendSeries(
        label: '92号',
        color: OilColors.primary,
        strokeWidth: 3,
        radius: 4,
        values: <double?>[
          for (final OilTrendPoint point in points) point.price92,
        ],
      ),
      _TrendSeries(
        label: '95号',
        color: OilColors.series95,
        strokeWidth: 1.6,
        radius: 2.4,
        values: <double?>[
          for (final OilTrendPoint point in points) point.price95,
        ],
      ),
    ];
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final Size size = Size(constraints.maxWidth, widget.height);
          final _TrendGeometry geometry = _TrendGeometry(
            points: points,
            series: series,
            size: size,
          );
          // 默认不选中；点击或拖动后按最近日期选中。
          final int? selected = _selected
              ?.clamp(0, points.length - 1)
              .toInt();
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (TapDownDetails details) =>
                _select(geometry, details.localPosition),
            onHorizontalDragUpdate: (DragUpdateDetails details) =>
                _select(geometry, details.localPosition),
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Positioned.fill(
                  child: CustomPaint(
                    painter: _OilTrendPainter(
                      geometry: geometry,
                      selected: selected,
                    ),
                  ),
                ),
                if (selected != null)
                  _buildTooltip(geometry, size, points[selected], selected),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTooltip(
    _TrendGeometry geometry,
    Size size,
    OilTrendPoint item,
    int index,
  ) {
    const double width = 128;
    const double height = 64;
    final double left = (geometry.xAt(index) - width / 2)
        .clamp(0.0, math.max(0.0, size.width - width))
        .toDouble();
    final double anchorY = geometry.topPointY(index) ?? geometry.plot.center.dy;
    double top = anchorY - height - 12;
    if (top < 0) top = anchorY + 14;
    top = top.clamp(0.0, math.max(0.0, size.height - height)).toDouble();
    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: const Color(0xEB1F2A44),
            borderRadius: BorderRadius.circular(8),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.16),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                oilTrendTooltipTitle(item),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.78),
                  fontSize: 10,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              _TooltipRow(
                color: OilColors.primary,
                label: '92号',
                value: oilFormatPrice(item.price92),
              ),
              const SizedBox(height: 2),
              _TooltipRow(
                color: OilColors.series95,
                label: '95号',
                value: oilFormatPrice(item.price95),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TooltipRow extends StatelessWidget {
  const _TooltipRow({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.78),
            fontSize: 10,
            height: 1.2,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            height: 1.2,
          ),
        ),
      ],
    );
  }
}

/// 一条折线序列：92 号或 95 号汽油的每日预估油价。
class _TrendSeries {
  const _TrendSeries({
    required this.label,
    required this.color,
    required this.strokeWidth,
    required this.radius,
    required this.values,
  });

  final String label;
  final Color color;
  final double strokeWidth;
  final double radius;

  /// 每个趋势点对应的预估油价，缺失为 null。
  final List<double?> values;
}

/// 图表坐标系：负责把数据值映射到像素，并生成纵轴刻度。
class _TrendGeometry {
  _TrendGeometry({
    required this.points,
    required this.series,
    required Size size,
  }) : plot = Rect.fromLTRB(
         _leftAxis,
         _topPad,
         math.max(_leftAxis + 1, size.width - _rightPad),
         math.max(_topPad + 1, size.height - _bottomPad),
       ) {
    // 预估油价趋势不需要强制包含 0，按实际数据范围生成刻度即可。
    double rawMin = double.infinity;
    double rawMax = -double.infinity;
    for (final _TrendSeries item in series) {
      for (final double? value in item.values) {
        if (value == null) continue;
        rawMin = math.min(rawMin, value);
        rawMax = math.max(rawMax, value);
      }
    }
    if (!rawMin.isFinite || !rawMax.isFinite) {
      rawMin = 7;
      rawMax = 9;
    }
    // 所有点同值时补一个区间，避免除零。
    if (rawMin == rawMax) {
      rawMin -= 0.1;
      rawMax += 0.1;
    }
    final double step = _niceStep((rawMax - rawMin) / 4);
    tickStep = step;
    minValue = (rawMin / step).floorToDouble() * step;
    maxValue = (rawMax / step).ceilToDouble() * step;
  }

  static const double _leftAxis = 40;
  static const double _rightPad = 10;
  static const double _topPad = 14;
  static const double _bottomPad = 26;

  final List<OilTrendPoint> points;
  final List<_TrendSeries> series;
  final Rect plot;

  late final double minValue;
  late final double maxValue;
  late final double tickStep;

  double xAt(int index) {
    if (points.length == 1) return plot.center.dx;
    return plot.left + plot.width * index / (points.length - 1);
  }

  double yFor(double value) {
    final double ratio = maxValue == minValue
        ? 0.5
        : ((value - minValue) / (maxValue - minValue)).clamp(0.0, 1.0);
    return plot.bottom - ratio * plot.height;
  }

  Offset pointAt(int index, double value) => Offset(xAt(index), yFor(value));

  /// 某个横轴位置上所有序列中最高（y 最小）的数据点，用于定位提示框。
  double? topPointY(int index) {
    double? top;
    for (final _TrendSeries item in series) {
      final double? value = item.values[index];
      if (value == null) continue;
      final double y = yFor(value);
      if (top == null || y < top) top = y;
    }
    return top;
  }

  List<double> get ticks {
    final int count = math.max(1, ((maxValue - minValue) / tickStep).round());
    return <double>[
      for (int i = 0; i <= count; i++) minValue + tickStep * i,
    ];
  }

  static double _niceStep(double raw) {
    if (raw <= 0 || !raw.isFinite) return 1;
    final double exponent = (math.log(raw) / math.ln10).floorToDouble();
    final double magnitude = math.pow(10, exponent).toDouble();
    final double fraction = raw / magnitude;
    final double nice;
    if (fraction <= 1) {
      nice = 1;
    } else if (fraction <= 2) {
      nice = 2;
    } else if (fraction <= 2.5) {
      nice = 2.5;
    } else if (fraction <= 5) {
      nice = 5;
    } else {
      nice = 10;
    }
    return nice * magnitude;
  }
}

class _OilTrendPainter extends CustomPainter {
  _OilTrendPainter({required this.geometry, required this.selected});

  final _TrendGeometry geometry;

  /// 当前选中下标；为 null 时不画竖向虚线与高亮圈。
  final int? selected;

  static const TextStyle _axisStyle = TextStyle(
    fontSize: 10,
    color: OilColors.textHint,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final Rect plot = geometry.plot;
    final double range = geometry.maxValue - geometry.minValue;
    final Paint gridPaint = Paint()
      ..color = const Color(0xFFE9EEF7)
      ..strokeWidth = 1;

    // 横向网格线与纵轴刻度（单位：元/升）。
    for (final double tick in geometry.ticks) {
      final double y = plot.bottom -
          (range == 0 ? 0.5 : (tick - geometry.minValue) / range) *
              plot.height;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
      _paintText(
        canvas,
        _tickLabel(tick),
        Offset(plot.left - 6, y),
        _TextAnchor.right,
        _axisStyle,
      );
    }

    // 横轴刻度：按预测发布日期标注，空间不足时抽稀，但始终保留最新一天。
    final int maxLabels = math.max(2, (plot.width / 34).floor());
    final int step = geometry.points.length <= maxLabels
        ? 1
        : ((geometry.points.length - 1) / (maxLabels - 1)).ceil();
    for (int i = 0; i < geometry.points.length; i++) {
      final bool isLast = i == geometry.points.length - 1;
      if (step > 1 && !isLast && i % step != 0) continue;
      _paintText(
        canvas,
        oilTrendAxisLabel(geometry.points[i]),
        Offset(geometry.xAt(i), plot.bottom + 13),
        _TextAnchor.center,
        _axisStyle,
      );
    }

    // 选中点的竖向虚线。
    final int? activeIndex = selected;
    if (activeIndex != null && geometry.points.length > 1) {
      final double x = geometry.xAt(activeIndex);
      final Paint dashPaint = Paint()
        ..color = OilColors.primary.withValues(alpha: 0.28)
        ..strokeWidth = 1;
      for (double y = plot.top; y < plot.bottom; y += 7) {
        canvas.drawLine(
          Offset(x, y),
          Offset(x, math.min(y + 3.5, plot.bottom)),
          dashPaint,
        );
      }
    }

    for (final _TrendSeries item in geometry.series) {
      _drawSeries(canvas, item);
    }
  }

  void _drawSeries(Canvas canvas, _TrendSeries item) {
    final Paint stroke = Paint()
      ..color = item.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = item.strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 连续非空值段连成平滑曲线；单点或缺失值断点不连线。
    int index = 0;
    while (index < geometry.points.length) {
      if (item.values[index] == null) {
        index++;
        continue;
      }
      final List<Offset> run = <Offset>[];
      int cursor = index;
      while (cursor < geometry.points.length &&
          item.values[cursor] != null) {
        run.add(geometry.pointAt(cursor, item.values[cursor]!));
        cursor++;
      }
      if (run.length > 1) {
        canvas.drawPath(_smoothPath(run, geometry.plot), stroke);
      }
      index = cursor;
    }

    // 数据点；选中点加高亮光晕。95 号线条更细、点更小，与 92 号重叠时仍可分辨。
    for (int i = 0; i < geometry.points.length; i++) {
      final double? value = item.values[i];
      if (value == null) continue;
      final Offset point = geometry.pointAt(i, value);
      final bool active = i == selected;
      if (active) {
        canvas.drawCircle(
          point,
          item.radius + 6,
          Paint()..color = item.color.withValues(alpha: 0.16),
        );
      }
      final double radius = active ? item.radius + 0.8 : item.radius;
      canvas.drawCircle(point, radius, Paint()..color = Colors.white);
      canvas.drawCircle(
        point,
        radius,
        Paint()
          ..color = item.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = active ? 2.2 : 1.8,
      );
    }
  }

  String _tickLabel(double value) => value.toStringAsFixed(2);

  Path _smoothPath(List<Offset> points, Rect plot) {
    final Path path = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 0; i < points.length - 1; i++) {
      final Offset p0 = i == 0 ? points[i] : points[i - 1];
      final Offset p1 = points[i];
      final Offset p2 = points[i + 1];
      final Offset p3 = i + 2 < points.length ? points[i + 2] : points[i + 1];
      final double c1x = p1.dx + (p2.dx - p0.dx) / 6;
      final double c1y = (p1.dy + (p2.dy - p0.dy) / 6)
          .clamp(plot.top, plot.bottom)
          .toDouble();
      final double c2x = p2.dx - (p3.dx - p1.dx) / 6;
      final double c2y = (p2.dy - (p3.dy - p1.dy) / 6)
          .clamp(plot.top, plot.bottom)
          .toDouble();
      path.cubicTo(c1x, c1y, c2x, c2y, p2.dx, p2.dy);
    }
    return path;
  }

  void _paintText(
    Canvas canvas,
    String text,
    Offset anchor,
    _TextAnchor textAnchor,
    TextStyle style,
  ) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final Offset offset = switch (textAnchor) {
      _TextAnchor.center => Offset(
        anchor.dx - painter.width / 2,
        anchor.dy - painter.height / 2,
      ),
      _TextAnchor.right => Offset(
        anchor.dx - painter.width,
        anchor.dy - painter.height / 2,
      ),
    };
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _OilTrendPainter oldDelegate) {
    return oldDelegate.selected != selected ||
        oldDelegate.geometry.plot != geometry.plot ||
        oldDelegate.geometry.points != geometry.points ||
        oldDelegate.geometry.series != geometry.series ||
        oldDelegate.geometry.minValue != geometry.minValue ||
        oldDelegate.geometry.maxValue != geometry.maxValue;
  }
}

enum _TextAnchor { center, right }
