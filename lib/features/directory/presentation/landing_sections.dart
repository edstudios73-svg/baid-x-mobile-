import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_routes.dart';

/// How it works and Who it's for, after the film on the signed-out Home, the same
/// as the website landing's `#lp-how` and `#lp-for` (css/landing.css, js/landing.js).
/// Each section comes in the first time it reaches the screen: the heading word by
/// word, then the cards one after another (60 ms apart), each icon popping in, and
/// on How it works a line drawing down through the steps. All inside half a second.
/// The role icons are the ones the members' console uses for each profile type.
/// Reduced motion shows everything at once.

const _steps = [
  (
    Icons.search_rounded,
    'Step 1',
    'Find someone verified',
    'Search by trade and town. Every badge is earned through checks our team does by hand.',
  ),
  (
    Icons.lock_outline_rounded,
    'Step 2',
    'Pay into escrow',
    'Fund the job up front. Your pro can see the money is ready, and we keep it safe while they work.',
  ),
  (
    Icons.account_balance_wallet_outlined,
    'Step 3',
    'Approve, and they get paid',
    'Happy with the work? Release the payment in one tap. It goes to their wallet, ready to cash out to mobile money.',
  ),
];

const _roles = [
  (
    Icons.engineering_outlined,
    'Workers',
    'Find work near you, and know the money is there before you start.',
  ),
  (
    Icons.apartment_rounded,
    'Companies',
    'Run projects, build crews and sign off every payment.',
  ),
  (
    Icons.assignment_ind_outlined,
    'Project managers',
    'Keep crews, tasks and site reports in one place.',
  ),
  (
    Icons.local_shipping_outlined,
    'Suppliers',
    'Sell or rent materials and equipment to real projects.',
  ),
  (
    Icons.home_outlined,
    'Clients',
    'Hire for your home without paying anyone up front.',
  ),
];

/// Both sections as one sliver, on plain black.
class LandingSectionsSliver extends StatelessWidget {
  const LandingSectionsSliver({super.key});

  @override
  Widget build(BuildContext context) {
    return SliverList.list(
      children: const [
        LandingSection(title: 'How it works', kind: LandingSectionKind.steps),
        LandingSection(title: "Who it's for", kind: LandingSectionKind.roles),
      ],
    );
  }
}

enum LandingSectionKind { steps, roles }

/// One section that comes in as it reaches the screen.
class LandingSection extends StatefulWidget {
  const LandingSection({required this.title, required this.kind, super.key});
  final String title;
  final LandingSectionKind kind;

  @override
  State<LandingSection> createState() => _LandingSectionState();
}

class _LandingSectionState extends State<LandingSection>
    with SingleTickerProviderStateMixin {
  // the website's timings: words 45 ms apart, cards from 80 ms, 60 ms apart, 300 ms each
  static const _total = 800;
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _total),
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
    // the website's IntersectionObserver threshold: about a sixth of it on screen
    if (top + box.size.height * 0.15 < MediaQuery.sizeOf(context).height) {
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

  Animation<double> _span(
    int startMs,
    int lengthMs, [
    Curve curve = const Cubic(.2, .8, .2, 1),
  ]) => CurvedAnimation(
    parent: _in,
    curve: Interval(
      startMs / _total,
      ((startMs + lengthMs) / _total).clamp(0.0, 1.0),
      curve: curve,
    ),
  );

  Widget _rise(
    Animation<double> a,
    Widget child, {
    double dy = 18,
    double scale = 0.98,
  }) => AnimatedBuilder(
    animation: a,
    builder: (_, c) => Opacity(
      opacity: a.value.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, dy * (1 - a.value)),
        child: Transform.scale(scale: scale + (1 - scale) * a.value, child: c),
      ),
    ),
    child: child,
  );

  Widget _icon(int i, IconData icon) {
    final a = _span(160 + i * 60, 300, const Cubic(.3, 1.5, .5, 1));
    return AnimatedBuilder(
      animation: a,
      builder: (_, c) => Opacity(
        opacity: a.value.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.6 + 0.4 * a.value, child: c),
      ),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0x2EFFFFFF)),
        ),
        child: Icon(icon, size: 22, color: Colors.white),
      ),
    );
  }

  BoxDecoration _glass(double radius) => BoxDecoration(
    color: const Color(0x12FFFFFF),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: const Color(0x29FFFFFF)),
  );

  @override
  Widget build(BuildContext context) {
    final size = (MediaQuery.sizeOf(context).width * 0.042).clamp(28.0, 44.0);
    final words = widget.title.split(' ');
    final heading = Wrap(
      spacing: size * 0.24,
      children: [
        for (var j = 0; j < words.length; j++)
          _rise(
            _span(j * 45, 220),
            Text(
              words[j],
              style: TextStyle(
                color: Colors.white,
                fontSize: size,
                height: 1.06,
                letterSpacing: -0.03 * size,
                fontWeight: FontWeight.w800,
              ),
            ),
            dy: 12,
            scale: 1,
          ),
      ],
    );
    final steps = widget.kind == LandingSectionKind.steps;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 52, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading,
          const SizedBox(height: 20),
          if (steps) _stepList() else _roleList(context),
        ],
      ),
    );
  }

  Widget _stepList() {
    final line = _span(300, 450);
    return Stack(
      children: [
        // the line that runs down through the three steps
        Positioned(
          left: 40,
          top: 38,
          bottom: 38,
          child: AnimatedBuilder(
            animation: line,
            builder: (_, _) => Align(
              alignment: Alignment.topCenter,
              child: FractionallySizedBox(
                heightFactor: line.value.clamp(0.0, 1.0),
                child: Container(
                  width: 1,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.white, Color(0x26FFFFFF)],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Column(
          children: [
            for (var i = 0; i < _steps.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _rise(
                _span(80 + i * 60, 300),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                  // solid like the website's blurred glass, so the line shows only between the steps
                  decoration: _glass(18).copyWith(color: const Color(0xFF141414)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _icon(i, _steps[i].$1),
                      const SizedBox(height: 14),
                      Text(
                        _steps[i].$2,
                        style: const TextStyle(
                          color: Color(0xFFA3A3A3),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _steps[i].$3,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _steps[i].$4,
                        style: const TextStyle(
                          color: Color(0xFFA9A9A9),
                          fontSize: 13.5,
                          height: 1.55,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _roleList(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < _roles.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _rise(
            _span(80 + i * 60, 300),
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => context.push(AppRoutes.signUp),
                child: Ink(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: _glass(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _icon(i, _roles[i].$1),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _roles[i].$2,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _roles[i].$3,
                              style: const TextStyle(
                                color: Color(0xFFA5A5A5),
                                fontSize: 13,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
