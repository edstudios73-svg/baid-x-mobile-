import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_network_image.dart';
import '../../../shared/widgets/baid_ui.dart';
import '../../workspace/presentation/ws_common.dart' show WsInboxCard;
import '../data/sitemart_repository.dart';

/// SiteMart's shared pieces, matching sites/sitemart/js/core.js on the website.

String smMoney(num? v) {
  if (v == null) return '';
  final s = v == v.roundToDouble()
      ? v.toInt().toString()
      : v.toStringAsFixed(2);
  final parts = s.split('.');
  final whole = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (m) => ',',
  );
  return 'GH₵$whole${parts.length > 1 ? '.${parts[1]}' : ''}';
}

String smNum(num? v) => v == null ? '' : smMoney(v).substring(3);

/// Category icons in the same families the website draws.
IconData smCategoryIcon(String? slug, String kind) {
  const m = {
    'cement': Icons.shopping_bag_outlined,
    'quarry-dust': Icons.landscape_outlined,
    'aggregates': Icons.landscape_outlined,
    'sand': Icons.landscape_outlined,
    'blocks': Icons.view_module_outlined,
    'bricks': Icons.view_module_outlined,
    'iron-rods': Icons.straighten,
    'steel': Icons.straighten,
    'roofing': Icons.roofing_outlined,
    'tiles': Icons.grid_view,
    'paint': Icons.format_paint_outlined,
    'electrical': Icons.bolt_outlined,
    'plumbing': Icons.plumbing_outlined,
    'timber': Icons.forest_outlined,
    'glass': Icons.window_outlined,
    'doors-windows': Icons.door_front_door_outlined,
    'concrete-products': Icons.view_module_outlined,
    'insulation': Icons.inventory_2_outlined,
    'other-supplies': Icons.inventory_2_outlined,
    'excavators': Icons.agriculture_outlined,
    'bulldozers': Icons.agriculture_outlined,
    'wheel-loaders': Icons.agriculture_outlined,
    'cranes': Icons.precision_manufacturing_outlined,
    'forklifts': Icons.forklift,
    'graders': Icons.agriculture_outlined,
    'rollers': Icons.local_shipping_outlined,
    'dump-trucks': Icons.local_shipping_outlined,
    'concrete-mixers': Icons.local_shipping_outlined,
    'concrete-pumps': Icons.local_shipping_outlined,
    'drilling': Icons.settings_outlined,
    'generators': Icons.electrical_services_outlined,
    'compactors': Icons.settings_outlined,
    'tractors': Icons.agriculture_outlined,
    'industrial': Icons.settings_outlined,
  };
  return m[slug] ??
      (kind == 'equipment'
          ? Icons.agriculture_outlined
          : Icons.inventory_2_outlined);
}

/// The price line a card shows: per unit for materials, per day/hour/week or the sale price for equipment.
(String, String) smPriceLine(SmItem i) {
  if (i.equipment) {
    for (final (k, per) in [
      ('daily_rate', '/day'),
      ('hourly_rate', '/hour'),
      ('weekly_rate', '/week'),
    ]) {
      if ((i.n(k) ?? 0) > 0) return (smMoney(i.n(k)), per);
    }
    if ((i.n('sale_price') ?? 0) > 0) return (smMoney(i.n('sale_price')), '');
    return ('Ask for price', '');
  }
  return (i.price ?? 0) > 0
      ? (smMoney(i.price), i.unit == null ? '' : '/${smUnit(i.unit)}')
      : ('Ask for price', '');
}

/// The SiteMart sections, as the website's top bar (Home, Marketplace, Equipment, Real Estate, Logistics, Dashboard).
class SmNav extends StatelessWidget {
  const SmNav({required this.active, super.key});
  final String active;
  static const items = [
    ('home', 'Home', '/sitemart'),
    ('market', 'Marketplace', '/sitemart/browse/material'),
    ('equipment', 'Equipment', '/sitemart/browse/equipment'),
    ('property', 'Real Estate', '/sitemart/property'),
    ('logistics', 'Logistics', '/sitemart/logistics'),
    ('account', 'Dashboard', '/sitemart/account'),
  ];
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 40,
    child: ListView(
      scrollDirection: Axis.horizontal,
      children: [
        for (final (k, l, path) in items)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: SmChip(
              l,
              on: k == active,
              onTap: k == active ? null : () => context.go(path),
            ),
          ),
      ],
    ),
  );
}

class SmChip extends StatelessWidget {
  const SmChip(this.label, {this.on = false, this.onTap, super.key});
  final String label;
  final bool on;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    child: Material(
      color: on ? Colors.white : const Color(0x0FFFFFFF),
      shape: StadiumBorder(
        side: BorderSide(color: on ? Colors.white : const Color(0x24FFFFFF)),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: on ? Colors.black : const Color(0xFFE6E6E6),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Page frame: back, the SiteMart name, its sections, then the content.
class SmScaffold extends StatelessWidget {
  const SmScaffold({
    required this.active,
    required this.children,
    this.onRefresh,
    super.key,
  });
  final String active;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  @override
  Widget build(BuildContext context) {
    final list = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 60),
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 10),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                onPressed: () =>
                    context.canPop() ? context.pop() : context.go('/home'),
              ),
              const Text(
                'SiteMart',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.3,
                ),
              ),
            ],
          ),
        ),
        SmNav(active: active),
        const SizedBox(height: 8),
        ...children,
      ],
    );
    return Scaffold(
      body: AppBackdrop(
        art: true,
        child: SafeArea(
          bottom: false,
          child: onRefresh == null
              ? list
              : RefreshIndicator(
                  color: Colors.black,
                  backgroundColor: Colors.white,
                  onRefresh: onRefresh!,
                  child: list,
                ),
        ),
      ),
    );
  }
}

class SmHeading extends StatelessWidget {
  const SmHeading(
    this.eyebrow,
    this.title, {
    this.text,
    this.action,
    super.key,
  });
  final String eyebrow, title;
  final String? text;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 22, 2, 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow.toUpperCase(),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.6,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.5,
                ),
              ),
              if (text != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    text!,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 13.5,
                      height: 1.4,
                    ),
                  ),
                ),
            ],
          ),
        ),
        ?action,
      ],
    ),
  );
}

/// A two-column grid that keeps cards readable on small and large phones.
class SmGrid extends StatelessWidget {
  const SmGrid({required this.children, this.minWidth = 160, super.key});
  final List<Widget> children;
  final double minWidth;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final cols = (box.maxWidth / minWidth).floor().clamp(2, 5);
      final w = (box.maxWidth - (cols - 1) * 10) / cols;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [for (final c in children) SizedBox(width: w, child: c)],
      );
    },
  );
}

/// The listing card (`.card` on the website).
class SmItemCard extends StatelessWidget {
  const SmItemCard(this.item, {super.key});
  final SmItem item;
  @override
  Widget build(BuildContext context) {
    final i = item;
    final (price, per) = smPriceLine(i);
    final meta = i.equipment
        ? [
            i.rent && i.sale
                ? 'Rent or buy'
                : i.rent
                ? 'For rent'
                : i.sale
                ? 'For sale'
                : '',
            if (i.n('year') != null) '${i.n('year')}',
            '${i.raw['manufacturer'] ?? ''}',
          ].where((s) => s.isNotEmpty).toList()
        : [
            if (i.n('min_order') != null)
              'Min. ${smNum(i.n('min_order'))} ${smUnit(i.unit, i.n('min_order')!)}'
                  .trim(),
            if (i.bulk.isNotEmpty) 'Bulk prices',
          ];
    return Semantics(
      button: true,
      label: '${i.name}, $price$per',
      child: GlassBox(
        padding: EdgeInsets.zero,
        onTap: () => context.push('/sitemart/item/${i.kind}/${i.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(22),
                    ),
                    child: i.images.isEmpty
                        ? Container(
                            color: const Color(0xFF161616),
                            child: Icon(
                              smCategoryIcon(i.categorySlug, i.kind),
                              size: 34,
                              color: const Color(0xFF5C5C5C),
                            ),
                          )
                        : AppNetworkImage(url: i.images.first),
                  ),
                  if (i.supplier.verified)
                    const Positioned(
                      left: 8,
                      top: 8,
                      child: Pill('Verified', tone: PillTone.ok),
                    ),
                  if (i.raw['featured'] == true)
                    const Positioned(right: 8, top: 8, child: Pill('Featured')),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (i.category ?? (i.equipment ? 'Equipment' : 'Material'))
                        .toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: .8,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    i.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: price,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        TextSpan(
                          text: per,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (meta.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [for (final m in meta) _MetaTag(m)],
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      i.supplier.name,
                      if (i.supplier.place.isNotEmpty)
                        i.supplier.place.split(',').first,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaTag extends StatelessWidget {
  const _MetaTag(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(99),
      border: Border.all(color: const Color(0x24FFFFFF)),
    ),
    child: Text(
      text,
      style: const TextStyle(fontSize: 11, color: Color(0xFFD4D4D4)),
    ),
  );
}

/// The supplier chip (`.sup`).
class SmSupplierTile extends StatelessWidget {
  const SmSupplierTile(this.s, {super.key});
  final SmSupplier s;
  @override
  Widget build(BuildContext context) => GlassBox(
    padding: const EdgeInsets.all(12),
    radius: 16,
    onTap: () => context.push('/sitemart/supplier/${s.id}'),
    child: Row(
      children: [
        InitialsAvatar(name: s.name, photoUrl: s.logo, size: 44, radius: 13),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                '${s.verified ? 'Verified business' : 'Not yet verified'} · ${s.place.isEmpty ? 'Ghana' : s.place.split(',').first}',
                style: TextStyle(
                  fontSize: 12,
                  color: s.verified ? AppColors.green : AppColors.muted,
                ),
              ),
            ],
          ),
        ),
        const Icon(Icons.chevron_right, color: AppColors.muted),
      ],
    ),
  );
}

/// What the trust level means, in words (`.trust` on the website).
class SmTrust extends StatelessWidget {
  const SmTrust(this.level, {super.key});
  final String? level;
  @override
  Widget build(BuildContext context) {
    final t = smTrust[level] ?? smTrust['unverified']!;
    final ok = level == 'verified_business',
        warn = level == null || level == 'unverified';
    return GlassBox(
      radius: 16,
      padding: const EdgeInsets.all(12),
      borderColor: ok
          ? const Color(0x7334D399)
          : warn
          ? const Color(0x66FCA5A5)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (ok)
                const Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: Icon(
                    Icons.verified_user_outlined,
                    size: 18,
                    color: AppColors.green,
                  ),
                ),
              Text(
                t.$1,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: ok ? const Color(0xFFD1FAE5) : Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            t.$2,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.muted,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class SmEmpty extends StatelessWidget {
  const SmEmpty({
    required this.title,
    required this.text,
    this.action,
    super.key,
  });
  final String title, text;
  final Widget? action;
  @override
  Widget build(BuildContext context) => DashedCard(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 30),
    child: Column(
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.muted, height: 1.4),
        ),
        if (action != null) ...[const SizedBox(height: 12), action!],
      ],
    ),
  );
}

class SmSkeleton extends StatelessWidget {
  const SmSkeleton({this.height = 220, super.key});
  final double height;
  @override
  Widget build(BuildContext context) => Container(
    height: height,
    decoration: BoxDecoration(
      color: const Color(0x0BFFFFFF),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: AppColors.lineGlass),
    ),
  );
}

/// The labelled tracking example (website trackingExample()). It is an example, never a real order.
class SmTrackingExample extends StatelessWidget {
  const SmTrackingExample({super.key});
  static const _stops = [
    ('Order confirmed', 'Accra, Ghana', 'check', 'Mon 08:12'),
    ('Payment secured in escrow', 'BAID X', 'check', 'Mon 08:13'),
    ('Loaded and dispatched', 'Tema, Ghana', 'check', 'Mon 14:40'),
    ('Border checkpoint', 'Aflao, Ghana / Lomé, Togo', 'check', 'Tue 09:05'),
    ('Last GPS position', 'Near Cotonou, Benin', 'gps', 'Tue 18:22'),
    ('Border checkpoint', 'Seme, Benin / Nigeria', 'est', 'Wed, estimated'),
    ('Delivered', 'Lagos, Nigeria', 'est', 'Thu, estimated'),
  ];
  @override
  Widget build(BuildContext context) => GlassBox(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Example shipment',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            Pill('Example only, not a real order'),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          '600 bags of cement from Tema to Lagos. Tracking opens in a later phase; this shows how it will read.',
          style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.4),
        ),
        const SizedBox(height: 12),
        for (var k = 0; k < _stops.length; k++)
          _Stop(_stops[k], last: k == _stops.length - 1),
        const Divider(color: AppColors.lineGlass, height: 20),
        const Wrap(
          spacing: 14,
          runSpacing: 8,
          children: [
            _Legend('check', 'Checkpoint confirmed by the transport company'),
            _Legend('gps', 'Live GPS from the vehicle'),
            _Legend('est', 'Estimated, not confirmed'),
          ],
        ),
      ],
    ),
  );
}

class _Dot extends StatelessWidget {
  const _Dot(this.how, {this.size = 18});
  final String how;
  final double size;
  @override
  Widget build(BuildContext context) => switch (how) {
    'check' => Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
    ),
    'gps' => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.bg,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: size * .28),
      ),
    ),
    _ => CustomPaint(size: Size.square(size), painter: _DashedRing()),
  };
}

class _DashedRing extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0x99FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final r = Rect.fromLTWH(1, 1, size.width - 2, size.height - 2);
    for (var a = 0.0; a < 6.283; a += .785) {
      canvas.drawArc(r, a, .45, false, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Stop extends StatelessWidget {
  const _Stop(this.s, {this.last = false});
  final (String, String, String, String) s;
  final bool last;
  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 22,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: _Dot(s.$3),
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 2),
                    color: s.$3 == 'check'
                        ? const Color(0x59FFFFFF)
                        : const Color(0x26FFFFFF),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.$1,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                Text(
                  s.$2,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
        Text(
          s.$4,
          style: const TextStyle(fontSize: 12, color: AppColors.muted),
        ),
      ],
    ),
  );
}

class _Legend extends StatelessWidget {
  const _Legend(this.how, this.text);
  final String how, text;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _Dot(how, size: 14),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          text,
          style: const TextStyle(fontSize: 12, color: Color(0xFFD0D0D0)),
        ),
      ),
    ],
  );
}

/// The way into SiteMart from every member Home.
class SiteMartHomeCard extends StatelessWidget {
  const SiteMartHomeCard({super.key});
  @override
  Widget build(BuildContext context) => WsInboxCard(
    icon: Icons.storefront_outlined,
    title: 'SiteMart',
    sub: 'Building materials and equipment from verified suppliers',
    count: 0,
    onTap: () => context.push('/sitemart'),
  );
}
