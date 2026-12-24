import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../data/models/oil_models.dart';
import '../../utils/oil_format.dart';
import '../../utils/oil_theme.dart';

/// 本周期涨跌幅趋势折线图（ECharts 风格的端侧原生实现）。
///
/// 不嵌 WebView / ECharts：iOS 上仅为一个折线图引入 WebView 会额外增加包体积与内存开销；
/// 这里用 CustomPainter 还原平滑曲线、渐变面积、网格刻度与点选提示，交互与 ECharts 一致。
class OilTrendChart extends StatefulWidget {
  const OilTrendChart({
    super.key,
    required this.points,
    this.height = OilSize.chartHeight,
  });

  /// 已按 CycleDay 升序且 ChangeRate 非空的趋势点。
  final List<OilTrendPoint> points;
  final double height;

  @override
  State<OilTrendChart> createState() => _OilTrendChartState();
}

class _OilTrendChartState extends State<OilTrendChart> {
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
      final double distance = (geometry.pointAt(i).dx - position.dx).abs();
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
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final Size size = Size(constraints.maxWidth, widget.height);
          final _TrendGeometry geometry = _TrendGeometry(
            points: points,
            size: size,
          );
          final int selected = (_selected ?? points.length - 1)
              .clamp(0, points.length - 1)
              .toInt();
          final Offset selectedPoint = geometry.pointAt(selected);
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
                _buildTooltip(selectedPoint, size, points[selected]),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTooltip(Offset point, Size size, OilTrendPoint item) {
    const double width = 104;
    const double height = 44;
    final double left = (point.dx - width / 2)
        .clamp(0.0, math.max(0.0, size.width - width))
        .toDouble();
    final double top = point.dy - height - 12 < 0
        ? point.dy + 14
        : point.dy - height - 12;
    final double? rate = item.changeRate;
    final String rateText = rate == null
        ? '--'
        : '${rate.toStringAsFixed(2)}%';
    final Color directionColor = oilDirectionColor(item.direction);
    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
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
                '第${item.cycleDay}个工作日',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.78),
                  fontSize: 10,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: <Widget>[
                  Text(
                    rateText,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  if (item.direction.isNotEmpty) ...<Widget>[
                    const SizedBox(width: 4),
                    Text(
                      oilDirectionArrow(item.direction),
                      style: TextStyle(
                        color: directionColor == OilColors.flat
                            ? Colors.white
                            : directionColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 图表坐标系：负责把数据值映射到像素，并生成纵轴刻度。
class _TrendGeometry {
  _TrendGeometry({required this.points, required Size size})
    : plot = Rect.fromLTRB(
        _leftAxis,
        _topPad,
        math.max(_leftAxis + 1, size.width - _rightPad),
        math.max(_topPad + 1, size.height - _bottomPad),
      ) {
    double rawMin = 0;
    double rawMax = 0;
    for (final OilTrendPoint point in points) {
      final double value = point.changeRate ?? 0;
      rawMin = math.min(rawMin, value);
      rawMax = math.max(rawMax, value);
    }
    // 所有点同值或全为 0 时补一个区间，避免除零。
    if (rawMin == rawMax) {
      rawMin -= 1;
      rawMax += 1;
    }
    final double step = _niceStep((rawMax - rawMin) / 4);
    tickStep = step;
    minValue = (rawMin / step).floorToDouble() * step;
    maxValue = (rawMax / step).ceilToDouble() * step;
  }

  static const double _leftAxis = 36;
  static const double _rightPad = 10;
  static const double _topPad = 14;
  static const double _bottomPad = 22;

  final List<OilTrendPoint> points;
  final Rect plot;

  late final double minValue;
  late final double maxValue;
  late final double tickStep;

  Offset pointAt(int index) {
    final OilTrendPoint point = points[index];
    final double value = point.changeRate ?? 0;
    final double x = points.length == 1
        ? plot.center.dx
        : plot.left + plot.width * index / (points.length - 1);
    final double ratio = maxValue == minValue
        ? 0.5
        : ((value - minValue) / (maxValue - minValue)).clamp(0.0, 1.0);
    return Offset(x, plot.bottom - ratio * plot.height);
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
  final int selected;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect plot = geometry.plot;
    final double range = geometry.maxValue - geometry.minValue;
    final Paint gridPaint = Paint()
      ..color = const Color(0xFFE9EEF7)
      ..strokeWidth = 1;
    final Paint zeroPaint = Paint()
      ..color = const Color(0xFFD5DEEC)
      ..strokeWidth = 1;

    // 横向网格线与纵轴刻度。
    for (final double tick in geometry.ticks) {
      final double y = plot.bottom -
          (range == 0 ? 0.5 : (tick - geometry.minValue) / range) *
              plot.height;
      canvas.drawLine(
        Offset(plot.left, y),
        Offset(plot.right, y),
        tick.abs() < 1e-9 ? zeroPaint : gridPaint,
      );
      _paintText(
        canvas,
        _tickLabel(tick),
        Offset(plot.left - 6, y),
        _TextAnchor.right,
        const TextStyle(fontSize: 10, color: OilColors.textHint),
      );
    }

    // 横轴刻度：本轮第几个工作日。
    for (int i = 0; i < geometry.points.length; i++) {
      final Offset point = geometry.pointAt(i);
      _paintText(
        canvas,
        '${geometry.points[i].cycleDay}',
        Offset(point.dx, plot.bottom + 12),
        _TextAnchor.center,
        const TextStyle(fontSize: 10, color: OilColors.textHint),
      );
    }

    final List<Offset> offsets = <Offset>[
      for (int i = 0; i < geometry.points.length; i++) geometry.pointAt(i),
    ];

    // 选中点的竖向虚线。
    if (offsets.length > 1) {
      final double x = offsets[selected].dx;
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

    if (offsets.length > 1) {
      final Path line = _smoothPath(offsets, plot);
      final Path area = Path.from(line)
        ..lineTo(offsets.last.dx, plot.bottom)
        ..lineTo(offsets.first.dx, plot.bottom)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              OilColors.primary.withValues(alpha: 0.24),
              OilColors.primary.withValues(alpha: 0.0),
            ],
          ).createShader(plot),
      );
      canvas.drawPath(
        line,
        Paint()
          ..color = OilColors.primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // 数据点与选中高亮。
    for (int i = 0; i < offsets.length; i++) {
      final Offset point = offsets[i];
      final bool active = i == selected;
      if (active) {
        canvas.drawCircle(
          point,
          10,
          Paint()..color = OilColors.primary.withValues(alpha: 0.14),
        );
      }
      final double radius = active ? 5 : 3.2;
      canvas.drawCircle(point, radius, Paint()..color = Colors.white);
      canvas.drawCircle(
        point,
        radius,
        Paint()
          ..color = OilColors.primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = active ? 2.4 : 1.8,
      );
    }
  }

  String _tickLabel(double value) {
    if (value.abs() < 1e-9) return '0';
    final double step = geometry.tickStep;
    final int decimals = step >= 1 ? 0 : (step >= 0.1 ? 1 : 2);
    return value.toStringAsFixed(decimals);
  }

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
        oldDelegate.geometry.minValue != geometry.minValue ||
        oldDelegate.geometry.maxValue != geometry.maxValue;
  }
}

enum _TextAnchor { center, right }
