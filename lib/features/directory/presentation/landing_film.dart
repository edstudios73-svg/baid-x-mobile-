import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_routes.dart';
import '../../../shared/widgets/baid_ui.dart';
import 'film_data.dart';

/// Signed-out Home, matching the website landing (js/film.js, css/landing.css):
/// one building site driven by scroll. At dusk it is solid and shaded, then it turns
/// into a white wireframe, then into points with a light sweep, and settles as the
/// ground floor plan on white paper. Captions come in word by word. Then one sentence
/// darkens word by word, and four feature panels draw themselves as they come into
/// view. The model and drawings come from film_data.dart (the website's
/// scripts/build-film.py). Reduced motion gets the opening frame and finished text.

/// Camera keys: progress, yaw (deg), pitch (deg), distance (m), target height (m), target x (m).
const List<List<double>> filmKeys = [
  [0, 38, 10, 36, 5.5, 7.5],
  [0.25, 24, 16, 28, 5, 7],
  [0.5, -6, 20, 22, 4.5, 6],
  [0.75, -30, 34, 26, 3, 5.5],
  [1, -40, 89, 24, 0, 5],
];

/// Caption windows [in, out]; the first is the opening screen, shown on load.
const List<List<double>> filmCaps = [
  [-1, 0.1],
  [0.19, 0.42],
  [0.47, 0.7],
  [0.74, 0.88],
];

/// How far the film and the sentence hold the screen, in viewport heights.
const double kFilmTravel = 4.2;
const double kSayTravel = 1.4;

double _clamp(double v, [double a = 0, double b = 1]) =>
    v < a ? a : (v > b ? b : v);
double _smooth(double a, double b, double x) {
  final t = _clamp((x - a) / (b - a));
  return t * t * (3 - 2 * t);
}

double _mix(double a, double b, double t) => a + (b - a) * t;
double _hash(int i) {
  final s = math.sin(i * 12.9898) * 43758.5453;
  return s - s.floorToDouble();
}

/// The six layers of the film at progress [t].
class FilmMix {
  FilmMix(double t)
    : solid = 1 - _smooth(0.16, 0.32, t),
      wire = _smooth(0.14, 0.28, t) * (1 - _smooth(0.48, 0.6, t)),
      points = _smooth(0.46, 0.58, t) * (1 - _smooth(0.8, 0.9, t)),
      scatter = _smooth(0.56, 0.7, t) * (1 - _smooth(0.72, 0.84, t)),
      plan = _smooth(0.8, 0.94, t),
      paper = _smooth(0.86, 0.98, t);
  final double solid, wire, points, scatter, plan, paper;
}

/// Points along the edges, with a scatter direction and brightness: x, y, z, dx, dy, dz, a.
final Float64List _points = () {
  final e = filmEdges;
  var total = 0.0;
  for (var i = 0; i < e.length; i += 6) {
    total += _len3(e[i + 3] - e[i], e[i + 4] - e[i + 1], e[i + 5] - e[i + 2]);
  }
  final gap = total / 4500;
  final out = <double>[];
  for (var i = 0; i < e.length; i += 6) {
    final l = _len3(e[i + 3] - e[i], e[i + 4] - e[i + 1], e[i + 5] - e[i + 2]);
    final n = math.max(1, (l / gap).round());
    for (var k = 0; k < n; k++) {
      final f = (k + 0.5) / n, j = out.length ~/ 7;
      final th = _hash(j) * math.pi * 2,
          ph = _hash2(j, 7.3) * math.pi - math.pi / 2;
      out.addAll([
        e[i] + (e[i + 3] - e[i]) * f,
        e[i + 1] + (e[i + 4] - e[i + 1]) * f,
        e[i + 2] + (e[i + 5] - e[i + 2]) * f,
        math.cos(th) * math.cos(ph),
        math.sin(ph),
        math.sin(th) * math.cos(ph),
        0.35 + 0.65 * _hash2(j, 3.1),
      ]);
    }
  }
  return Float64List.fromList(out);
}();

double _hash2(int i, double add) {
  final s = math.sin((i + add) * 12.9898) * 43758.5453;
  return s - s.floorToDouble();
}

double _len3(double x, double y, double z) => math.sqrt(x * x + y * y + z * z);

/// Draws one frame of the film. Same maths as the website's `frame(t)`.
class FilmPainter extends CustomPainter {
  FilmPainter(this.t, {this.bottomInset = 0});
  final double t;

  /// Height covered at the bottom (the tab bar); the scene centres in what is left.
  final double bottomInset;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (w <= 0 || h <= 0) return;
    final m = FilmMix(t);
    final wide = w > h * 1.1;
    var i = 0;
    while (i < filmKeys.length - 2 && t > filmKeys[i + 1][0]) {
      i++;
    }
    final a = filmKeys[i], b = filmKeys[i + 1], u0 = _smooth(a[0], b[0], t);
    final yaw = _mix(a[1], b[1], u0) * math.pi / 180,
        pitch = _mix(a[2], b[2], u0) * math.pi / 180;
    final dist = _mix(a[3], b[3], u0),
        ty = _mix(a[4], b[4], u0),
        tx = _mix(a[5], b[5], u0);
    const tz = 3.5;
    final ex = tx + dist * math.cos(pitch) * math.sin(yaw),
        ey = ty + dist * math.sin(pitch),
        ez = tz + dist * math.cos(pitch) * math.cos(yaw);
    var fx = tx - ex, fy = ty - ey, fz = tz - ez;
    final fl = _len3(fx, fy, fz);
    fx /= fl;
    fy /= fl;
    fz /= fl;
    // straight down: keep "up" pointing into the plot so the plan reads the right way round
    final down = fy.abs() > 0.98;
    final upx = 0.0, upy = down ? 0.0 : 1.0, upz = down ? -1.0 : 0.0;
    var rx = fy * upz - fz * upy,
        ry = fz * upx - fx * upz,
        rz = fx * upy - fy * upx;
    final rl = _len3(rx, ry, rz);
    rx /= rl;
    ry /= rl;
    rz /= rl;
    final ux = ry * fz - rz * fy,
        uy = rz * fx - rx * fz,
        uz = rx * fy - ry * fx;
    final focal = math.min(w * 1.15, h * 1.1);
    final cx = wide ? w * 0.68 : w * 0.5, cy = wide ? h * 0.5 : (h - bottomInset) * 0.38;
    const near = 0.5;

    // view space of a point: right, up, depth
    List<double> view(double x, double y, double z) {
      final dx = x - ex, dy = y - ey, dz = z - ez;
      return [
        dx * rx + dy * ry + dz * rz,
        dx * ux + dy * uy + dz * uz,
        dx * fx + dy * fy + dz * fz,
      ];
    }

    Offset screen(List<double> v) =>
        Offset(cx + v[0] / v[2] * focal, cy - v[1] / v[2] * focal);

    // a line clipped to the near plane, added to [out] in screen space
    void seg(
      List<double> out,
      double x1,
      double y1,
      double z1,
      double x2,
      double y2,
      double z2,
    ) {
      var p = view(x1, y1, z1), q = view(x2, y2, z2);
      if (p[2] < near && q[2] < near) return;
      if (p[2] < near || q[2] < near) {
        final s = (near - p[2]) / (q[2] - p[2]);
        final c = [p[0] + (q[0] - p[0]) * s, p[1] + (q[1] - p[1]) * s, near];
        if (p[2] < near) {
          p = c;
        } else {
          q = c;
        }
      }
      final sp = screen(p), sq = screen(q);
      out.addAll([sp.dx, sp.dy, sq.dx, sq.dy]);
    }

    void lines(List<double> pts, Color c, double alpha, double width) {
      if (pts.isEmpty) return;
      canvas.drawRawPoints(
        ui.PointMode.lines,
        Float32List.fromList(pts),
        Paint()
          ..color = c.withValues(alpha: _clamp(alpha))
          ..strokeWidth = width
          ..strokeCap = StrokeCap.butt,
      );
    }

    final full = Offset.zero & size;
    // background: dusk -> black -> paper
    canvas.drawRect(full, Paint()..color = const Color(0xFF060606));
    if (m.solid > 0.01) {
      final hy = cy - focal * math.tan(pitch);
      final hs = _clamp(hy / h, 0.02, 0.98);
      Color k(int v) =>
          Color.fromRGBO(v >> 16 & 255, v >> 8 & 255, v & 255, m.solid);
      canvas.drawRect(
        full,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            Offset(0, h),
            [k(0x1c1d20), k(0x2f3034), k(0x5d5e63), k(0x1a1a1c), k(0x0b0b0c)],
            [0, hs * 0.7, hs, math.min(1, hs + 0.02), 1],
          ),
      );
      canvas.drawRect(
        full,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(w * 0.3, hy),
            math.max(w, h) * 0.6,
            [
              Color.fromRGBO(255, 255, 255, 0.16 * m.solid),
              const Color(0x00FFFFFF),
            ],
          ),
      );
    }
    if (m.paper > 0.001) {
      canvas.drawRect(
        full,
        Paint()..color = Color.fromRGBO(244, 244, 242, m.paper),
      );
    }
    final ink = _mix(255, 14, m.paper).round();
    final inkCol = Color.fromARGB(255, ink, ink, ink);

    // ground grid
    final gridA =
        0.06 * m.solid +
        0.28 * m.wire +
        0.14 * m.points +
        0.1 * m.plan * (1 - m.paper * 0.4);
    if (gridA > 0.01) {
      final g = <double>[];
      for (var x = -14.0; x <= 30; x += 2) {
        seg(g, x, 0, -14, x, 0, 22);
      }
      for (var z = -14.0; z <= 22; z += 2) {
        seg(g, -14, 0, z, 30, 0, z);
      }
      lines(g, inkCol, gridA, 1);
    }

    // solid faces, far to near, lit from the low sun on the left
    if (m.solid > 0.01) {
      const lx = -0.55, ly = 0.62, lz = 0.56;
      final list = <(double, Path, int)>[];
      final q = filmFaces;
      for (var j = 0; j < q.length; j += 12) {
        final vs = [
          view(q[j], q[j + 1], q[j + 2]),
          view(q[j + 3], q[j + 4], q[j + 5]),
          view(q[j + 6], q[j + 7], q[j + 8]),
          view(q[j + 9], q[j + 10], q[j + 11]),
        ];
        if (vs.any((v) => v[2] < near)) continue;
        final ax = q[j + 3] - q[j],
            ay = q[j + 4] - q[j + 1],
            az = q[j + 5] - q[j + 2];
        final bx = q[j + 9] - q[j],
            by = q[j + 10] - q[j + 1],
            bz = q[j + 11] - q[j + 2];
        var nx = ay * bz - az * by,
            ny = az * bx - ax * bz,
            nz = ax * by - ay * bx;
        final nl = _len3(nx, ny, nz) == 0 ? 1 : _len3(nx, ny, nz);
        nx /= nl;
        ny /= nl;
        nz /= nl;
        // face the camera so either winding lights the same
        final mx = (q[j] + q[j + 6]) / 2 - ex,
            my = (q[j + 1] + q[j + 7]) / 2 - ey,
            mz = (q[j + 2] + q[j + 8]) / 2 - ez;
        if (nx * mx + ny * my + nz * mz > 0) {
          nx = -nx;
          ny = -ny;
          nz = -nz;
        }
        final lit = math.max(0.0, nx * lx + ny * ly + nz * lz);
        final s = vs.map(screen).toList();
        final path = Path()
          ..moveTo(s[0].dx, s[0].dy)
          ..lineTo(s[1].dx, s[1].dy)
          ..lineTo(s[2].dx, s[2].dy)
          ..lineTo(s[3].dx, s[3].dy)
          ..close();
        list.add((
          (vs[0][2] + vs[1][2] + vs[2][2] + vs[3][2]) / 4,
          path,
          (34 + lit * 150 + (ny > 0.9 ? 18 : 0)).round(),
        ));
      }
      list.sort((x, y) => y.$1.compareTo(x.$1));
      final paint = Paint();
      for (final (_, path, v) in list) {
        paint.color = Color.fromRGBO(v, v, math.min(255, v + 3), m.solid);
        canvas.drawPath(path, paint);
      }
    }

    // wireframe
    final wireA = 0.14 * m.solid + 0.9 * m.wire;
    if (wireA > 0.01) {
      final g = <double>[];
      final e = filmEdges;
      for (var j = 0; j < e.length; j += 6) {
        seg(g, e[j], e[j + 1], e[j + 2], e[j + 3], e[j + 4], e[j + 5]);
      }
      lines(g, m.solid > 0.5 ? const Color(0xFFD9D9DC) : inkCol, wireA, 1);
    }

    // points with a light sweep
    if (m.points > 0.01) {
      final sweep = w * (-0.2 + 1.4 * _clamp((t - 0.52) / 0.26)),
          band = w * 0.09,
          k = m.scatter * 2.4;
      final buckets = [<double>[], <double>[], <double>[], <double>[]];
      final p = _points;
      for (var j = 0; j < p.length; j += 7) {
        final v = view(
          p[j] + p[j + 3] * k,
          p[j + 1] + p[j + 4] * k,
          p[j + 2] + p[j + 5] * k,
        );
        if (v[2] < near) continue;
        final s = screen(v);
        final d = (s.dx - sweep) / band;
        final al = p[j + 6] * (0.4 + 0.6 * math.exp(-d * d));
        buckets[math.min(3, (al * 4).floor())].addAll([s.dx, s.dy]);
      }
      for (var bi = 0; bi < 4; bi++) {
        if (buckets[bi].isEmpty) continue;
        canvas.drawRawPoints(
          ui.PointMode.points,
          Float32List.fromList(buckets[bi]),
          Paint()
            ..color = inkCol.withValues(
              alpha: _clamp(m.points * (0.25 + bi * 0.25)),
            )
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.square,
        );
      }
    }

    // the ground floor plan, settling onto the paper
    if (m.plan > 0.01) {
      final g = <double>[];
      final l = filmPlan;
      for (var j = 0; j < l.length; j += 4) {
        seg(g, l[j], 0.02, l[j + 1], l[j + 2], 0.02, l[j + 3]);
      }
      lines(g, inkCol, m.plan, 1.3);
    }
  }

  @override
  bool shouldRepaint(FilmPainter old) => old.t != t || old.bottomInset != bottomInset;
}

/// The film as a sliver: the stage holds the screen for [kFilmTravel] viewport heights
/// while `t` runs from 0 to 1 (the website's sticky `.stage`), then scrolls away.
class LandingFilmSliver extends StatelessWidget {
  const LandingFilmSliver({super.key});

  @override
  Widget build(BuildContext context) {
    final calm = MediaQuery.disableAnimationsOf(context);
    return SliverLayoutBuilder(
      builder: (context, c) {
        final stage = c.viewportMainAxisExtent;
        final travel = calm ? 0.0 : stage * kFilmTravel;
        final scrolled = c.scrollOffset.clamp(0.0, travel);
        final t = travel == 0 ? 0.0 : scrolled / travel;
        if (calm) {
          return SliverToBoxAdapter(
            child: FilmStage(t: 0, calm: true, minHeight: stage),
          );
        }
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
                  // the part of the stage still below the screen while the header row is in view
                  child: FilmStage(t: t, hidden: stage - math.min(stage, c.remainingPaintExtent)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// One screen of the film: the scene, a shade under the captions and the captions.
class FilmStage extends StatelessWidget {
  const FilmStage({
    required this.t,
    this.calm = false,
    this.minHeight = 0,
    this.hidden = 0,
    super.key,
  });
  final double t;
  final bool calm;
  final double minHeight;

  /// Height of the stage below the bottom of the screen; captions and the scene stay clear of it.
  final double hidden;

  @override
  Widget build(BuildContext context) {
    final paper = FilmMix(t).paper;
    final pad = MediaQuery.paddingOf(context).bottom;
    final caps = [
      _HeroCaption(out: _out(0)),
      for (var i = 1; i < filmCaps.length; i++)
        _WordCaption(index: i, t: t, calm: calm),
    ];
    final scene = [
      Positioned.fill(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: FilmPainter(t, bottomInset: MediaQuery.sizeOf(context).width > 900 ? 0 : 110 + pad + hidden),
          ),
        ),
      ),
      // a soft shade under the captions so white text reads over the model; gone on the paper
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        height: (minHeight > 0 ? minHeight : 640) * 0.62,
        child: IgnorePointer(
          child: Opacity(
            opacity: _clamp(1 - paper),
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Color(0xB8000000), Color(0x00000000)],
                ),
              ),
            ),
          ),
        ),
      ),
    ];
    if (calm) {
      // reduced motion: the opening frame behind every caption, in order
      return ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Stack(
          children: [
            ...scene,
            Padding(
              padding: EdgeInsets.fromLTRB(16, 96, 16, 120 + pad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final c in caps)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 48),
                      child: c,
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth > 900;
        return Stack(
          fit: StackFit.expand,
          children: [
            ...scene,
            for (final c in caps)
              wide
                  ? Positioned(
                      left: 20,
                      top: 0,
                      bottom: 0,
                      width: 540,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [c],
                      ),
                    )
                  // phones: above the tab bar and the BAID Bot button
                  : Positioned(
                      left: 16,
                      right: 16,
                      bottom: 176 + pad + hidden,
                      child: c,
                    ),
          ],
        );
      },
    );
  }

  double _out(int i) =>
      calm ? 1 : 1 - _clamp((t - (filmCaps[i][1] - 0.04)) / 0.04);
}

TextStyle _capTitle(double size) => TextStyle(
  color: Colors.white,
  fontSize: size,
  height: 1.04,
  fontWeight: FontWeight.w800,
  letterSpacing: -0.03 * size,
);

class _HeroCaption extends StatelessWidget {
  const _HeroCaption({required this.out});
  final double out;

  @override
  Widget build(BuildContext context) {
    final vw = MediaQuery.sizeOf(context).width;
    final h1 = _clamp(vw * 0.056, 36, 66);
    final calm = MediaQuery.disableAnimationsOf(context);
    Widget rise(Widget child, int delayMs) => TweenAnimationBuilder<double>(
      tween: Tween(begin: calm ? 1 : 0, end: 1),
      duration: Duration(milliseconds: calm ? 0 : 700 + delayMs),
      curve: Interval(
        delayMs / (700 + delayMs),
        1,
        curve: const Cubic(.2, .8, .2, 1),
      ),
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 18 * (1 - v)), child: c),
      ),
      child: child,
    );
    return IgnorePointer(
      ignoring: out < 0.5,
      child: Opacity(
        opacity: _clamp(out),
        child: Transform.translate(
          offset: Offset(0, -24 * (1 - out)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              rise(
                const Text(
                  "Ghana's work network",
                  style: TextStyle(
                    color: Color(0xFFBDBDBD),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                50,
              ),
              const SizedBox(height: 14),
              rise(
                Text.rich(
                  const TextSpan(
                    text: 'Hire verified people. ',
                    children: [
                      TextSpan(
                        text: 'Pay only when the work is done.',
                        style: TextStyle(color: Color(0xFF9A9A9A)),
                      ),
                    ],
                  ),
                  style: _capTitle(h1)
                      .copyWith(height: 1.02, letterSpacing: -0.04 * h1),
                ),
                120,
              ),
              const SizedBox(height: 18),
              rise(
                Text(
                  'Find checked electricians, masons, plumbers and 47 more trades anywhere in Ghana. Your money waits safely in escrow and only moves when you say the job is done.',
                  style: TextStyle(
                    color: const Color(0xFFD2D2D2),
                    fontSize: vw <= 560 ? 15 : 16.5,
                    height: 1.55,
                  ),
                ),
                220,
              ),
              const SizedBox(height: 26),
              rise(
                Column(
                  children: [
                    PillButton(
                      label: 'Create your free account',
                      height: 50,
                      onPressed: () => context.push(AppRoutes.signUp),
                    ),
                    const SizedBox(height: 12),
                    PillButton(
                      label: 'I already have an account',
                      height: 50,
                      light: false,
                      onPressed: () => context.push(AppRoutes.signIn),
                    ),
                  ],
                ),
                300,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _capText = [
  (
    'Every badge is checked by hand.',
    'Profile, Ghana Card and trade, reviewed by our team before anyone is verified.',
  ),
  (
    'Money waits safely in escrow.',
    "It's released to the pro only when you approve the work.",
  ),
  (
    'Plan, hire and pay in one place.',
    'Jobs, chats, projects, teams and payments, from the first drawing to the last block.',
  ),
];

/// A caption whose heading comes in word by word, then its line underneath.
class _WordCaption extends StatelessWidget {
  const _WordCaption({
    required this.index,
    required this.t,
    required this.calm,
  });
  final int index;
  final double t;
  final bool calm;

  @override
  Widget build(BuildContext context) {
    final a = filmCaps[index][0], b = filmCaps[index][1];
    final out = 1 - _clamp((t - (b - 0.04)) / 0.04);
    final local = calm ? 1.0 : _clamp((t - a) / ((b - a) * 0.45));
    final shown = calm ? 1.0 : (t < a ? 0.0 : out);
    if (!calm && (t < a - 0.01 || out <= 0)) return const SizedBox.shrink();
    final (title, sub) = _capText[index - 1];
    final words = title.split(' ');
    final n = words.length;
    final size = _clamp(MediaQuery.sizeOf(context).width * 0.044, 30, 54);
    return IgnorePointer(
      child: Opacity(
        opacity: _clamp(shown),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: size * 0.24,
              children: [
                for (var j = 0; j < n; j++)
                  Builder(
                    builder: (_) {
                      final o = _clamp((local * (n + 2) - j) / 2);
                      return Opacity(
                        opacity: o,
                        child: Transform.translate(
                          offset: Offset(0, 10 * (1 - o)),
                          child: Text(words[j], style: _capTitle(size)),
                        ),
                      );
                    },
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Opacity(
              opacity: _clamp((local - 0.6) / 0.4),
              child: Text(
                sub,
                style: const TextStyle(
                  color: Color(0xFFD2D2D2),
                  fontSize: 16.5,
                  height: 1.55,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _sayText =
    'Find a verified mason in Kumasi, agree the price, keep the money safe in escrow and pay when the wall is up.';
const _paper = Color(0xFFF4F4F2);

/// One sentence on paper that darkens word by word while it holds the screen.
class LandingSaySliver extends StatelessWidget {
  const LandingSaySliver({super.key});

  @override
  Widget build(BuildContext context) {
    final calm = MediaQuery.disableAnimationsOf(context);
    return SliverLayoutBuilder(
      builder: (context, c) {
        final stage = c.viewportMainAxisExtent;
        final travel = calm ? 0.0 : stage * kSayTravel;
        final scrolled = c.scrollOffset.clamp(0.0, travel);
        final p = calm ? 1.0 : (travel == 0 ? 0.0 : scrolled / travel);
        final body = SaySentence(p: p, calm: calm);
        if (calm) {
          return SliverToBoxAdapter(
            child: ColoredBox(
              color: _paper,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 96,
                ),
                child: body,
              ),
            ),
          );
        }
        return SliverToBoxAdapter(
          child: ColoredBox(
            color: _paper,
            child: SizedBox(
              height: stage + travel,
              child: Stack(
                children: [
                  Positioned(
                    left: 16,
                    right: 16,
                    top: scrolled,
                    height: stage,
                    child: Align(alignment: Alignment.centerLeft, child: body),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The sentence at progress [p]: each word goes from light grey to near black.
class SaySentence extends StatelessWidget {
  const SaySentence({required this.p, this.calm = false, super.key});
  final double p;
  final bool calm;

  @override
  Widget build(BuildContext context) {
    final words = _sayText.split(' ');
    final n = words.length;
    final size = _clamp(MediaQuery.sizeOf(context).width * 0.05, 30, 60);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1000),
      child: Text.rich(
        TextSpan(
          children: [
            for (var i = 0; i < n; i++)
              TextSpan(
                text: i == n - 1 ? words[i] : '${words[i]} ',
                style: TextStyle(
                  color: _grey(calm ? 1 : _clamp(p * (n + 4) - i - 1)),
                ),
              ),
          ],
        ),
        style: TextStyle(
          fontSize: size,
          height: 1.1,
          letterSpacing: -0.035 * size,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  static Color _grey(double o) {
    final v = _mix(200, 12, o).round();
    return Color.fromARGB(255, v, v, v - 2);
  }
}

const _feats = [
  (
    'Verified professionals',
    'A badge is earned, not bought.',
    'Our team checks the profile, the Ghana Card, certificates and past work by hand before anyone is verified.',
  ),
  (
    'Escrow on every job',
    'Your money moves when you say so.',
    "Pay into escrow before work starts. The pro sees the money is there, and it's released only when you approve the job.",
  ),
  (
    'Projects and teams',
    'Run the whole job in one place.',
    'Companies and project managers assign tasks, track progress, approve reports and pay crews from one dashboard.',
  ),
  (
    'Materials and equipment',
    'Rent machines and buy materials.',
    'Find excavators, trucks, cement, blocks and tools from suppliers near the site.',
  ),
];

/// Four features on paper; each drawing draws itself in as it comes into view.
class LandingFeaturesSliver extends StatelessWidget {
  const LandingFeaturesSliver({super.key});

  @override
  Widget build(BuildContext context) {
    final calm = MediaQuery.disableAnimationsOf(context);
    return SliverMainAxisGroup(
      slivers: [
        const SliverToBoxAdapter(
          child: ColoredBox(
            color: _paper,
            child: SizedBox(height: 8, width: double.infinity),
          ),
        ),
        for (var i = 0; i < _feats.length; i++)
          SliverLayoutBuilder(
            builder: (context, c) {
              // how far the feature has come up the screen: the website's (innerHeight - top) / (innerHeight * .75)
              final p = calm
                  ? 1.0
                  : _clamp(
                      c.remainingPaintExtent /
                          (c.viewportMainAxisExtent * 0.75),
                    );
              return SliverToBoxAdapter(
                child: FeaturePanel(index: i, p: p),
              );
            },
          ),
        const SliverToBoxAdapter(
          child: ColoredBox(
            color: _paper,
            child: SizedBox(height: 56, width: double.infinity),
          ),
        ),
      ],
    );
  }
}

/// One feature: the words, then the drawing on a black panel.
class FeaturePanel extends StatelessWidget {
  const FeaturePanel({required this.index, required this.p, super.key});
  final int index;
  final double p;

  @override
  Widget build(BuildContext context) {
    final (eyebrow, title, body) = _feats[index];
    final size = _clamp(MediaQuery.sizeOf(context).width * 0.032, 26, 40);
    return ColoredBox(
      color: _paper,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 36),
          decoration: BoxDecoration(
            border: index == 0
                ? null
                : const Border(top: BorderSide(color: Color(0x1A000000))),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow,
                style: const TextStyle(
                  color: Color(0xFF6B6B6B),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: TextStyle(
                  color: const Color(0xFF0B0B0C),
                  fontSize: size,
                  height: 1.06,
                  letterSpacing: -0.03 * size,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                body,
                style: const TextStyle(
                  color: Color(0xFF4A4A4A),
                  fontSize: 16,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 20),
              AspectRatio(
                aspectRatio: 4 / 3,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: CustomPaint(painter: DrawingPainter(index, p)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A feature drawing (400 x 300 box) drawn in up to [p], labels last.
class DrawingPainter extends CustomPainter {
  DrawingPainter(this.index, this.p);
  final int index;
  final double p;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF0B0B0C),
    );
    final grid = Paint()
      ..color = const Color(0x0DFFFFFF)
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final d = filmDrawings[index];
    final s = size.width / 400;
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final n = d.lines.length;
    for (var i = 0; i < n; i++) {
      final o = _clamp(p * (n + 3) / n * 1.15 - i / n * 1.1 - 0.05);
      if (o <= 0) continue;
      final pl = d.lines[i];
      final path = Path()..moveTo(pl[0][0] * s, pl[0][1] * s);
      for (var k = 1; k < pl.length; k++) {
        path.lineTo(pl[k][0] * s, pl[k][1] * s);
      }
      if (o >= 1) {
        canvas.drawPath(path, stroke);
        continue;
      }
      var left =
          path.computeMetrics().fold<double>(0, (sum, m) => sum + m.length) * o;
      for (final m in path.computeMetrics()) {
        if (left <= 0) break;
        canvas.drawPath(m.extractPath(0, math.min(left, m.length)), stroke);
        left -= m.length;
      }
    }
    final la = _clamp((p - 0.82) / 0.15);
    if (la <= 0) return;
    for (final (x, y, txt) in d.labels) {
      final tp = TextPainter(
        text: TextSpan(
          text: txt,
          style: TextStyle(
            color: Color.fromRGBO(163, 163, 163, la),
            fontSize: 11 * s,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.06 * 11 * s,
            fontFamily: 'monospace',
            fontFamilyFallback: const ['Menlo', 'Courier'],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      // the website draws SVG text from its baseline
      tp.paint(
        canvas,
        Offset(
          x * s,
          y * s - tp.computeDistanceToActualBaseline(TextBaseline.alphabetic),
        ),
      );
    }
  }

  @override
  bool shouldRepaint(DrawingPainter old) => old.p != p || old.index != index;
}
