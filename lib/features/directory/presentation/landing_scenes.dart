import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_routes.dart';

/// How it works and Who it's for, told the same way as the film above them, matching
/// the website's js/scenes.js and `.lp-scenes` (keep the two in step). A screen-high
/// stage holds while you scroll; each step or role is one scene: its icon draws itself
/// in glowing white lines on the black grid, the heading comes in word by word, the
/// line under it fades up, then it clears for the next. Reduced motion shows every
/// scene in order, finished.

/// Each scene holds the screen for this many viewport heights of scrolling.
const double kScenePer = 0.35;

/// Icons on a 24 box, the same data as the website's ICONS: ('p', [x1, y1, x2, y2, ...])
/// polyline, ('c', [cx, cy, r]) circle, ('a', [cx, cy, r, from, to]) arc in degrees
/// (y down), ('r', [x, y, w, h, radius]) rectangle.
const Map<String, List<(String, List<double>)>> sceneIcons = {
  'search': [
    ('c', [10.5, 10.5, 6.5]),
    ('p', [15.2, 15.2, 20.5, 20.5]),
  ],
  'escrow': [
    ('r', [5, 10.5, 14, 10, 2]),
    ('p', [8, 10.5, 8, 8]),
    ('a', [12, 8, 4, 180, 360]),
    ('p', [16, 8, 16, 10.5]),
    ('p', [12, 14.5, 12, 16.5]),
  ],
  'paid': [
    ('r', [3.5, 6, 17, 13, 2.5]),
    ('p', [3.5, 10, 20.5, 10]),
    ('p', [8.5, 14.5, 10.5, 16.5, 14.5, 12.5]),
  ],
  'worker': [
    ('p', [5, 20, 5, 18.5]),
    ('a', [9.5, 18.5, 4.5, 180, 270]),
    ('p', [9.5, 14, 14.5, 14]),
    ('a', [14.5, 18.5, 4.5, 270, 360]),
    ('p', [19, 18.5, 19, 20]),
    ('c', [12, 8, 3.5]),
    ('p', [8, 6, 16, 6]),
  ],
  'company': [
    ('p', [4, 20, 4, 6, 11, 3, 11, 20]),
    ('p', [11, 20, 20, 20, 20, 10, 11, 7]),
    ('p', [7, 9, 8, 9]),
    ('p', [7, 13, 8, 13]),
    ('p', [7, 17, 8, 17]),
    ('p', [15, 13, 16, 13]),
    ('p', [15, 17, 16, 17]),
  ],
  'manager': [
    ('r', [5, 4, 14, 17, 2]),
    ('p', [9, 4, 9, 3, 15, 3, 15, 4]),
    ('p', [9, 11, 15, 11]),
    ('p', [9, 15, 13, 15]),
  ],
  'supplier': [
    ('p', [3, 7, 14, 7, 14, 16, 3, 16, 3, 7]),
    ('p', [14, 10, 18, 10, 21, 13, 21, 16, 14, 16]),
    ('c', [7, 18, 1.7]),
    ('c', [17, 18, 1.7]),
  ],
  'client': [
    ('p', [4, 11, 12, 4.5, 20, 11]),
    ('p', [6, 9.5, 6, 20, 18, 20, 18, 9.5]),
    ('p', [10, 20, 10, 15, 14, 15, 14, 20]),
  ],
};

/// One scene: icon, eyebrow, heading, line, and for roles the link's label.
typedef Scene = (
  String icon,
  String eyebrow,
  String title,
  String body,
  String? more,
);

const List<Scene> howScenes = [
  (
    'search',
    'How it works · Step 1 of 3',
    'Find someone verified.',
    'Search by trade and town. Every badge is earned through checks our team does by hand.',
    null,
  ),
  (
    'escrow',
    'How it works · Step 2 of 3',
    'Pay into escrow.',
    'Fund the job up front. Your pro can see the money is ready, and we keep it safe while they work.',
    null,
  ),
  (
    'paid',
    'How it works · Step 3 of 3',
    'Approve, and they get paid.',
    'Happy with the work? Release the payment in one tap. It goes to their wallet, ready to cash out to mobile money.',
    null,
  ),
];

const List<Scene> whoScenes = [
  (
    'worker',
    "Who it's for",
    'Workers',
    'Find work near you, and know the money is there before you start.',
    'BAID X for workers',
  ),
  (
    'company',
    "Who it's for",
    'Companies',
    'Run projects, build crews and sign off every payment.',
    'BAID X for companies',
  ),
  (
    'manager',
    "Who it's for",
    'Project managers',
    'Keep crews, tasks and site reports in one place.',
    'BAID X for project managers',
  ),
  (
    'supplier',
    "Who it's for",
    'Suppliers',
    'Sell or rent materials and equipment to real projects.',
    'BAID X for suppliers',
  ),
  (
    'client',
    "Who it's for",
    'Clients',
    'Hire for your home without paying anyone up front.',
    'BAID X for clients',
  ),
];

double _clamp(double v, [double a = 0, double b = 1]) =>
    v < a ? a : (v > b ? b : v);
double _smooth(double a, double b, double x) {
  final t = _clamp((x - a) / (b - a));
  return t * t * (3 - 2 * t);
}

/// Where scene [i] of [n] stands at progress [t]: in (0..1 words), out (1 = shown),
/// draw (0..1 of the icon) and whether it is on screen. Same as the website's frame(t).
({double local, double out, double draw, bool on, bool started}) sceneAt(
  int i,
  int n,
  double t,
) {
  final a = i == 0 ? -0.2 : i / n, b = (i + 1) / n;
  final out = i == n - 1 ? 1.0 : 1 - _clamp((t - (b - 0.04)) / 0.04);
  return (
    local: _clamp((t - a) / ((b - a) * 0.45)),
    out: out,
    draw: _smooth(a, a + (b - a) * 0.5, t),
    on: t >= a - 0.01 && out > 0,
    started: t >= a,
  );
}

/// The scenes as a sliver: the stage holds the screen for n * [kScenePer] viewport
/// heights while `t` runs from 0 to 1 (from -0.2 while it scrolls in).
class LandingScenesSliver extends StatelessWidget {
  const LandingScenesSliver({required this.scenes, super.key});
  final List<Scene> scenes;

  @override
  Widget build(BuildContext context) {
    final calm = MediaQuery.disableAnimationsOf(context);
    if (calm) {
      return SliverToBoxAdapter(child: _CalmScenes(scenes: scenes));
    }
    return SliverLayoutBuilder(
      builder: (context, c) {
        final stage = c.viewportMainAxisExtent;
        final travel = stage * kScenePer * scenes.length;
        final scrolled = c.scrollOffset.clamp(0.0, travel);
        // still coming up from below: the part of the stage under the screen
        final below = stage - math.min(stage, c.remainingPaintExtent);
        final t = c.scrollOffset > 0
            ? scrolled / travel
            : math.max(-0.2, -below / travel);
        return SliverToBoxAdapter(
          child: SizedBox(
            height: stage + travel,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: scrolled,
                  height: stage,
                  child: SceneStage(scenes: scenes, t: t),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// One screen of scenes: grid, icon, shade, caption and the scene marks.
class SceneStage extends StatelessWidget {
  const SceneStage({required this.scenes, required this.t, super.key});
  final List<Scene> scenes;
  final double t;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context).bottom;
    final n = scenes.length;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final wide = w > 900;
        final art = wide
            ? math.min(math.min(w * 0.34, h * 0.52), 420.0)
            : math.min(math.min(w * 0.58, h * 0.46), 300.0);
        final cx = wide ? w * 0.68 : w * 0.5;
        final cy = wide ? h * 0.5 : (h - 110 - pad) * 0.38;
        return Stack(
          fit: StackFit.expand,
          children: [
            const RepaintBoundary(child: CustomPaint(painter: _GridPainter())),
            for (var i = 0; i < n; i++)
              Builder(
                builder: (_) {
                  final s = sceneAt(i, n, t);
                  final o = s.started ? s.out : 0.0;
                  if (o <= 0) return const SizedBox.shrink();
                  return Positioned(
                    left: cx - art / 2,
                    top: cy - art / 2,
                    width: art,
                    height: art,
                    child: Opacity(
                      opacity: _clamp(o),
                      child: Transform.scale(
                        scale: 0.92 + 0.08 * s.draw,
                        child: CustomPaint(
                          painter: SceneIconPainter(scenes[i].$1, s.draw),
                        ),
                      ),
                    ),
                  );
                },
              ),
            // a soft shade under the caption so white text reads over the grid
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: h * 0.62,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Color(0xC7000000), Color(0x00000000)],
                    ),
                  ),
                ),
              ),
            ),
            for (var i = 0; i < n; i++)
              wide
                  ? Positioned(
                      left: 20,
                      top: 0,
                      bottom: 0,
                      width: 540,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SceneCaption(scene: scenes[i], at: sceneAt(i, n, t)),
                        ],
                      ),
                    )
                  // phones: above the tab bar and the BAID Bot button, like the film
                  : Positioned(
                      left: 16,
                      right: 16,
                      bottom: 176 + pad,
                      child: _SceneCaption(
                        scene: scenes[i],
                        at: sceneAt(i, n, t),
                      ),
                    ),
            // which scene you are on
            Positioned(
              right: 16,
              top: 0,
              bottom: 0,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < n; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        width: 3,
                        height: sceneAt(i, n, t).on ? 30 : 18,
                        decoration: BoxDecoration(
                          color: sceneAt(i, n, t).on
                              ? Colors.white
                              : const Color(0x33FFFFFF),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SceneCaption extends StatelessWidget {
  const _SceneCaption({required this.scene, required this.at});
  final Scene scene;
  final ({double local, double out, double draw, bool on, bool started}) at;

  @override
  Widget build(BuildContext context) {
    if (!at.on) return const SizedBox.shrink();
    final (_, eyebrow, title, body, more) = scene;
    final words = title.split(' ');
    final n = words.length;
    final size = _clamp(MediaQuery.sizeOf(context).width * 0.044, 30, 54);
    final rest = _clamp((at.local - 0.6) / 0.4);
    return IgnorePointer(
      ignoring: rest < 1,
      child: Opacity(
        opacity: _clamp(at.started ? at.out : 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Opacity(
              opacity: rest,
              child: Text(
                eyebrow,
                style: const TextStyle(
                  color: Color(0xFFBDBDBD),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: size * 0.24,
              children: [
                for (var j = 0; j < n; j++)
                  Builder(
                    builder: (_) {
                      final o = _clamp((at.local * (n + 2) - j) / 2);
                      return Opacity(
                        opacity: o,
                        child: Transform.translate(
                          offset: Offset(0, 10 * (1 - o)),
                          child: Text(
                            words[j],
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: size,
                              height: 1.04,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.03 * size,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Opacity(
              opacity: rest,
              child: Text(
                body,
                style: const TextStyle(
                  color: Color(0xFFD2D2D2),
                  fontSize: 16.5,
                  height: 1.55,
                ),
              ),
            ),
            if (more != null)
              Opacity(
                opacity: rest,
                child: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: GestureDetector(
                    onTap: () => context.push(AppRoutes.signUp),
                    child: Container(
                      padding: const EdgeInsets.only(bottom: 2),
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: Color(0x66FFFFFF)),
                        ),
                      ),
                      child: Text(
                        more,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Reduced motion: every scene in order, finished, with its icon.
class _CalmScenes extends StatelessWidget {
  const _CalmScenes({required this.scenes});
  final List<Scene> scenes;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF060606),
      padding: const EdgeInsets.fromLTRB(16, 52, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < scenes.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 40),
              child: _SceneCaption(
                scene: scenes[i],
                at: (local: 1, out: 1, draw: 1, on: true, started: true),
              ),
            ),
        ],
      ),
    );
  }
}

/// The black stage with the faint 44 px grid, centred like the website's.
class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF060606),
    );
    final p = Paint()
      ..color = const Color(0x0FFFFFFF)
      ..strokeWidth = 1;
    const step = 44.0;
    final ox = (size.width / 2) % step, oy = (size.height / 2) % step;
    for (var x = ox; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (var y = oy; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => false;
}

/// A scene icon drawn [draw] of the way along every line, with the plan's glow.
class SceneIconPainter extends CustomPainter {
  SceneIconPainter(this.icon, this.draw);
  final String icon;
  final double draw;

  static Path _shape((String, List<double>) s) {
    final (k, v) = s;
    switch (k) {
      case 'c':
        return Path()
          ..addOval(Rect.fromCircle(center: Offset(v[0], v[1]), radius: v[2]));
      case 'r':
        return Path()..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(v[0], v[1], v[2], v[3]),
            Radius.circular(v[4]),
          ),
        );
      case 'a':
        final a0 = v[3] * math.pi / 180, a1 = v[4] * math.pi / 180;
        return Path()..addArc(
          Rect.fromCircle(center: Offset(v[0], v[1]), radius: v[2]),
          a0,
          a1 - a0,
        );
      default:
        final p = Path()..moveTo(v[0], v[1]);
        for (var i = 2; i < v.length; i += 2) {
          p.lineTo(v[i], v[i + 1]);
        }
        return p;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (draw <= 0) return;
    final s = size.width / 24;
    canvas.save();
    canvas.scale(s);
    final parts = <Path>[];
    for (final shape in sceneIcons[icon]!) {
      for (final m in _shape(shape).computeMetrics()) {
        parts.add(m.extractPath(0, m.length * _clamp(draw)));
      }
    }
    for (final (width, alpha) in [(1.0, 0.12), (0.26, 1.0)]) {
      final paint = Paint()
        ..color = Colors.white.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (final p in parts) {
        canvas.drawPath(p, paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SceneIconPainter old) =>
      old.draw != draw || old.icon != icon;
}
