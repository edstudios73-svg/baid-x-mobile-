import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_network_image.dart';
import '../../../shared/widgets/baid_ui.dart';
import '../../account/presentation/account_sheets.dart'
    show friendlyError, toast;
import '../data/sitemart_repository.dart';
import 'sitemart_widgets.dart';

/// SiteMart pages, matching sites/sitemart/js/site.js on the website (Phase 1 of docs/sitemart/ARCHITECTURE.md).

const smRegions = [
  'Greater Accra',
  'Ashanti',
  'Western',
  'Central',
  'Eastern',
  'Volta',
  'Northern',
  'Upper East',
  'Upper West',
  'Bono',
  'Bono East',
  'Ahafo',
  'Oti',
  'Savannah',
  'North East',
  'Western North',
];

Widget _failed(String what, VoidCallback retry) => SmEmpty(
  title: "We couldn't load $what",
  text: 'Check your connection and try again.',
  action: SmallPill('Try again', onTap: retry),
);

class SmallPill extends StatelessWidget {
  const SmallPill(
    this.label, {
    required this.onTap,
    this.light = false,
    super.key,
  });
  final String label;
  final VoidCallback? onTap;
  final bool light;
  @override
  Widget build(BuildContext context) => PillButton(
    label: label,
    onPressed: onTap,
    light: light,
    expand: false,
    height: 40,
  );
}

/* ---------- home ---------- */
class SiteMartHomeScreen extends ConsumerWidget {
  const SiteMartHomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(smHomeProvider);
    final search = TextEditingController();
    void go(String q) => q.trim().isEmpty
        ? null
        : context.push(
            '/sitemart/search?q=${Uri.encodeQueryComponent(q.trim())}',
          );
    Widget tiles(String kind) => home.when(
      loading: () => const SmSkeleton(height: 110),
      error: (e, _) => const SizedBox.shrink(),
      data: (h) => SmGrid(
        minWidth: 150,
        children: [
          for (final c in h.categories.where((c) => c.kind == kind))
            GlassBox(
              radius: 18,
              padding: const EdgeInsets.all(14),
              onTap: () => context.push('/sitemart/browse/$kind?cat=${c.slug}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    smCategoryIcon(c.slug, c.kind),
                    color: const Color(0xFFE5E5E5),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    c.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  Text(
                    c.count == 0
                        ? 'No listings yet'
                        : '${c.count} ${c.count == 1 ? 'listing' : 'listings'}',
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
    );
    return SmScaffold(
      active: 'home',
      onRefresh: () async => ref.invalidate(smHomeProvider),
      children: [
        const SizedBox(height: 18),
        const Text(
          'SITEMART · GHANA',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.6,
            color: AppColors.muted,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Building materials, machines and delivery in one place.',
          style: TextStyle(
            fontSize: 28,
            height: 1.1,
            fontWeight: FontWeight.w800,
            letterSpacing: -.8,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Buy cement, blocks and iron rods, rent or buy heavy equipment, and pay through BAID X escrow, so the supplier is paid only once you confirm delivery.',
          style: TextStyle(
            color: Color(0xFFC9C9C9),
            fontSize: 15,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: search,
          textInputAction: TextInputAction.search,
          onSubmitted: go,
          decoration: const InputDecoration(
            hintText: 'Cement, excavator, roofing sheets, supplier…',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 10),
        PillButton(label: 'Search', onPressed: () => go(search.text)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            SmChip(
              'Materials',
              onTap: () => context.push('/sitemart/browse/material'),
            ),
            SmChip(
              'Rent equipment',
              onTap: () => context.push('/sitemart/browse/equipment?deal=rent'),
            ),
            SmChip(
              'Buy equipment',
              onTap: () => context.push('/sitemart/browse/equipment?deal=sale'),
            ),
            SmChip(
              'List your business',
              onTap: () => context.push('/sitemart/account'),
            ),
          ],
        ),
        const SmHeading('Materials', 'Shop by material'),
        tiles('material'),
        const SmHeading('Equipment', 'Rent or buy machines'),
        tiles('equipment'),
        SmHeading(
          'New on SiteMart',
          'Latest listings',
          action: SmallPill(
            'See all',
            onTap: () => context.push('/sitemart/browse/material'),
          ),
        ),
        home.when(
          loading: () => const SmGrid(children: [SmSkeleton(), SmSkeleton()]),
          error: (e, _) =>
              _failed('the listings', () => ref.invalidate(smHomeProvider)),
          data: (h) => h.latest.isEmpty
              ? SmEmpty(
                  title: 'Listings are on their way',
                  text: 'Suppliers are adding their materials and machines.',
                  action: SmallPill(
                    'List your items',
                    onTap: () => context.push('/sitemart/account'),
                  ),
                )
              : SmGrid(children: [for (final i in h.latest) SmItemCard(i)]),
        ),
        const SmHeading(
          'Trust',
          'Verified suppliers',
          text: 'Businesses whose registration and documents BAID X has checked. A paid plan never buys this mark.',
        ),
        home.maybeWhen(
          data: (h) => h.suppliers.isEmpty
              ? const Text(
                  'The first verified suppliers will appear here.',
                  style: TextStyle(color: AppColors.muted),
                )
              : Column(
                  children: [
                    for (final s in h.suppliers)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SmSupplierTile(s),
                      ),
                  ],
                ),
          orElse: () => const SizedBox.shrink(),
        ),
        const SmHeading('Payment protection', 'How escrow protects your money'),
        for (final (n, t, d) in const [
          (
            '1',
            'You order and pay',
            'Pay from your BAID X wallet with Mobile Money, bank or card. The money is held, not sent to the supplier.',
          ),
          (
            '2',
            'The supplier prepares',
            'The supplier sees the payment is secured and gets your order ready.',
          ),
          (
            '3',
            'It is delivered',
            'You follow the delivery and check what arrives: quantity, condition, the right product.',
          ),
          (
            '4',
            'You confirm',
            'Once you confirm, the supplier is paid, less the 10% BAID X service fee. You both get a record.',
          ),
          (
            '5',
            'Something wrong?',
            'Open a dispute. The money stays held while BAID X reviews the evidence from both sides.',
          ),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _Step(n, t, d),
          ),
        const SmHeading(
          'Logistics',
          'See where your delivery is',
          text: 'Every order that ships gets its own tracking page with a timeline, the vehicle and the transport company. We always show how we know where it is.',
        ),
        const SmTrackingExample(),
        const SizedBox(height: 18),
        const _Coming(
          'Group procurement',
          'Several buyers combine their cement or rod orders to reach a bulk price, each with their own payment protection, delivery address and invoice.',
        ),
        const SizedBox(height: 10),
        _Coming(
          'Real estate',
          'Land and property from verified agents and developers, with clear labels on what has and has not been checked.',
          action: SmallPill(
            'What to expect',
            onTap: () => context.push('/sitemart/property'),
          ),
        ),
        const SizedBox(height: 18),
        GlassBox(
          strong: true,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sell on SiteMart',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'Suppliers, equipment owners and rental companies reach buyers across Ghana. Join free, get verified, and get paid safely through escrow.',
                style: TextStyle(color: Color(0xFFD0D0D0), height: 1.4),
              ),
              const SizedBox(height: 14),
              PillButton(
                label: 'Create a business account',
                onPressed: () => context.push('/sitemart/account'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.n, this.title, this.text);
  final String n, title, text;
  @override
  Widget build(BuildContext context) => GlassBox(
    radius: 18,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            n,
            style: const TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                text,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 13.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Coming extends StatelessWidget {
  const _Coming(this.title, this.text, {this.action});
  final String title, text;
  final Widget? action;
  @override
  Widget build(BuildContext context) => GlassBox(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'COMING NEXT',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.6,
            color: AppColors.muted,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          text,
          style: const TextStyle(color: Color(0xFFD0D0D0), height: 1.4),
        ),
        if (action != null) ...[const SizedBox(height: 10), action!],
      ],
    ),
  );
}

/* ---------- marketplaces ---------- */
class SiteMartBrowseScreen extends ConsumerStatefulWidget {
  const SiteMartBrowseScreen({
    required this.kind,
    this.category = '',
    this.deal = '',
    this.q = '',
    super.key,
  });
  final String kind, category, deal, q;
  @override
  ConsumerState<SiteMartBrowseScreen> createState() => _BrowseState();
}

class _BrowseState extends ConsumerState<SiteMartBrowseScreen> {
  late final _q = TextEditingController(text: widget.q);
  late String _cat = widget.category, _deal = widget.deal, _term = widget.q;
  String _region = '', _sort = 'best';
  final _items = <SmItem>[];
  int _total = 0;
  bool _loading = true, _more = false;
  Object? _error;

  bool get _eq => widget.kind == 'equipment';

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    setState(() {
      if (reset) {
        _loading = true;
        _items.clear();
      } else {
        _more = true;
      }
      _error = null;
    });
    try {
      final r = await ref
          .read(siteMartRepositoryProvider)
          .search(
            SmQuery(
              kind: widget.kind,
              q: _term,
              category: _cat,
              region: _region,
              sort: _sort,
              deal: _deal,
              offset: reset ? 0 : _items.length,
            ),
          );
      if (!mounted) return;
      setState(() {
        _items.addAll(r.items);
        _total = r.total;
      });
    } catch (e) {
      if (!mounted) return;
      if (reset) {
        setState(() => _error = e);
      } else {
        toast(context, friendlyError(e));
      }
    }
    if (mounted) setState(() => _loading = _more = false);
  }

  @override
  Widget build(BuildContext context) {
    final cats =
        ref
            .watch(smHomeProvider)
            .asData
            ?.value
            .categories
            .where((c) => c.kind == widget.kind)
            .toList() ??
        const [];
    final filtered =
        _term.isNotEmpty ||
        _cat.isNotEmpty ||
        _region.isNotEmpty ||
        _deal.isNotEmpty;
    return SmScaffold(
      active: _eq ? 'equipment' : 'market',
      onRefresh: () => _load(reset: true),
      children: [
        SmHeading(
          _eq ? 'Equipment' : 'Materials',
          _eq ? 'Rent or buy equipment' : 'Building materials',
        ),
        TextField(
          controller: _q,
          textInputAction: TextInputAction.search,
          onSubmitted: (v) {
            _term = v.trim();
            _load(reset: true);
          },
          decoration: InputDecoration(
            hintText: _eq
                ? 'Excavator, CAT 320, generator…'
                : 'Cement, 6-inch blocks, 12mm rods…',
            prefixIcon: const Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _region,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Region'),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('All of Ghana'),
                  ),
                  for (final r in smRegions)
                    DropdownMenuItem(
                      value: r,
                      child: Text(r, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) {
                  _region = v ?? '';
                  _load(reset: true);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _sort,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Sort'),
                items: const [
                  DropdownMenuItem(value: 'best', child: Text('Best match')),
                  DropdownMenuItem(
                    value: 'price_low',
                    child: Text('Lowest price'),
                  ),
                  DropdownMenuItem(
                    value: 'price_high',
                    child: Text('Highest price'),
                  ),
                  DropdownMenuItem(value: 'newest', child: Text('Newest')),
                ],
                onChanged: (v) {
                  _sort = v ?? 'best';
                  _load(reset: true);
                },
              ),
            ),
          ],
        ),
        if (_eq) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            children: [
              for (final (v, l) in const [
                ('', 'All'),
                ('rent', 'For rent'),
                ('sale', 'For sale'),
              ])
                SmChip(
                  l,
                  on: _deal == v,
                  onTap: () {
                    setState(() => _deal = v);
                    _load(reset: true);
                  },
                ),
            ],
          ),
        ],
        if (cats.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final (slug, name) in [
                  ('', 'All'),
                  for (final c in cats) (c.slug, c.name),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: SmChip(
                      name,
                      on: _cat == slug,
                      onTap: () {
                        setState(() => _cat = slug);
                        _load(reset: true);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (_loading)
          const SmGrid(
            children: [SmSkeleton(), SmSkeleton(), SmSkeleton(), SmSkeleton()],
          )
        else if (_error != null)
          _failed('the listings', () => _load(reset: true))
        else if (_items.isEmpty)
          SmEmpty(
            title: filtered
                ? 'Nothing matches that yet'
                : 'Listings are on their way',
            text: filtered
                ? 'Try another word, a nearby region or another category.'
                : 'Suppliers are adding their items. Check back soon.',
            action: SmallPill(
              'Are you a supplier? List your items',
              onTap: () => context.push('/sitemart/account'),
            ),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              '$_total ${_total == 1 ? 'listing' : 'listings'}${_region.isEmpty ? '' : ' in $_region'}',
              style: const TextStyle(color: AppColors.muted, fontSize: 13),
            ),
          ),
          SmGrid(children: [for (final i in _items) SmItemCard(i)]),
          if (_items.length < _total)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Center(
                child: PillButton(
                  label: 'Show more',
                  light: false,
                  expand: false,
                  loading: _more,
                  onPressed: _more ? null : () => _load(),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/* ---------- global search ---------- */
class SiteMartSearchScreen extends ConsumerWidget {
  const SiteMartSearchScreen({required this.q, super.key});
  final String q;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(
      smSearchProvider(SmQuery(kind: 'material', q: q, limit: 12)),
    );
    final e = ref.watch(
      smSearchProvider(SmQuery(kind: 'equipment', q: q, limit: 12)),
    );
    final ctl = TextEditingController(text: q);
    return SmScaffold(
      active: '',
      children: [
        SmHeading('Search', q.isEmpty ? 'Search SiteMart' : 'Results for “$q”'),
        TextField(
          controller: ctl,
          textInputAction: TextInputAction.search,
          onSubmitted: (v) => v.trim().isEmpty
              ? null
              : context.pushReplacement(
                  '/sitemart/search?q=${Uri.encodeQueryComponent(v.trim())}',
                ),
          decoration: const InputDecoration(
            hintText: 'Products, machines, suppliers…',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 12),
        if (q.isNotEmpty)
          ...switch ((m, e)) {
            (AsyncData(value: final mr), AsyncData(value: final er)) => [
              if (mr.suppliers.isNotEmpty) ...[
                const SmHeading('Suppliers', 'Suppliers'),
                for (final s in mr.suppliers)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SmSupplierTile(s),
                  ),
              ],
              if (mr.items.isNotEmpty) ...[
                const SmHeading('Materials', 'Materials'),
                SmGrid(children: [for (final i in mr.items) SmItemCard(i)]),
              ],
              if (er.items.isNotEmpty) ...[
                const SmHeading('Equipment', 'Equipment'),
                SmGrid(children: [for (final i in er.items) SmItemCard(i)]),
              ],
              if (mr.suppliers.isEmpty && mr.items.isEmpty && er.items.isEmpty)
                const SmEmpty(
                  title: 'Nothing matches that yet',
                  text: 'Try a shorter word, like “cement” or “excavator”.',
                ),
            ],
            (AsyncError(), _) || (_, AsyncError()) => [
              _failed('the results', () {
                ref.invalidate(
                  smSearchProvider(SmQuery(kind: 'material', q: q, limit: 12)),
                );
                ref.invalidate(
                  smSearchProvider(SmQuery(kind: 'equipment', q: q, limit: 12)),
                );
              }),
            ],
            _ => [
              const SmGrid(children: [SmSkeleton(), SmSkeleton()]),
            ],
          },
      ],
    );
  }
}

/* ---------- one listing ---------- */
class SiteMartItemScreen extends ConsumerWidget {
  const SiteMartItemScreen({required this.kind, required this.id, super.key});
  final String kind, id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final it = ref.watch(smListingProvider((kind, id)));
    final me = ref.watch(smMeProvider).asData?.value;
    return SmScaffold(
      active: kind == 'equipment' ? 'equipment' : 'market',
      onRefresh: () async => ref.invalidate(smListingProvider((kind, id))),
      children: [
        ...it.when(
          loading: () => [const SmSkeleton(height: 280)],
          error: (e, _) => [
            _failed(
              'this listing',
              () => ref.invalidate(smListingProvider((kind, id))),
            ),
          ],
          data: (i) => i == null
              ? [
                  SmEmpty(
                    title: "This listing isn't available",
                    text: 'It may have been sold or taken down.',
                    action: SmallPill(
                      'Back to the marketplace',
                      onTap: () => context.go('/sitemart/browse/material'),
                    ),
                  ),
                ]
              : _itemBody(context, ref, i, me),
        ),
      ],
    );
  }

  List<Widget> _itemBody(
    BuildContext context,
    WidgetRef ref,
    SmItem i,
    SmMe? me,
  ) {
    final eq = i.equipment;
    final prices = eq
        ? [
            for (final (k, l) in [
              ('hourly_rate', 'Per hour'),
              ('daily_rate', 'Per day'),
              ('weekly_rate', 'Per week'),
              ('sale_price', 'To buy'),
            ])
              if ((i.n(k) ?? 0) > 0) (l, smMoney(i.n(k))),
          ]
        : [
            if ((i.price ?? 0) > 0)
              (
                'Per ${smUnit(i.unit).isEmpty ? 'unit' : smUnit(i.unit)}',
                smMoney(i.price),
              ),
          ];
    final dd = i.raw['delivery_days'] is Map
        ? Map<String, dynamic>.from(i.raw['delivery_days'] as Map)
        : null;
    final dmin = num.tryParse('${dd?['min'] ?? ''}'),
        dmax = num.tryParse('${dd?['max'] ?? ''}');
    final facts = <(String, String)>[
      if (eq) ...[
        if (i.raw['manufacturer'] != null)
          ('Maker', '${i.raw['manufacturer']}'),
        if (i.raw['model'] != null) ('Model', '${i.raw['model']}'),
        if (i.n('year') != null) ('Year', '${i.n('year')}'),
        if (i.n('hours') != null)
          ('Hour meter', '${smNum(i.n('hours'))} hours'),
        if (i.raw['condition'] != null)
          (
            'Condition',
            '${i.raw['condition']}'.replaceFirstMapped(
              RegExp(r'^.'),
              (m) => m[0]!.toUpperCase(),
            ),
          ),
        if (smOperator[i.raw['operator']] != null)
          ('Operator', smOperator[i.raw['operator']]!),
        if ((i.n('deposit') ?? 0) > 0)
          ('Security deposit', smMoney(i.n('deposit'))),
      ] else ...[
        if (i.unit != null) ('Unit', smUnit(i.unit)),
        if (i.n('min_order') != null)
          (
            'Minimum order',
            '${smNum(i.n('min_order'))} ${smUnit(i.unit, i.n('min_order')!)}'
                .trim(),
          ),
        if (i.n('quantity') != null)
          (
            'In stock',
            i.n('quantity')! > 0
                ? '${smNum(i.n('quantity'))} ${smUnit(i.unit, i.n('quantity')!)}'
                      .trim()
                : 'Out of stock',
          ),
        if (dmin != null || dmax != null)
          (
            'Delivery time',
            dmin != null && dmax != null && dmin != dmax
                ? '$dmin to $dmax days'
                : '${dmax ?? dmin} ${(dmax ?? dmin) == 1 ? 'day' : 'days'}',
          ),
      ],
    ];
    final saved = me?.isSaved(i.kind, i.id) ?? false;
    Widget pairGrid(List<(String, String)> rows) => SmGrid(
      minWidth: 140,
      children: [
        for (final (k, v) in rows)
          GlassBox(
            radius: 14,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  k,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(v, style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
          ),
      ],
    );
    return [
      const SizedBox(height: 12),
      ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: i.images.isEmpty
              ? Container(
                  color: const Color(0xFF151515),
                  child: Icon(
                    smCategoryIcon(i.categorySlug, i.kind),
                    size: 40,
                    color: const Color(0xFF5C5C5C),
                  ),
                )
              : PageView(
                  children: [for (final u in i.images) AppNetworkImage(url: u)],
                ),
        ),
      ),
      const SizedBox(height: 16),
      Text(
        (i.category ?? (eq ? 'Equipment' : 'Building materials')).toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.6,
          color: AppColors.muted,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        i.name,
        style: const TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w800,
          letterSpacing: -.6,
        ),
      ),
      const SizedBox(height: 14),
      prices.isEmpty
          ? pairGrid(const [('Price', 'Ask the supplier')])
          : pairGrid(prices),
      if (i.bulk.isNotEmpty) ...[
        const SizedBox(height: 16),
        const Text(
          'Bulk prices',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        for (final t in i.bulk)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.lineGlass)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'From ${smNum(num.tryParse('${t['min_qty']}'))} ${smUnit(i.unit, num.tryParse('${t['min_qty']}') ?? 2)}',
                  ),
                ),
                Text(
                  '${smMoney(num.tryParse('${t['unit_price']}'))} per ${smUnit(i.unit).isEmpty ? 'unit' : smUnit(i.unit)}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
      ],
      if (facts.isNotEmpty) ...[const SizedBox(height: 14), pairGrid(facts)],
      if (i.delivery.isNotEmpty) ...[
        const SizedBox(height: 16),
        const Text('Delivery', style: TextStyle(fontWeight: FontWeight.w700)),
        for (final d in i.delivery)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                const Icon(Icons.check, size: 16),
                const SizedBox(width: 8),
                Text(smDelivery[d] ?? d),
              ],
            ),
          ),
      ],
      const SizedBox(height: 18),
      if (!i.supplier.accepting)
        const Text(
          'This supplier is not taking orders right now.',
          style: TextStyle(color: AppColors.muted),
        )
      else
        Row(
          children: [
            Expanded(
              child: PillButton(
                label: eq && i.rent
                    ? 'Rent or order on BAID X'
                    : 'Order on BAID X',
                onPressed: () => context.push(
                  eq ? AppRoutes.equipment : AppRoutes.materials,
                ),
              ),
            ),
            const SizedBox(width: 8),
            _SaveButton(kind: i.kind, id: i.id, saved: saved),
          ],
        ),
      const SizedBox(height: 8),
      const Text(
        'Orders are paid into BAID X escrow and the supplier is paid after you confirm delivery. Ordering, quotes and rental requests move into SiteMart in the next phase.',
        style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.4),
      ),
      const SizedBox(height: 16),
      SmSupplierTile(i.supplier),
      const SizedBox(height: 8),
      SmTrust(i.supplier.trust),
      if ((i.supplier.about ?? '').isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            i.supplier.about!,
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
        ),
      if (i.specs.isNotEmpty) ...[
        const SizedBox(height: 16),
        const Text(
          'Specifications',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        pairGrid([for (final e in i.specs.entries) (e.key, e.value)]),
      ],
      if ('${i.raw['description'] ?? ''}'.trim().isNotEmpty) ...[
        const SizedBox(height: 16),
        Text(
          'About this ${eq ? 'machine' : 'product'}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          '${i.raw['description']}',
          style: const TextStyle(color: Color(0xFFD4D4D4), height: 1.45),
        ),
      ],
    ];
  }
}

class _SaveButton extends ConsumerStatefulWidget {
  const _SaveButton({
    required this.kind,
    required this.id,
    required this.saved,
    this.labels = ('Save', 'Saved'),
  });
  final String kind, id;
  final bool saved;
  final (String, String) labels;
  @override
  ConsumerState<_SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends ConsumerState<_SaveButton> {
  late bool _on = widget.saved;
  bool _busy = false;
  @override
  void didUpdateWidget(covariant _SaveButton old) {
    super.didUpdateWidget(old);
    if (old.saved != widget.saved) _on = widget.saved;
  }

  @override
  Widget build(BuildContext context) => PillButton(
    label: _on ? widget.labels.$2 : widget.labels.$1,
    icon: _on ? Icons.favorite : Icons.favorite_border,
    light: _on,
    expand: false,
    loading: _busy,
    onPressed: _busy
        ? null
        : () async {
            if (ref.read(smMeProvider).asData?.value == null) {
              toast(context, 'Sign in to save items.');
              context.push(AppRoutes.signIn);
              return;
            }
            setState(() => _busy = true);
            try {
              final on = await ref
                  .read(siteMartRepositoryProvider)
                  .toggleSaved(widget.kind, widget.id);
              if (!mounted) return;
              setState(() => _on = on);
              ref.invalidate(smMeProvider);
              toast(
                this.context,
                on
                    ? 'Saved. Find it in your dashboard.'
                    : 'Removed from saved.',
              );
            } catch (e) {
              if (mounted) toast(this.context, friendlyError(e));
            }
            if (mounted) setState(() => _busy = false);
          },
  );
}

/* ---------- supplier ---------- */
class SiteMartSupplierScreen extends ConsumerWidget {
  const SiteMartSupplierScreen({required this.id, super.key});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sp = ref.watch(smSupplierProvider(id));
    final me = ref.watch(smMeProvider).asData?.value;
    return SmScaffold(
      active: 'market',
      onRefresh: () async => ref.invalidate(smSupplierProvider(id)),
      children: [
        ...sp.when(
          loading: () => [
            const SizedBox(height: 16),
            const SmSkeleton(height: 140),
          ],
          error: (e, _) => [
            _failed(
              'this supplier',
              () => ref.invalidate(smSupplierProvider(id)),
            ),
          ],
          data: (j) {
            if (j == null) {
              return [
                SmEmpty(
                  title: "This supplier isn't on SiteMart",
                  text: 'The business may have closed its account.',
                  action: SmallPill(
                    'Back to the marketplace',
                    onTap: () => context.go('/sitemart/browse/material'),
                  ),
                ),
              ];
            }
            final s = SmSupplier(j);
            final items = [
              for (final x in (j['listings'] as List? ?? const []))
                if (x is Map) SmItem(Map<String, dynamic>.from(x)),
            ];
            return [
              const SizedBox(height: 16),
              Row(
                children: [
                  InitialsAvatar(
                    name: s.name,
                    photoUrl: s.logo,
                    size: 72,
                    radius: 20,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'SUPPLIER',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.6,
                            color: AppColors.muted,
                          ),
                        ),
                        Text(
                          s.name,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          s.place.isEmpty ? 'Ghana' : s.place,
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _SaveButton(
                kind: 'supplier',
                id: s.id,
                saved: me?.isSaved('supplier', s.id) ?? false,
                labels: const ('Follow', 'Following'),
              ),
              const SizedBox(height: 12),
              SmTrust(s.trust),
              const SizedBox(height: 8),
              SmGrid(
                minWidth: 140,
                children: [
                  _Stat(
                    '${j['completed_orders'] ?? 0}',
                    'orders completed through BAID X escrow',
                  ),
                  _Stat('${items.length}', 'items listed'),
                ],
              ),
              if ((s.about ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    s.about!,
                    style: const TextStyle(
                      color: Color(0xFFD4D4D4),
                      height: 1.45,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              if (items.isEmpty)
                const SmEmpty(
                  title: 'No items listed right now',
                  text: 'Follow this supplier to hear when they add something.',
                )
              else
                SmGrid(children: [for (final i in items) SmItemCard(i)]),
            ];
          },
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);
  final String value, label;
  @override
  Widget build(BuildContext context) => GlassBox(
    radius: 16,
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
        ),
      ],
    ),
  );
}

/* ---------- real estate and logistics (later phases, said plainly) ---------- */
class SiteMartPropertyScreen extends StatelessWidget {
  const SiteMartPropertyScreen({super.key});
  @override
  Widget build(BuildContext context) => SmScaffold(
    active: 'property',
    children: [
      const SmHeading(
        'Real estate',
        'Land and property',
        text: "Real estate opens in a later phase of SiteMart. There are no listings yet, and we won't show made-up ones.",
      ),
      const GlassBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "What you'll find",
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 6),
            Text(
              '· Land for sale\n· Houses and apartments\n· Offices, shops and industrial property\n· Rentals and development opportunities',
              style: TextStyle(color: Color(0xFFD0D0D0), height: 1.6),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      const GlassBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'What the labels will mean',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 6),
            Text(
              'Agent verified means BAID X checked the identity or business of the person listing. It does not mean BAID X checked the land title.\n\nOwnership documents will show what was provided and who reviewed it. Always do a land search at the Lands Commission before you pay.',
              style: TextStyle(color: Color(0xFFD0D0D0), height: 1.45),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      PillButton(
        label: 'Create an account',
        onPressed: () => context.push('/sitemart/account'),
      ),
    ],
  );
}

class SiteMartLogisticsScreen extends StatelessWidget {
  const SiteMartLogisticsScreen({super.key});
  @override
  Widget build(BuildContext context) => SmScaffold(
    active: 'logistics',
    children: [
      const SmHeading(
        'Logistics',
        'Delivery and tracking',
        text: 'Tracking pages for SiteMart orders open in a later phase. For now, BAID X orders show their status in your BAID X account.',
      ),
      const SmTrackingExample(),
      const SizedBox(height: 10),
      const GlassBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "How we'll know where it is",
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 6),
            Text(
              'Positions come only from GPS devices or driver apps that the transport company has connected, or from checkpoints that an authorised logistics operator confirms. Anything else is shown as an estimate.',
              style: TextStyle(color: Color(0xFFD0D0D0), height: 1.45),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      GlassBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Transport companies',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              'Carry materials and machines for SiteMart buyers. Create a logistics account and get verified to be ready for launch.',
              style: TextStyle(color: Color(0xFFD0D0D0), height: 1.45),
            ),
            const SizedBox(height: 10),
            SmallPill(
              'Create a logistics account',
              onTap: () => context.push('/sitemart/account'),
            ),
          ],
        ),
      ),
    ],
  );
}
