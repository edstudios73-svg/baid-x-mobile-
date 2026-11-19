import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/baid_ui.dart';
import '../../account/presentation/account_sheets.dart'
    show friendlyError, toast;
import '../data/sitemart_repository.dart';
import 'sitemart_screens.dart' show SmallPill;
import 'sitemart_widgets.dart';

/// SiteMart dashboard (website site.js pageDashboard): account type, verification documents,
/// SiteMart details on the seller's BAID X listings, and saved items.
class SiteMartAccountScreen extends ConsumerWidget {
  const SiteMartAccountScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = SupabaseConfig.client?.auth.currentUser != null;
    if (!signedIn) {
      return SmScaffold(
        active: 'account',
        children: [
          const SmHeading(
            'Dashboard',
            'Your dashboard',
            text: 'Sign in to see your SiteMart account, saved items and listings. SiteMart uses your BAID X account.',
          ),
          PillButton(
            label: 'Sign in',
            onPressed: () => context.push(AppRoutes.signIn),
          ),
          const SizedBox(height: 10),
          PillButton(
            label: 'Create an account',
            light: false,
            onPressed: () => context.push(AppRoutes.signUp),
          ),
        ],
      );
    }
    final me = ref.watch(smMeProvider);
    final home = ref.watch(smHomeProvider).asData?.value;
    Future<void> refresh() async {
      ref.invalidate(smMeProvider);
      ref.invalidate(smHomeProvider);
    }

    return SmScaffold(
      active: 'account',
      onRefresh: refresh,
      children: me.when(
        loading: () => [
          const SizedBox(height: 16),
          const SmSkeleton(height: 160),
        ],
        error: (e, _) => [
          SmEmpty(
            title: "We couldn't load your dashboard",
            text: friendlyError(e),
            action: SmallPill('Try again', onTap: refresh),
          ),
        ],
        data: (m) {
          final a = m?.account;
          if (m == null || a == null) {
            return [
              const SmHeading(
                'Welcome',
                'Set up your SiteMart account',
                text: 'Tell us how you will use SiteMart.',
              ),
              _RegisterForm(home: home, onDone: refresh),
            ];
          }
          final seller = smSellerTypes.contains(a['account_type']);
          final typeName = smAccountTypes
              .firstWhere(
                (t) => t.$1 == a['account_type'],
                orElse: () => ('', 'Member', ''),
              )
              .$2;
          final saved = m.saved
              .where((s) => s['kind'] != 'supplier')
              .take(12)
              .toList();
          final followed = m.saved
              .where((s) => s['kind'] == 'supplier')
              .take(12)
              .toList();
          return [
            SmHeading(
              typeName,
              '${(a['business_name'] ?? '').toString().isNotEmpty ? a['business_name'] : a['display_name']}',
              text: [
                a['display_name'],
                a['phone'],
              ].whereType<String>().join(' · '),
            ),
            if (seller) ...[
              _Card(
                title: 'Your listings',
                child: m.business == null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Your listings live in your BAID X supplier catalogue, so the same items sell on both. Set up your business on BAID X first, then come back to add SiteMart details.',
                            style: TextStyle(
                              color: Color(0xFFD0D0D0),
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 12),
                          PillButton(
                            label: 'Set up my business on BAID X',
                            onPressed: () =>
                                context.push(AppRoutes.accountType),
                          ),
                        ],
                      )
                    : m.listings.isEmpty
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'You have no items yet. Add materials or equipment in your BAID X catalogue, then add SiteMart details here.',
                            style: TextStyle(color: AppColors.muted),
                          ),
                          const SizedBox(height: 10),
                          SmallPill(
                            'Add items on BAID X',
                            onTap: () => context.push(AppRoutes.listings),
                          ),
                        ],
                      )
                    : Column(
                        children: [
                          for (final l in m.listings)
                            _ListingRow(l, home: home, onSaved: refresh),
                        ],
                      ),
              ),
              const SizedBox(height: 12),
            ],
            _VerificationCard(me: m, onDone: refresh),
            const SizedBox(height: 12),
            _Card(
              title: 'Saved',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (saved.isEmpty)
                    const Text(
                      'Items you save show here.',
                      style: TextStyle(color: AppColors.muted),
                    )
                  else
                    _SavedItems(saved),
                  if (followed.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const Text(
                      'Suppliers you follow',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    _FollowedSuppliers(followed),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            _Card(
              title: 'Orders and payments',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Orders, your wallet and escrow are in your BAID X account for now. They move into SiteMart in the next phase.',
                    style: TextStyle(color: AppColors.muted, height: 1.4),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SmallPill(
                        'Orders',
                        onTap: () => context.push(AppRoutes.orders),
                      ),
                      SmallPill(
                        'Wallet',
                        onTap: () => context.push(AppRoutes.wallet),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            GlassBox(
              child: Theme(
                data: Theme.of(context)
                    .copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text(
                    'Edit your SiteMart details',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  children: [
                    _RegisterForm(home: home, current: a, onDone: refresh),
                  ],
                ),
              ),
            ),
          ];
        },
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => GlassBox(
    padding: const EdgeInsets.all(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );
}

Widget _err(String? m) => m == null
    ? const SizedBox.shrink()
    : Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0x73FCA5A5)),
        ),
        child: Semantics(
          liveRegion: true,
          child: Text(
            m,
            style: const TextStyle(color: Color(0xFFFECACA), fontSize: 13.5),
          ),
        ),
      );

/* ---------- registration ---------- */
class _RegisterForm extends ConsumerStatefulWidget {
  const _RegisterForm({required this.home, required this.onDone, this.current});
  final SmHome? home;
  final Json? current;
  final Future<void> Function() onDone;
  @override
  ConsumerState<_RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends ConsumerState<_RegisterForm> {
  late String? _type = widget.current?['account_type'] as String?;
  late String _country = '${widget.current?['country'] ?? 'GH'}';
  late final _name = TextEditingController(
    text: '${widget.current?['display_name'] ?? ''}',
  );
  late final _biz = TextEditingController(
    text: '${widget.current?['business_name'] ?? ''}',
  );
  late final _phone = TextEditingController(
    text: '${widget.current?['phone'] ?? ''}',
  );
  late final _cat = TextEditingController(
    text: '${widget.current?['business_category'] ?? ''}',
  );
  late final _reg = TextEditingController(
    text: '${widget.current?['registration_number'] ?? ''}',
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _biz, _phone, _cat, _reg]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final buyer = _type == 'buyer';
    String? e;
    if (_type == null) {
      e = 'Choose the account type that fits you best.';
    } else if (_name.text.trim().length < 2) {
      e = 'Add your full name.';
    } else if (!buyer && _biz.text.trim().length < 2) {
      e = 'Add your registered business name.';
    } else if (_phone.text.trim().isNotEmpty &&
        !RegExp(r'^\+[0-9 ]{8,20}$').hasMatch(_phone.text.trim())) {
      e = 'Add your phone number with the country code, like +233 20 000 0000.';
    }
    setState(() => _error = e);
    if (e != null) return;
    setState(() => _busy = true);
    try {
      await ref.read(siteMartRepositoryProvider).register({
        'account_type': _type,
        'display_name': _name.text.trim(),
        'phone': _phone.text.trim(),
        'country': _country,
        'business_name': buyer ? '' : _biz.text.trim(),
        'business_category': buyer ? '' : _cat.text.trim(),
        'registration_number': buyer ? '' : _reg.text.trim(),
      });
      if (mounted) toast(context, 'Saved.');
      await widget.onDone();
    } catch (x) {
      if (mounted) setState(() => _error = friendlyError(x));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final buyer = _type == 'buyer';
    final countries =
        widget.home?.countries ??
        const [
          {'code': 'GH', 'name': 'Ghana', 'active': true},
        ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.current == null)
          const Text(
            'Choose your account type',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        const SizedBox(height: 8),
        RadioGroup<String>(
          groupValue: _type,
          onChanged: (v) => setState(() => _type = v),
          child: Column(
            children: [
              for (final (k, n, d) in smAccountTypes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Glass(
                    radius: 16,
                    padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
                    selected: _type == k,
                    onTap: () => setState(() => _type = k),
                    child: Row(
                      children: [
                        Radio<String>(value: k),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                n,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                d,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.name],
          decoration: const InputDecoration(labelText: 'Full name'),
        ),
        if (!buyer) ...[
          const SizedBox(height: 10),
          TextField(
            controller: _biz,
            autofillHints: const [AutofillHints.organizationName],
            decoration: const InputDecoration(
              labelText: 'Registered business name',
            ),
          ),
        ],
        const SizedBox(height: 10),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumber],
          decoration: const InputDecoration(
            labelText: 'Phone',
            hintText: '+233 20 000 0000',
          ),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: _country,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Country'),
          items: [
            for (final c in countries)
              DropdownMenuItem(
                value: '${c['code']}',
                enabled: c['active'] == true,
                child: Text(
                  '${c['name']}${c['active'] == true ? '' : ' (coming soon)'}',
                  style: TextStyle(
                    color: c['active'] == true ? null : AppColors.muted,
                  ),
                ),
              ),
          ],
          onChanged: (v) => setState(() => _country = v ?? 'GH'),
        ),
        if (!buyer) ...[
          const SizedBox(height: 10),
          TextField(
            controller: _cat,
            decoration: const InputDecoration(
              labelText: 'Business category',
              hintText: 'For example: cement and blocks',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _reg,
            decoration: const InputDecoration(
              labelText: 'Business registration number',
              hintText: 'Registrar-General number, if registered',
            ),
          ),
        ],
        _err(_error),
        const SizedBox(height: 14),
        PillButton(
          label: widget.current == null ? 'Continue' : 'Save changes',
          loading: _busy,
          onPressed: _busy ? null : _save,
        ),
      ],
    );
  }
}

/* ---------- verification ---------- */
class _VerificationCard extends ConsumerStatefulWidget {
  const _VerificationCard({required this.me, required this.onDone});
  final SmMe me;
  final Future<void> Function() onDone;
  @override
  ConsumerState<_VerificationCard> createState() => _VerificationCardState();
}

class _VerificationCardState extends ConsumerState<_VerificationCard> {
  late String _kind = widget.me.account?['account_type'] == 'buyer'
      ? 'identity'
      : 'business';
  final _note = TextEditingController();
  List<PlatformFile> _files = const [];
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    String? e;
    if (_files.isEmpty) {
      e = 'Choose at least one document.';
    } else if (_files.length > 6) {
      e = 'Send up to 6 documents.';
    }
    if (e == null) {
      for (final f in _files) {
        if ((await f.length() ?? 0) > 10 * 1024 * 1024) {
          e = 'Each document must be 10 MB or smaller.';
          break;
        }
      }
    }
    setState(() => _error = e);
    if (e != null) return;
    setState(() => _busy = true);
    try {
      final files = <(String, Uint8List)>[
        for (final f in _files) (f.name, await f.readAsBytes()),
      ];
      await ref
          .read(siteMartRepositoryProvider)
          .submitVerification(_kind, files, _note.text);
      if (mounted) toast(context, 'Sent. BAID X will review your documents.');
      await widget.onDone();
    } catch (x) {
      if (mounted) setState(() => _error = friendlyError(x));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.me,
        pending = m.verification.any((v) => v['status'] == 'pending'),
        isBiz = m.account?['account_type'] != 'buyer';
    return _Card(
      title: 'Verification',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SmTrust(m.trust),
          for (final v in m.verification)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    v['kind'] == 'business'
                        ? 'Business documents'
                        : 'Identity documents',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Pill(
                    v['status'] == 'pending'
                        ? 'In review'
                        : v['status'] == 'approved'
                        ? 'Approved'
                        : 'Not approved',
                    tone: v['status'] == 'approved'
                        ? PillTone.ok
                        : v['status'] == 'rejected'
                        ? PillTone.bad
                        : PillTone.plain,
                  ),
                  if ('${v['note'] ?? ''}'.isNotEmpty)
                    Text(
                      '${v['note']}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.muted,
                      ),
                    ),
                ],
              ),
            ),
          if (m.trust != 'verified_business') ...[
            const SizedBox(height: 12),
            const Text(
              'Send clear photos or PDFs. A person at BAID X reviews them; only you and BAID X staff can see them.',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.muted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _kind,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'What are you sending?',
              ),
              items: [
                if (isBiz)
                  const DropdownMenuItem(
                    value: 'business',
                    child: Text(
                      'Business documents (registration certificate, TIN, permits)',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                const DropdownMenuItem(
                  value: 'identity',
                  child: Text(
                    'Identity documents (Ghana Card or passport)',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              onChanged: (v) => setState(() => _kind = v ?? 'identity'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _files.isEmpty
                        ? 'Documents (up to 6, 10 MB each)'
                        : _files.map((f) => f.name).join(', '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.muted,
                    ),
                  ),
                ),
                SmallPill(
                  'Choose',
                  onTap: () async {
                    final r = await FilePicker.pickFiles(
                      type: FileType.custom,
                      allowedExtensions: const [
                        'jpg',
                        'jpeg',
                        'png',
                        'webp',
                        'pdf',
                      ],
                    );
                    setState(() => _files = r);
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _note,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Note for the reviewer (optional)',
              ),
            ),
            _err(_error),
            const SizedBox(height: 10),
            PillButton(
              label: pending ? 'Documents in review' : 'Send for review',
              light: false,
              loading: _busy,
              onPressed: pending || _busy ? null : _send,
            ),
          ],
        ],
      ),
    );
  }
}

/* ---------- seller listing details ---------- */
class _ListingRow extends StatelessWidget {
  const _ListingRow(this.l, {required this.home, required this.onSaved});
  final Json l;
  final SmHome? home;
  final Future<void> Function() onSaved;
  @override
  Widget build(BuildContext context) {
    final eq = l['kind'] == 'equipment';
    final filled = eq
        ? l['category_slug'] != null &&
              (l['manufacturer'] != null ||
                  l['model'] != null ||
                  l['year'] != null)
        : l['category_slug'] != null && l['unit'] != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassBox(
        radius: 14,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${l['name']}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              '${eq ? 'Equipment' : 'Material'} · ${l['available'] == true ? 'Live' : 'Hidden'} · ${filled ? 'SiteMart details added' : 'Add SiteMart details so buyers can find it'}',
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (l['available'] == true)
                  SmallPill(
                    'View',
                    onTap: () =>
                        context.push('/sitemart/item/${l['kind']}/${l['id']}'),
                  ),
                SmallPill(
                  filled ? 'Edit details' : 'Add details',
                  light: !filled,
                  onTap: () {
                    if (home == null) {
                      return toast(
                        context,
                        "We couldn't load the categories. Check your connection and try again.",
                      );
                    }
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: AppColors.card,
                      builder: (_) => _DetailsSheet(
                        l,
                        cats: home!.categories,
                        onSaved: onSaved,
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailsSheet extends ConsumerStatefulWidget {
  const _DetailsSheet(this.l, {required this.cats, required this.onSaved});
  final Json l;
  final List<SmCategory> cats;
  final Future<void> Function() onSaved;
  @override
  ConsumerState<_DetailsSheet> createState() => _DetailsSheetState();
}

class _DetailsSheetState extends ConsumerState<_DetailsSheet> {
  Json get l => widget.l;
  bool get eq => l['kind'] == 'equipment';
  late String? _cat = l['category_slug'] as String?,
      _unit = l['unit'] as String?,
      _operator = l['operator'] as String?;
  late final Set<String> _delivery = {
    for (final d in (l['delivery'] as List? ?? const [])) '$d',
  };
  late final Map<String, TextEditingController> _f = {
    for (final k in [
      'manufacturer',
      'model',
      'year',
      'hours',
      'hourly_rate',
      'weekly_rate',
      'deposit',
      'min_order',
      'delivery_days_min',
      'delivery_days_max',
    ])
      k: TextEditingController(text: l[k] == null ? '' : '${l[k]}'),
  };
  late final List<(TextEditingController, TextEditingController)> _tiers = [
    for (final t in [...(l['bulk'] as List? ?? const []), {}, {}].take(5))
      (
        TextEditingController(
          text: t is Map && t['min_qty'] != null ? '${t['min_qty']}' : '',
        ),
        TextEditingController(
          text: t is Map && t['unit_price'] != null ? '${t['unit_price']}' : '',
        ),
      ),
  ];
  late final List<(TextEditingController, TextEditingController)> _specs = [
    for (final e in [
      ...(l['specs'] is Map
          ? (l['specs'] as Map).entries.map((e) => (e.key, e.value))
          : const <(Object?, Object?)>[]),
      ('', ''),
      ('', ''),
      ('', ''),
    ].take(10))
      (
        TextEditingController(text: '${e.$1}'),
        TextEditingController(text: '${e.$2}'),
      ),
  ];
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [
      ..._f.values,
      for (final p in [..._tiers, ..._specs]) ...[p.$1, p.$2],
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String _t(String k) => _f[k]!.text.trim();

  Future<void> _save() async {
    String? e;
    final p = <String, dynamic>{
      'category': _cat,
      'delivery': _delivery.toList(),
    };
    final specs = <String, String>{
      for (final (k, v) in _specs)
        if (k.text.trim().isNotEmpty && v.text.trim().isNotEmpty)
          k.text.trim(): v.text.trim(),
    };
    p['specs'] = specs.isEmpty ? null : specs;
    if (_cat == null) e = 'Choose a category.';
    if (eq) {
      for (final k in [
        'manufacturer',
        'model',
        'year',
        'hours',
        'hourly_rate',
        'weekly_rate',
        'deposit',
      ]) {
        p[k] = _t(k);
      }
      p['operator'] = _operator ?? '';
      final y = int.tryParse(_t('year'));
      if (e == null &&
          _t('year').isNotEmpty &&
          (y == null || y < 1950 || y > 2100)) {
        e = 'Enter the year it was made, like 2016.';
      }
      if (e == null &&
          [
            'hourly_rate',
            'weekly_rate',
          ].any((k) => _t(k).isNotEmpty && (num.tryParse(_t(k)) ?? 0) <= 0)) {
        e = 'Rental prices must be more than zero.';
      }
    } else {
      p['unit'] = _unit ?? '';
      for (final k in ['min_order', 'delivery_days_min', 'delivery_days_max']) {
        p[k] = _t(k);
      }
      if (e == null && _unit == null) e = 'Choose what it is sold per.';
      final a = num.tryParse(_t('delivery_days_min')),
          b = num.tryParse(_t('delivery_days_max'));
      if (e == null && a != null && b != null && a > b) {
        e = "The shortest delivery time can't be longer than the longest.";
      }
      final tiers = <Map<String, num>>[];
      for (final (q, pr) in _tiers) {
        if (q.text.trim().isEmpty && pr.text.trim().isEmpty) continue;
        final qn = num.tryParse(q.text.trim()),
            pn = num.tryParse(pr.text.trim());
        if (qn == null || qn <= 0 || pn == null || pn <= 0) {
          e ??= 'Each bulk price needs a quantity and a price above zero.';
        } else {
          tiers.add({'min_qty': qn, 'unit_price': pn});
        }
      }
      tiers.sort((x, y) => x['min_qty']!.compareTo(y['min_qty']!));
      p['bulk'] = tiers.isEmpty ? null : tiers;
    }
    setState(() => _error = e);
    if (e != null) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(siteMartRepositoryProvider)
          .listingDetails('${l['kind']}', '${l['id']}', p);
      if (!mounted) return;
      Navigator.of(context).pop();
      toast(context, 'Details saved.');
      await widget.onSaved();
    } catch (x) {
      if (mounted) setState(() => _error = friendlyError(x));
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _num(String k, String label, {bool decimal = true}) => TextField(
    controller: _f[k],
    keyboardType: TextInputType.numberWithOptions(decimal: decimal),
    inputFormatters: [
      FilteringTextInputFormatter.allow(RegExp(decimal ? r'[0-9.]' : r'[0-9]')),
    ],
    decoration: InputDecoration(labelText: label),
  );

  Widget _pair(Widget a, Widget b) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      children: [
        Expanded(child: a),
        const SizedBox(width: 10),
        Expanded(child: b),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final mine = widget.cats.where((c) => c.kind == l['kind']).toList();
    final cat = mine.where((c) => c.slug == _cat).firstOrNull;
    final units = cat != null && cat.units.isNotEmpty
        ? cat.units
        : smUnits.keys.toList();
    if (_unit != null && !units.contains(_unit)) _unit = null;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${l['name']}',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Price${eq ? 's and photos' : ', stock and photos'} are edited in your BAID X catalogue. Here you add what SiteMart buyers filter and compare by.',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.muted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _cat,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  for (final c in mine)
                    DropdownMenuItem(value: c.slug, child: Text(c.name)),
                ],
                onChanged: (v) => setState(() => _cat = v),
              ),
              if (eq) ...[
                _pair(
                  TextField(
                    controller: _f['manufacturer'],
                    decoration: const InputDecoration(
                      labelText: 'Manufacturer',
                    ),
                  ),
                  TextField(
                    controller: _f['model'],
                    decoration: const InputDecoration(labelText: 'Model'),
                  ),
                ),
                _pair(
                  _num('year', 'Year', decimal: false),
                  _num('hours', 'Hour meter reading', decimal: false),
                ),
                _pair(
                  _num('hourly_rate', 'Rent per hour (GH₵)'),
                  _num('weekly_rate', 'Rent per week (GH₵)'),
                ),
                _pair(
                  _num('deposit', 'Security deposit (GH₵)'),
                  DropdownButtonFormField<String>(
                    initialValue: _operator,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Operator'),
                    items: [
                      for (final e in smOperator.entries)
                        DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => setState(() => _operator = v),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: ValueKey(_cat),
                  initialValue: _unit,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Sold per'),
                  items: [
                    for (final u in units)
                      DropdownMenuItem(value: u, child: Text(smUnit(u))),
                  ],
                  onChanged: (v) => setState(() => _unit = v),
                ),
                const SizedBox(height: 10),
                _num('min_order', 'Minimum order'),
                _pair(
                  _num(
                    'delivery_days_min',
                    'Delivery in (days, from)',
                    decimal: false,
                  ),
                  _num(
                    'delivery_days_max',
                    'Delivery in (days, up to)',
                    decimal: false,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              const Text(
                'Delivery options',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              for (final e in smDelivery.entries)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _delivery.contains(e.key),
                  title: Text(e.value),
                  onChanged: (v) => setState(
                    () => v == true
                        ? _delivery.add(e.key)
                        : _delivery.remove(e.key),
                  ),
                ),
              if (!eq) ...[
                const SizedBox(height: 8),
                const Text(
                  'Bulk prices (optional, up to 5)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                for (final (q, pr) in _tiers)
                  _pair(
                    TextField(
                      controller: q,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'From quantity',
                      ),
                    ),
                    TextField(
                      controller: pr,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Price per unit (GH₵)',
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 14),
              const Text(
                'Specifications (optional)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              for (final (k, v) in _specs)
                _pair(
                  TextField(
                    controller: k,
                    maxLength: 40,
                    decoration: InputDecoration(
                      labelText: 'Name',
                      hintText: eq ? 'Bucket capacity' : 'Grade',
                      counterText: '',
                    ),
                  ),
                  TextField(
                    controller: v,
                    maxLength: 120,
                    decoration: InputDecoration(
                      labelText: 'Value',
                      hintText: eq ? '1.2 m³' : '42.5R',
                      counterText: '',
                    ),
                  ),
                ),
              _err(_error),
              const SizedBox(height: 16),
              PillButton(
                label: 'Save details',
                loading: _busy,
                onPressed: _busy ? null : _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/* ---------- saved ---------- */
class _SavedItems extends ConsumerWidget {
  const _SavedItems(this.saved);
  final List<Json> saved;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = [
      for (final s in saved)
        ref.watch(smListingProvider(('${s['kind']}', '${s['id']}'))),
    ];
    if (items.any((a) => a.isLoading)) {
      return const SmGrid(children: [SmSkeleton(), SmSkeleton()]);
    }
    final live = [for (final a in items) ?a.asData?.value];
    return live.isEmpty
        ? const Text(
            'The items you saved are no longer listed.',
            style: TextStyle(color: AppColors.muted),
          )
        : SmGrid(children: [for (final i in live) SmItemCard(i)]);
  }
}

class _FollowedSuppliers extends ConsumerWidget {
  const _FollowedSuppliers(this.saved);
  final List<Json> saved;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    children: [
      for (final s in saved)
        ...ref
            .watch(smSupplierProvider('${s['id']}'))
            .maybeWhen(
              data: (j) => j == null
                  ? const <Widget>[]
                  : [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SmSupplierTile(SmSupplier(j)),
                      ),
                    ],
              orElse: () => const <Widget>[],
            ),
    ],
  );
}
