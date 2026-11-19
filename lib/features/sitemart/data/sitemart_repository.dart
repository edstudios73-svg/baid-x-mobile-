import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/errors/app_exception.dart';

/// SiteMart, BAID X's construction marketplace. Same Supabase project and account as the website
/// (sites/sitemart on the website repo). Reads: sitemart_home, sitemart_search, sitemart_listing,
/// sitemart_supplier. Writes: sm_register, sm_listing_details, sm_toggle_saved, sm_submit_verification
/// (supabase/phase27_sitemart_foundation.sql).

typedef Json = Map<String, dynamic>;

num? _n(Object? v) => v == null ? null : num.tryParse('$v');
bool _has(Object? v) => (_n(v) ?? 0) > 0;
Json _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Json> _list(Object? v) => v is List ? [for (final x in v) if (x is Map) Map<String, dynamic>.from(x)] : const [];

/// Units as the website shows them (core.js UNITS).
const smUnits = {
  'bag': ('bag', 'bags'), 'tonne': ('tonne', 'tonnes'), 'cubic_metre': ('m³', 'm³'), 'trip': ('trip', 'trips'), 'piece': ('piece', 'pieces'),
  'truckload': ('truckload', 'truckloads'), 'bundle': ('bundle', 'bundles'), 'square_metre': ('m²', 'm²'), 'box': ('box', 'boxes'),
  'litre': ('litre', 'litres'), 'bucket': ('bucket', 'buckets'), 'roll': ('roll', 'rolls'), 'metre': ('metre', 'metres'), 'length': ('length', 'lengths'), 'set': ('set', 'sets'),
};
String smUnit(String? u, [num n = 1]) => smUnits[u] == null ? '' : (n == 1 ? smUnits[u]!.$1 : smUnits[u]!.$2);
const smDelivery = {'pickup': 'Pickup from the supplier', 'supplier_delivery': 'Supplier delivers', 'sitemart_logistics': 'SiteMart logistics partner'};
const smOperator = {'included': 'Operator included', 'optional': 'Operator on request', 'none': 'No operator'};
const smTrust = {
  'verified_business': ('Verified business', "BAID X checked this business's registration and documents."),
  'verified_identity': ('Identity verified', "BAID X checked this member's identity documents. The business itself is not yet verified."),
  'in_review': ('Documents in review', 'This member sent documents. BAID X has not finished checking them.'),
  'unverified': ('Not yet verified', "BAID X has not checked this member's documents yet. Take extra care."),
};

/// The account types a member can choose on SiteMart (website site.js ACCOUNT_TYPES).
const smAccountTypes = [
  ('buyer', 'Individual buyer', 'Buy materials and rent machines for your own build.'),
  ('construction_company', 'Construction company', 'Source for many sites and projects as a company.'),
  ('contractor', 'Contractor', 'Buy and rent for the jobs you run.'),
  ('project_manager', 'Project manager', 'Plan what a project needs and buy it for the team.'),
  ('developer', 'Real estate developer', 'Source materials and machines for your developments.'),
  ('material_supplier', 'Building material supplier', 'Sell cement, blocks, rods, roofing and more.'),
  ('equipment_owner', 'Equipment owner', 'Rent out or sell your own machines.'),
  ('rental_company', 'Equipment rental company', 'Rent out a fleet of machines.'),
  ('logistics', 'Logistics and transport', 'Carry materials and machines to site.'),
  ('property_agent', 'Property agent', 'List land and property when Real Estate opens.'),
];
const smSellerTypes = {'material_supplier', 'equipment_owner', 'rental_company'};

class SmSupplier {
  SmSupplier(Json j)
      : id = '${j['id'] ?? ''}',
        name = '${j['name'] ?? 'Supplier'}',
        logo = j['logo'] as String?,
        place = [j['town'], j['region']].whereType<String>().where((s) => s.trim().isNotEmpty).join(', '),
        verified = j['verified'] == true,
        accepting = j['accepting'] != false,
        trust = j['trust'] as String?,
        about = j['about'] as String?;
  final String id, name, place;
  final String? logo, trust, about;
  final bool verified, accepting;
}

class SmItem {
  SmItem(this.raw)
      : kind = '${raw['kind']}',
        id = '${raw['id']}',
        name = '${raw['name'] ?? ''}',
        category = raw['category'] as String?,
        categorySlug = raw['category_slug'] as String?,
        images = [for (final x in (raw['images'] as List? ?? const [])) '$x'],
        supplier = SmSupplier(_map(raw['supplier']));
  final Json raw;
  final String kind, id, name;
  final String? category, categorySlug;
  final List<String> images;
  final SmSupplier supplier;
  bool get equipment => kind == 'equipment';
  num? get price => _n(raw['price']);
  String? get unit => raw['unit'] as String?;
  bool get rent => _has(raw['daily_rate']) || _has(raw['hourly_rate']) || _has(raw['weekly_rate']);
  bool get sale => _has(raw['sale_price']);
  List<Json> get bulk => _list(raw['bulk']);
  List<String> get delivery => [for (final x in (raw['delivery'] as List? ?? const [])) '$x'];
  Map<String, String> get specs => {for (final e in _map(raw['specs']).entries) e.key: '${e.value}'};
  num? n(String k) => _n(raw[k]);
}

class SmCategory {
  SmCategory(Json j)
      : slug = '${j['slug']}',
        kind = '${j['kind']}',
        name = '${j['name']}',
        units = [for (final u in (j['units'] as List? ?? const [])) '$u'],
        count = (_n(j['count']) ?? 0).toInt();
  final String slug, kind, name;
  final List<String> units;
  final int count;
}

class SmHome {
  SmHome(Json j)
      : categories = [for (final c in _list(j['categories'])) SmCategory(c)],
        countries = _list(j['countries']),
        suppliers = [for (final s in _list(j['suppliers'])) SmSupplier(s)],
        latest = [for (final i in _list(j['latest'])) SmItem(i)];
  final List<SmCategory> categories;
  final List<Json> countries;
  final List<SmSupplier> suppliers;
  final List<SmItem> latest;
}

class SmResults {
  SmResults(Json j)
      : total = (_n(j['total']) ?? 0).toInt(),
        items = [for (final i in _list(j['items'])) SmItem(i)],
        suppliers = [for (final s in _list(j['suppliers'])) SmSupplier(s)];
  final int total;
  final List<SmItem> items;
  final List<SmSupplier> suppliers;
}

class SmMe {
  SmMe(Json j)
      : account = j['account'] is Map ? _map(j['account']) : null,
        trust = '${j['trust'] ?? 'unverified'}',
        business = j['business'] is Map ? _map(j['business']) : null,
        verification = _list(j['verification']),
        listings = _list(j['listings']),
        saved = _list(j['saved']);
  final Json? account, business;
  final String trust;
  final List<Json> verification, listings, saved;
  bool isSaved(String kind, String id) => saved.any((s) => s['kind'] == kind && s['id'] == id);
}

class SmQuery {
  const SmQuery({required this.kind, this.q = '', this.category = '', this.region = '', this.sort = 'best', this.deal = '', this.limit = 24, this.offset = 0});
  final String kind, q, category, region, sort, deal;
  final int limit, offset;
  Json toJson() => {'kind': kind, 'q': q, 'category': category, 'region': region, 'sort': sort, 'deal': deal, 'limit': limit, 'offset': offset};
  @override
  bool operator ==(Object other) => other is SmQuery && other.toJson().toString() == toJson().toString();
  @override
  int get hashCode => toJson().toString().hashCode;
}

class SiteMartRepository {
  Future<dynamic> _rpc(String fn, [Json? args]) async {
    final c = SupabaseConfig.client;
    if (c == null) throw const ConfigurationException('SiteMart is not connected yet.');
    try {
      return await c.rpc(fn, params: args ?? const {});
    } catch (e) {
      final m = '$e';
      if (m.contains('PGRST202') || m.contains('Could not find the function')) throw const NetworkException('This part of SiteMart is still being switched on. Please try again later.');
      rethrow;
    }
  }

  Future<SmHome> home() async => SmHome(_map(await _rpc('sitemart_home')));
  Future<SmResults> search(SmQuery q) async => SmResults(_map(await _rpc('sitemart_search', {'p': q.toJson()})));
  Future<SmItem?> listing(String kind, String id) async {
    final r = await _rpc('sitemart_listing', {'p_kind': kind, 'p_id': id});
    return r is Map ? SmItem(_map(r)) : null;
  }

  Future<Json?> supplier(String id) async {
    final r = await _rpc('sitemart_supplier', {'p_id': id});
    return r is Map ? _map(r) : null;
  }

  Future<SmMe?> me() async {
    if (SupabaseConfig.client?.auth.currentUser == null) return null;
    final r = await _rpc('sm_me');
    return r is Map ? SmMe(_map(r)) : null;
  }

  Future<void> register(Json p) => _rpc('sm_register', {'p': p});
  Future<bool> toggleSaved(String kind, String id) async => (await _rpc('sm_toggle_saved', {'p_kind': kind, 'p_id': id})) == true;
  Future<void> listingDetails(String kind, String id, Json p) => _rpc('sm_listing_details', {'p_kind': kind, 'p_id': id, 'p': p});

  /// Uploads into the member's own folder of the private bucket, then asks BAID X to review.
  Future<void> submitVerification(String kind, List<(String, Uint8List)> files, String? note) async {
    final c = SupabaseConfig.client;
    final uid = c?.auth.currentUser?.id;
    if (c == null || uid == null) throw const AuthFlowException('Sign in to send documents.');
    final paths = <String>[];
    for (final (name, bytes) in files) {
      final safe = name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final path = '$uid/${DateTime.now().millisecondsSinceEpoch}-${safe.length > 80 ? safe.substring(safe.length - 80) : safe}';
      await c.storage.from('sm-verification').uploadBinary(path, bytes);
      paths.add(path);
    }
    await _rpc('sm_submit_verification', {'p_kind': kind, 'p_documents': paths, 'p_note': (note ?? '').trim().isEmpty ? null : note!.trim()});
  }
}

final siteMartRepositoryProvider = Provider((ref) => SiteMartRepository());
final smHomeProvider = FutureProvider<SmHome>((ref) => ref.read(siteMartRepositoryProvider).home());
final smSearchProvider = FutureProvider.family<SmResults, SmQuery>((ref, q) => ref.read(siteMartRepositoryProvider).search(q));
final smListingProvider = FutureProvider.family<SmItem?, (String, String)>((ref, k) => ref.read(siteMartRepositoryProvider).listing(k.$1, k.$2));
final smSupplierProvider = FutureProvider.family<Json?, String>((ref, id) => ref.read(siteMartRepositoryProvider).supplier(id));
final smMeProvider = FutureProvider<SmMe?>((ref) => ref.read(siteMartRepositoryProvider).me());
