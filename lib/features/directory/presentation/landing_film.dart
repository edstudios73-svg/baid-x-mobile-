import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_routes.dart';
import '../../../shared/widgets/baid_ui.dart';
import 'film_data.dart';

/// Signed-out Home, matching the website landing (js/film.js, css/landing.css):
/// one building site driven by scroll. At dusk it is solid and shaded; a line of
/// light scans down it and leaves a white wireframe; the floors lift apart into an
/// exploded view with glass panels, come back together, and the camera settles over
/// the ground floor plan in glowing white lines on black. Captions come in word by
/// word. The four feature cards after it are glass product examples that rise in
/// quickly when they come into view. The model comes from film_data.dart (the
/// website's scripts/build-film.py). Reduced motion gets the opening frame and every
/// caption, and the cards shown at once.

/// Camera keys: progress, yaw (deg), pitch (deg), distance (m), target height (m), target x (m).
const List<List<double>> filmKeys = [
  [0, 38, 10, 36, 5.5, 7.5],
  [0.25, 24, 16, 28, 5, 7],
  [0.5, -6, 22, 31, 7.5, 6],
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

/// How far the film holds the screen, in viewport heights (short, so it never drags).
const double kFilmTravel = 2.6;

double _clamp(double v, [double a = 0, double b = 1]) =>
    v < a ? a : (v > b ? b : v);
double _smooth(double a, double b, double x) {
  final t = _clamp((x - a) / (b - a));
  return t * t * (3 - 2 * t);
}

double _mix(double a, double b, double t) => a + (b - a) * t;

/// The layers of the film at progress [t].
class FilmMix {
  FilmMix(double t)
    : solid = 1 - _smooth(0.16, 0.32, t),
      wire = _smooth(0.14, 0.28, t) * (1 - _smooth(0.8, 0.9, t)),
      glow = _smooth(0.12, 0.15, t) * (1 - _smooth(0.33, 0.37, t)),
      glass = _smooth(0.36, 0.48, t) * (1 - _smooth(0.66, 0.78, t)),
      explode = _smooth(0.38, 0.54, t) * (1 - _smooth(0.62, 0.78, t)),
      plan = _smooth(0.78, 0.92, t);
  final double solid, wire, glow, glass, explode, plan;
}

/// Which floor each piece belongs to, for the exploded view: 0 = ground slab and
/// everything off the building (scaffold, crane), 1 = ground floor, 2 = first floor
/// slab and upper floor, 3 = roof beams. Each level lifts [_kLift] metres more.
const double _kLift = 2.6;
int _level(double x, double y, double z) =>
    x < -0.45 || x > 10.45 || z < -0.45 || z > 7.45 || y < 0.25
    ? 0
    : y < 3.2
    ? 1
    : y < 6
    ? 2
    : 3;
final List<int> _eLv = [
  for (var i = 0; i < filmEdges.length; i += 6)
    _level(
      (filmEdges[i] + filmEdges[i + 3]) / 2,
      (filmEdges[i + 1] + filmEdges[i + 4]) / 2,
      (filmEdges[i + 2] + filmEdges[i + 5]) / 2,
    ),
];
final List<int> _fLv = [
  for (var i = 0; i < filmFaces.length; i += 12)
    _level(
      (filmFaces[i] + filmFaces[i + 3] + filmFaces[i + 6] + filmFaces[i + 9]) / 4,
      (filmFaces[i + 1] + filmFaces[i + 4] + filmFaces[i + 7] + filmFaces[i + 10]) / 4,
      (filmFaces[i + 2] + filmFaces[i + 5] + filmFaces[i + 8] + filmFaces[i + 11]) / 4,
    ),
];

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
    // background: dusk -> black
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
    const inkCol = Colors.white;

    // ground grid
    final gridA = 0.06 * m.solid + 0.24 * m.wire + 0.12 * m.plan;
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

    // solid faces, far to near, lit from the low sun on the left; in the exploded
    // view the same faces come back as faint glass panels
    if (m.solid > 0.01 || m.glass > 0.01) {
      const lx = -0.55, ly = 0.62, lz = 0.56;
      final list = <(double, Path, int, double)>[];
      final q = filmFaces;
      for (var j = 0; j < q.length; j += 12) {
        final o = _fLv[j ~/ 12] * _kLift * m.explode;
        final vs = [
          view(q[j], q[j + 1] + o, q[j + 2]),
          view(q[j + 3], q[j + 4] + o, q[j + 5]),
          view(q[j + 6], q[j + 7] + o, q[j + 8]),
          view(q[j + 9], q[j + 10] + o, q[j + 11]),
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
          lit,
        ));
      }
      list.sort((x, y) => y.$1.compareTo(x.$1));
      final paint = Paint();
      if (m.solid > 0.01) {
        for (final (_, path, v, _) in list) {
          paint.color = Color.fromRGBO(v, v, math.min(255, v + 3), m.solid);
          canvas.drawPath(path, paint);
        }
      }
      if (m.glass > 0.01) {
        for (final (_, path, _, lit) in list) {
          paint.color = Colors.white.withValues(
            alpha: _clamp(m.glass * (0.05 + 0.13 * lit)),
          );
          canvas.drawPath(path, paint);
        }
      }
    }

    // wireframe, lifted floor by floor in the exploded view, with the line of light
    // scanning top to bottom
    final wireA = 0.14 * m.solid + 0.85 * m.wire;
    final scanY = _mix(8.5, -0.5, _clamp((t - 0.14) / 0.2));
    if (wireA > 0.01 || m.glow > 0.01) {
      final g = <double>[];
      final glow = [<double>[], <double>[], <double>[]];
      final e = filmEdges;
      for (var j = 0; j < e.length; j += 6) {
        final o = _eLv[j ~/ 6] * _kLift * m.explode;
        final before = g.length;
        seg(g, e[j], e[j + 1] + o, e[j + 2], e[j + 3], e[j + 4] + o, e[j + 5]);
        if (m.glow > 0.01 && g.length > before) {
          final d = ((e[j + 1] + e[j + 4]) / 2 - scanY).abs();
          if (d < 1) {
            glow[math.min(2, ((1 - d) * 3).floor())].addAll(g.sublist(before));
          }
        }
      }
      if (wireA > 0.01) {
        lines(g, m.solid > 0.5 ? const Color(0xFFD9D9DC) : inkCol, wireA, 1);
      }
      for (var k = 0; k < 3; k++) {
        lines(glow[k], Colors.white, m.glow * (0.35 + k * 0.32), 2);
      }
    }

    // the ground floor plan, settling in glowing white lines on the black
    if (m.plan > 0.01) {
      final g = <double>[];
      final l = filmPlan;
      for (var j = 0; j < l.length; j += 4) {
        seg(g, l[j], 0.02, l[j + 1], l[j + 2], 0.02, l[j + 3]);
      }
      lines(g, inkCol, m.plan * 0.12, 5);
      lines(g, inkCol, m.plan, 1.4);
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
      // a soft shade under the captions so white text reads over the model
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        height: (minHeight > 0 ? minHeight : 640) * 0.62,
        child: IgnorePointer(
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
      duration: Duration(milliseconds: calm ? 0 : 350 + delayMs),
      curve: Interval(
        delayMs / (350 + delayMs),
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
                0,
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
                40,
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
                80,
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
                120,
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

/// Four features on a solid black band; each card is a glass product example.
class LandingFeaturesSliver extends StatelessWidget {
  const LandingFeaturesSliver({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedSliver(
      decoration: const BoxDecoration(color: Color(0xFF060606)),
      sliver: SliverPadding(
        padding: const EdgeInsets.only(top: 8, bottom: 48),
        sliver: SliverList.list(
          children: [
            for (var i = 0; i < _feats.length; i++) FeaturePanel(index: i),
          ],
        ),
      ),
    );
  }
}

/// One feature: the words, then a glass example card that rises in quickly
/// (250 ms, rows 40 ms apart) the first time it comes into view.
class FeaturePanel extends StatefulWidget {
  const FeaturePanel({required this.index, super.key});
  final int index;

  @override
  State<FeaturePanel> createState() => _FeaturePanelState();
}

class _FeaturePanelState extends State<FeaturePanel>
    with SingleTickerProviderStateMixin {
  // 250 ms for the card, rows start 40 ms apart and take 200 ms each
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 370),
  );
  ScrollPosition? _pos;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _in.value = 1;
      return;
    }
    final pos = Scrollable.maybeOf(context)?.position;
    if (pos != _pos) {
      _pos?.removeListener(_check);
      _pos = pos?..addListener(_check);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  void _check() {
    if (!mounted || _in.isAnimating || _in.value > 0) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    // the website's IntersectionObserver threshold: a fifth of it on screen
    if (top + box.size.height * 0.2 < MediaQuery.sizeOf(context).height) {
      _pos?.removeListener(_check);
      _in.forward();
    }
  }

  @override
  void dispose() {
    _pos?.removeListener(_check);
    _in.dispose();
    super.dispose();
  }

  Widget _row(int k, Widget child) {
    final a = CurvedAnimation(
      parent: _in,
      curve: Interval(k * 40 / 370, (k * 40 + 200) / 370, curve: Curves.easeOut),
    );
    return AnimatedBuilder(
      animation: a,
      builder: (_, c) => Opacity(
        opacity: a.value,
        child: Transform.translate(offset: Offset(0, 6 * (1 - a.value)), child: c),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final (eyebrow, title, body) = _feats[widget.index];
    final size = _clamp(MediaQuery.sizeOf(context).width * 0.032, 26, 40);
    final card = CurvedAnimation(
      parent: _in,
      curve: const Interval(0, 250 / 370, curve: Cubic(.2, .8, .2, 1)),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 32),
        decoration: BoxDecoration(
          border: widget.index == 0
              ? null
              : const Border(top: BorderSide(color: Color(0x1AFFFFFF))),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              eyebrow,
              style: const TextStyle(
                color: Color(0xFFA3A3A3),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: TextStyle(
                color: Colors.white,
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
                color: Color(0xFFB0B0B0),
                fontSize: 16,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 20),
            AnimatedBuilder(
              animation: card,
              builder: (_, c) => Opacity(
                opacity: card.value,
                child: Transform.translate(
                  offset: Offset(0, 16 * (1 - card.value)),
                  child: Transform.scale(
                    scale: 0.98 + 0.02 * card.value,
                    child: c,
                  ),
                ),
              ),
              child: _GlassCard(
                child: _Mock(index: widget.index, row: _row),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The glass card around an example, with its small "Example" label.
class _GlassCard extends StatelessWidget {
  const _GlassCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0x12FFFFFF),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0x29FFFFFF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0xCC000000),
            blurRadius: 60,
            offset: Offset(0, 30),
            spreadRadius: -30,
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          child,
          const Positioned(
            top: -8,
            right: -6,
            child: Text(
              'EXAMPLE',
              style: TextStyle(
                color: Color(0xFF6F6F6F),
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const _mkSmall = TextStyle(color: Color(0xFF9A9A9A), fontSize: 12.5);
const _mkText = TextStyle(color: Colors.white, fontSize: 14);
const _mkBold = TextStyle(
  color: Colors.white,
  fontSize: 14,
  fontWeight: FontWeight.w700,
);
const _tabular = [FontFeature.tabularFigures()];

/// A status pill: on (white), plain (glass) or dim.
class _Pill extends StatelessWidget {
  const _Pill(this.label, {this.on = false, this.dim = false});
  final String label;
  final bool on, dim;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: on ? Colors.white : const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: on ? Colors.white : const Color(0x2EFFFFFF)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: on
              ? Colors.black
              : (dim ? const Color(0xFF8A8A8A) : Colors.white),
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// A row on a faint glass tile.
class _Tile extends StatelessWidget {
  const _Tile({required this.children, this.padding = 12});
  final List<Widget> children;
  final double padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: padding),
      decoration: BoxDecoration(
        color: const Color(0x0AFFFFFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x14FFFFFF)),
      ),
      child: Row(children: children),
    );
  }
}

/// The four examples, the same content as the website's `.mk` cards.
class _Mock extends StatelessWidget {
  const _Mock({required this.index, required this.row});
  final int index;
  final Widget Function(int k, Widget child) row;

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    const rowGap = SizedBox(height: 8);
    switch (index) {
      case 0:
        const checks = [
          'Profile reviewed',
          'Ghana Card checked',
          'Trade certificate',
          'Past work seen',
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0x1FFFFFFF),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0x38FFFFFF)),
                    ),
                    child: const Text(
                      'KA',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Kwame Asante', style: _mkBold),
                        SizedBox(height: 2),
                        Text('Electrician · Kumasi', style: _mkSmall),
                      ],
                    ),
                  ),
                  const _Pill('Verified', on: true),
                ],
              ),
            ),
            gap,
            for (var k = 0; k < checks.length; k++) ...[
              if (k > 0) rowGap,
              row(
                k,
                _Tile(
                  padding: 10,
                  children: [
                    Container(
                      width: 20,
                      height: 20,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(checks[k], style: _mkText),
                  ],
                ),
              ),
            ],
          ],
        );
      case 1:
        Widget step(String label, bool done) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 4,
                decoration: BoxDecoration(
                  color: done ? Colors.white : const Color(0x1FFFFFFF),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                label,
                style: TextStyle(
                  color: done ? Colors.white : const Color(0xFF8A8A8A),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 10, right: 64),
              child: Text(
                'Job BX-10482 · Rewiring, East Legon',
                style: _mkSmall,
              ),
            ),
            gap,
            const Row(
              children: [
                Expanded(
                  child: Text(
                    'GH₵900',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 38,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.1,
                      fontFeatures: _tabular,
                    ),
                  ),
                ),
                _Pill('Held in escrow'),
              ],
            ),
            gap,
            Row(
              children: [
                step('Paid in', true),
                const SizedBox(width: 6),
                step('Work done', true),
                const SizedBox(width: 6),
                step('Released', false),
              ],
            ),
            gap,
            Container(
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(99),
              ),
              child: const Text(
                'Approve and release',
                style: TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        );
      case 2:
        const tasks = [
          ('Foundation', 'Done', true, false),
          ('Blockwork', 'In progress', false, false),
          ('Roofing', 'To do', false, true),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 10, right: 64),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Site A-01 · East Legon', style: _mkBold),
                  ),
                  Text('64%', style: _mkSmall),
                ],
              ),
            ),
            gap,
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: const SizedBox(
                height: 6,
                child: LinearProgressIndicator(
                  value: 0.64,
                  backgroundColor: Color(0x1AFFFFFF),
                  color: Colors.white,
                ),
              ),
            ),
            gap,
            for (var k = 0; k < tasks.length; k++) ...[
              if (k > 0) rowGap,
              row(
                k,
                _Tile(
                  children: [
                    Expanded(
                      child: Text(
                        tasks[k].$1,
                        style: _mkText.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    _Pill(tasks[k].$2, on: tasks[k].$3, dim: tasks[k].$4),
                  ],
                ),
              ),
            ],
          ],
        );
      default:
        const items = [
          (Icons.agriculture_outlined, 'Excavator', 'Tema · per day', 'GH₵2,500'),
          (Icons.shopping_bag_outlined, 'Cement, 50 kg', 'Accra · per bag', 'GH₵95'),
          (Icons.view_module_outlined, 'Sandcrete blocks', 'Kasoa · per block', 'GH₵7'),
        ];
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var k = 0; k < items.length; k++) ...[
                if (k > 0) rowGap,
                row(
                  k,
                  _Tile(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: const Color(0x14FFFFFF),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0x29FFFFFF)),
                        ),
                        child: Icon(items[k].$1, size: 22, color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(items[k].$2, style: _mkBold),
                            const SizedBox(height: 2),
                            Text(items[k].$3, style: _mkSmall),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        items[k].$4,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          fontFeatures: _tabular,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
    }
  }
}
