import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../../utils/anniversary_theme.dart';

/// 心动动画：左半心 → 右半心 → 署名逐字浮现。
///
/// 单 [AnimationController] 驱动，进度区间与文档一致：
/// 0.00~0.40 左半心、0.40~0.80 右半心、0.80~1.00 署名。
/// 粒子颜色按索引稳定取色，避免逐帧随机造成闪烁。
class AnniversaryHeartPainter extends CustomPainter {
  const AnniversaryHeartPainter({
    required this.progress,
    required this.signature,
  });

  final double progress;
  final String signature;

  /// 逻辑坐标系：宽 340、高 180，绘制时等比适配。
  static const double _logicalW = 340;
  static const double _logicalH = 180;

  /// 署名视觉中心：水平取画布中心（心形左右对称，轴必定在 x=170），
  /// 垂直取 88 而非几何中点 80 —— 心形顶部有凹陷、底部收窄，
  /// 纯几何居中会让名字显得偏上，88 才是肉眼认定的「心形中间」。
  static const Offset _signatureCenter = Offset(_logicalW / 2, 88);

  // 左右两半的控制点关于 x=170 镜像对称，使心形本身居中于画布、不留偏侧空白。
  static const List<Offset> _left = <Offset>[
    Offset(170, 140),
    Offset(50, 72),
    Offset(90, 20),
    Offset(170, 60),
  ];

  static const List<Offset> _right = <Offset>[
    Offset(170, 60),
    Offset(250, 20),
    Offset(290, 72),
    Offset(170, 140),
  ];

  static Offset _bezier(List<Offset> points, double t) {
    final double mt = 1 - t;
    final double a = mt * mt * mt;
    final double b = 3 * mt * mt * t;
    final double c = 3 * mt * t * t;
    final double d = t * t * t;
    return Offset(
      a * points[0].dx + b * points[1].dx + c * points[2].dx + d * points[3].dx,
      a * points[0].dy + b * points[1].dy + c * points[2].dy + d * points[3].dy,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = math.min(
      size.width / _logicalW,
      size.height / _logicalH,
    );
    final double dx = (size.width - _logicalW * scale) / 2;
    final double dy = (size.height - _logicalH * scale) / 2;

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale);

    _drawHalf(canvas, _left, 0.00, 0.40, 0);
    _drawHalf(canvas, _right, 0.40, 0.80, 3);
    _drawSignature(canvas);

    canvas.restore();
  }

  /// 单侧心形：先描一条柔光轨迹，再沿曲线撒粒子。
  void _drawHalf(
    Canvas canvas,
    List<Offset> control,
    double from,
    double to,
    int seed,
  ) {
    if (progress <= from) return;
    final double t = ((progress - from) / (to - from)).clamp(0.0, 1.0);
    if (t <= 0) return;

    final Path path = Path()
      ..moveTo(control[0].dx, control[0].dy)
      ..cubicTo(
        control[1].dx,
        control[1].dy,
        control[2].dx,
        control[2].dy,
        control[3].dx,
        control[3].dy,
      );

    final PathMetric metric = path.computeMetrics().first;
    final Path visible = metric.extractPath(0, metric.length * t);

    canvas.drawPath(
      visible,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 6
        ..color = AnniversaryColors.accent.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawPath(
      visible,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.2
        ..color = AnniversaryColors.accent.withValues(alpha: 0.32),
    );

    final int last = (200 * t).round();
    final Paint fill = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i <= last; i++) {
      final double p = i / 200;
      final Offset point = _bezier(control, p);
      fill.color = AnniversaryColors
          .heartPalette[(i ~/ 12 + seed) %
              AnniversaryColors.heartPalette.length]
          .withValues(alpha: 0.92);
      canvas.drawCircle(point, 2.2 - 0.6 * p, fill);
    }
  }

  /// 署名逐字浮现：每个字符约占 1/3 的剩余区间，带淡入。
  void _drawSignature(Canvas canvas) {
    if (progress <= 0.80 || signature.isEmpty) return;

    final double textProgress = ((progress - 0.80) / 0.20).clamp(0.0, 1.0);
    final List<String> chars = signature.split('');
    final List<TextPainter> painters = <TextPainter>[];
    double totalWidth = 0;

    for (int i = 0; i < chars.length; i++) {
      final TextPainter painter = TextPainter(
        text: TextSpan(
          text: chars[i],
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: AnniversaryColors
                .heartPalette[(i * 2) % AnniversaryColors.heartPalette.length],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painters.add(painter);
      totalWidth += painter.width + (i == chars.length - 1 ? 0 : 6);
    }

    // 按整块文字的实际高度垂直居中，而不是写死一个 y：
    // 字号或字体 metrics 变化时名字仍然落在心形正中，不会又偏向底尖。
    final double textHeight = painters.first.height;
    double x = _signatureCenter.dx - totalWidth / 2;
    final double y = _signatureCenter.dy - textHeight / 2;
    for (int i = 0; i < painters.length; i++) {
      final double appear = textProgress * chars.length - i;
      if (appear > 0) {
        canvas.saveLayer(
          Rect.fromLTWH(x - 4, y - 8, painters[i].width + 8, textHeight + 16),
          Paint()
            ..color = Colors.white.withValues(alpha: appear.clamp(0.0, 1.0)),
        );
        painters[i].paint(canvas, Offset(x, y));
        canvas.restore();
      }
      x += painters[i].width + 6;
    }
  }

  @override
  bool shouldRepaint(covariant AnniversaryHeartPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.signature != signature;
}
