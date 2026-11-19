import 'package:baid_x_mobile/core/router/route_guards.dart';
import 'package:baid_x_mobile/features/sitemart/data/sitemart_repository.dart';
import 'package:baid_x_mobile/features/sitemart/presentation/sitemart_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SiteMart money and units', () {
    test('formats cedis like the website', () {
      expect(smMoney(95), 'GH₵95');
      expect(smMoney(15000), 'GH₵15,000');
      expect(smMoney(1234567.5), 'GH₵1,234,567.50');
    });
    test('names units in singular and plural', () {
      expect(smUnit('bag'), 'bag');
      expect(smUnit('bag', 10), 'bags');
      expect(smUnit('cubic_metre', 3), 'm³');
      expect(smUnit('camel'), '');
    });
  });

  group('SiteMart listing prices', () {
    SmItem item(Map<String, dynamic> j) => SmItem({
      'id': 'x',
      'name': 'n',
      'supplier': {'name': 's'},
      ...j,
    });
    test('a material shows its price per unit', () {
      expect(
        smPriceLine(item({'kind': 'material', 'price': 95, 'unit': 'bag'})),
        ('GH₵95', '/bag'),
      );
    });
    test('equipment shows the day rate first, then hour, week, sale', () {
      expect(
        smPriceLine(
          item({'kind': 'equipment', 'daily_rate': 2500, 'hourly_rate': 400}),
        ),
        ('GH₵2,500', '/day'),
      );
      expect(smPriceLine(item({'kind': 'equipment', 'hourly_rate': 400})), (
        'GH₵400',
        '/hour',
      ));
      expect(smPriceLine(item({'kind': 'equipment', 'sale_price': 900000})), (
        'GH₵900,000',
        '',
      ));
    });
    test('no price never shows zero', () {
      expect(
        smPriceLine(item({'kind': 'material', 'price': 0})).$1,
        'Ask for price',
      );
      expect(smPriceLine(item({'kind': 'equipment'})).$1, 'Ask for price');
    });
    test('rent and sale flags follow the prices', () {
      final e = item({
        'kind': 'equipment',
        'weekly_rate': 15000,
        'sale_price': 1,
      });
      expect(e.rent, isTrue);
      expect(e.sale, isTrue);
    });
  });

  group('SiteMart account', () {
    test('trust wording exists for every level and never mentions plans', () {
      for (final k in [
        'verified_business',
        'verified_identity',
        'in_review',
        'unverified',
      ]) {
        expect(smTrust[k], isNotNull);
        expect('${smTrust[k]}'.toLowerCase(), isNot(contains('plan')));
      }
    });
    test('ten account types, three of them sellers', () {
      expect(smAccountTypes.length, 10);
      expect(smSellerTypes, {
        'material_supplier',
        'equipment_owner',
        'rental_company',
      });
    });
    test('saved items are matched by kind and id', () {
      final me = SmMe({
        'saved': [
          {'kind': 'material', 'id': 'a'},
        ],
      });
      expect(me.isSaved('material', 'a'), isTrue);
      expect(me.isSaved('equipment', 'a'), isFalse);
    });
  });

  test('SiteMart can be browsed without signing in', () {
    expect(isPublicBrowse('/sitemart'), isTrue);
    expect(isPublicBrowse('/sitemart/item/material/x'), isTrue);
    expect(isPublicBrowse('/sitemartish'), isFalse);
  });
}
