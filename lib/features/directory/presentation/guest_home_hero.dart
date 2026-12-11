import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

/// Signed-out Home backdrop, matching the website landing's `.lp-bg`: a still
/// architect's drawing behind the glass. The landing film itself is landing_film.dart.

/// The website's `.lp-bg`: a faint white architect's sheet (ground floor plan above,
/// front elevation below) with two soft pools of white light, still.
class BlueprintBackdrop extends StatelessWidget {
  const BlueprintBackdrop({this.scroll, super.key});

  /// The page's scroll position. The drawing drifts up at a fraction of the scroll
  /// speed (parallax) and one pool of light follows, so the glass above it always
  /// has something moving behind it. Still when the system asks for less motion.
  final ValueListenable<double>? scroll;

  static const double _drift = 160;

  @override
  Widget build(BuildContext context) {
    final calm = MediaQuery.disableAnimationsOf(context);
    final pools = const [
      DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(-.65, -.8), radius: .9, colors: [Color(0x1CFFFFFF), Color(0x00FFFFFF)]))),
      DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(.8, .6), radius: .8, colors: [Color(0x14FFFFFF), Color(0x00FFFFFF)]))),
    ];
    Widget layer(double y) {
      final shift = calm ? 0.0 : (y * .12).clamp(0.0, _drift);
      final t = calm ? 0.0 : (y / 2400) % 2; // 0..2, the travelling pool goes down and back up
      final py = -1 + 2 * (t <= 1 ? t : 2 - t);
      return LayoutBuilder(
        builder: (context, box) => Stack(
          fit: StackFit.expand,
          children: [
            ...pools,
            DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(.1, py * 1.1), radius: .7, colors: const [Color(0x12FFFFFF), Color(0x00FFFFFF)]))),
            Positioned(left: 0, right: 0, top: -shift, height: box.maxHeight + _drift, child: CustomPaint(painter: BlueprintPainter())),
          ],
        ),
      );
    }

    return IgnorePointer(
      child: RepaintBoundary(
        child: scroll == null ? layer(0) : ValueListenableBuilder<double>(valueListenable: scroll!, builder: (context, y, _) => layer(y)),
      ),
    );
  }
}

class BlueprintPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // drawn on the website's portrait sheet (640 x 1386) and scaled to cover
    const sheet = Size(640, 1386);
    final s = math.max(size.width / sheet.width, size.height / sheet.height);
    canvas.save();
    canvas.translate((size.width - sheet.width * s) / 2, (size.height - sheet.height * s) / 2);
    canvas.scale(s);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = const Color(0x1FFFFFFF);
    final dim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x14FFFFFF);
    void label(String t, double x, double y, {bool title = false}) {
      final tp = TextPainter(
        text: TextSpan(
          text: t,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: title ? 12 : 13,
            letterSpacing: title ? 1.7 : .8,
            fontWeight: FontWeight.w600,
            color: Color(title ? 0x40FFFFFF : 0x2EFFFFFF),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x, y - tp.height + 3));
    }

    // ground floor plan (website group #bpPlan, moved -660, 40)
    canvas.save();
    canvas.translate(-660, 40);
    canvas.drawRect(const Rect.fromLTRB(700, 140, 1120, 470), line);
    final plan = Path()
      ..moveTo(700, 300)
      ..lineTo(880, 300)
      ..moveTo(880, 140)
      ..lineTo(880, 470)
      ..moveTo(980, 300)
      ..lineTo(980, 470)
      ..moveTo(880, 300)
      ..lineTo(1120, 300)
      ..addArc(const Rect.fromLTWH(760, 260, 80, 80), math.pi, math.pi / 2)
      ..addArc(const Rect.fromLTWH(880, 340, 80, 80), math.pi / 2, math.pi / 2)
      ..addArc(const Rect.fromLTWH(960, 260, 80, 80), 0, math.pi / 2);
    canvas.drawPath(plan, line);
    final pd = Path()
      ..moveTo(700, 110)
      ..lineTo(1120, 110)
      ..moveTo(700, 102)
      ..lineTo(700, 118)
      ..moveTo(1120, 102)
      ..lineTo(1120, 118)
      ..moveTo(880, 102)
      ..lineTo(880, 118)
      ..moveTo(1150, 140)
      ..lineTo(1150, 470)
      ..moveTo(1142, 140)
      ..lineTo(1158, 140)
      ..moveTo(1142, 470)
      ..lineTo(1158, 470);
    canvas.drawPath(pd, dim);
    label('3600', 760, 96);
    label('4800', 970, 96);
    label('6600', 1158, 310);
    label('Living', 745, 225);
    label('Bedroom 1', 935, 225);
    label('Kitchen', 745, 390);
    label('Bath', 905, 450);
    label('Bedroom 2', 1010, 390);
    label('GROUND FLOOR PLAN  1:100', 700, 510, title: true);
    canvas.restore();

    // front elevation (website group #bpElev, moved 10, 560)
    canvas.save();
    canvas.translate(10, 560);
    final elev = Path()
      ..moveTo(120, 760)
      ..lineTo(600, 760)
      ..moveTo(150, 760)
      ..lineTo(150, 560)
      ..lineTo(570, 560)
      ..lineTo(570, 760)
      ..moveTo(130, 566)
      ..lineTo(360, 430)
      ..lineTo(590, 566)
      ..addRect(const Rect.fromLTWH(190, 610, 70, 60))
      ..addRect(const Rect.fromLTWH(455, 610, 70, 60))
      ..moveTo(330, 760)
      ..lineTo(330, 640)
      ..lineTo(390, 640)
      ..lineTo(390, 760)
      ..moveTo(225, 610)
      ..lineTo(225, 670)
      ..moveTo(490, 610)
      ..lineTo(490, 670)
      ..moveTo(190, 640)
      ..lineTo(260, 640)
      ..moveTo(455, 640)
      ..lineTo(525, 640);
    canvas.drawPath(elev, line);
    final ed = Path()
      ..moveTo(150, 800)
      ..lineTo(570, 800)
      ..moveTo(150, 792)
      ..lineTo(150, 808)
      ..moveTo(570, 792)
      ..lineTo(570, 808)
      ..moveTo(360, 792)
      ..lineTo(360, 808)
      ..moveTo(100, 560)
      ..lineTo(100, 760)
      ..moveTo(92, 560)
      ..lineTo(108, 560)
      ..moveTo(92, 760)
      ..lineTo(108, 760);
    canvas.drawPath(ed, dim);
    label('5400', 255, 822);
    label('5400', 465, 822);
    label('3000', 40, 664);
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
