import 'package:calorai/screens/v3/paywall_pricing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

Package _pkg(PackageType type, double price, String priceString, String currency, {String? perMonth}) => Package(
      type == PackageType.annual ? r'$rc_annual' : r'$rc_monthly',
      type,
      StoreProduct(
        type == PackageType.annual ? 'calorai_premium_yearly' : 'calorai_premium_monthly',
        'desc',
        'CalorAI Premium',
        price,
        priceString,
        currency,
        pricePerMonthString: perMonth,
      ),
      const PresentedOfferingContext('default', null, null),
    );

void main() {
  group('annualSavingPercent', () {
    test('works the same in any currency', () {
      expect(annualSavingPercent(monthlyPrice: 4.99, annualPrice: 29.99), 50); // dollars
      expect(annualSavingPercent(monthlyPrice: 399, annualPrice: 2499), 48); // Indian rupees
      expect(annualSavingPercent(monthlyPrice: 1499, annualPrice: 9999), 44); // Pakistani rupees
    });

    test('nothing to say when it cannot be worked out or is not worth mentioning', () {
      expect(annualSavingPercent(monthlyPrice: null, annualPrice: 29.99), isNull);
      expect(annualSavingPercent(monthlyPrice: 4.99, annualPrice: null), isNull);
      expect(annualSavingPercent(monthlyPrice: 0, annualPrice: 29.99), isNull);
      expect(annualSavingPercent(monthlyPrice: 4.99, annualPrice: 58.0), isNull, reason: 'about 3%');
      expect(annualSavingPercent(monthlyPrice: 4.99, annualPrice: 70), isNull, reason: 'dearer than 12 months');
      expect(annualSavingPercent(monthlyPrice: 4.99, annualPrice: 0.1), isNull, reason: 'a price that is clearly wrong');
    });
  });

  group('planPricesOf', () {
    test('Pakistan: the saving and the per-month text come from the store prices', () {
      final p = planPricesOf([
        _pkg(PackageType.annual, 9999, 'Rs 9,999', 'PKR', perMonth: 'Rs 833'),
        _pkg(PackageType.monthly, 1499, 'Rs 1,499', 'PKR'),
      ]);
      expect(p.monthly!.storeProduct.priceString, 'Rs 1,499');
      expect(p.annual!.storeProduct.priceString, 'Rs 9,999');
      expect(p.savingPercent, 44);
      expect(p.annualPerMonthText, 'Rs 833');
    });

    test('India and the US give their own numbers, nothing is shared between countries', () {
      final india = planPricesOf([
        _pkg(PackageType.monthly, 399, '₹399', 'INR'),
        _pkg(PackageType.annual, 2499, '₹2,499', 'INR', perMonth: '₹208'),
      ]);
      final us = planPricesOf([
        _pkg(PackageType.monthly, 4.99, r'$4.99', 'USD'),
        _pkg(PackageType.annual, 29.99, r'$29.99', 'USD', perMonth: r'$2.50'),
      ]);
      expect(india.savingPercent, 48);
      expect(us.savingPercent, 50);
      expect(india.annualPerMonthText, '₹208');
      expect(us.annualPerMonthText, r'$2.50');
    });

    test('plans in different currencies are never compared', () {
      final p = planPricesOf([
        _pkg(PackageType.monthly, 4.99, r'$4.99', 'USD'),
        _pkg(PackageType.annual, 2499, '₹2,499', 'INR'),
      ]);
      expect(p.savingPercent, isNull);
    });

    test('only one plan, or none: no saving, no crash', () {
      expect(planPricesOf([_pkg(PackageType.monthly, 4.99, r'$4.99', 'USD')]).savingPercent, isNull);
      final none = planPricesOf(const []);
      expect(none.monthly, isNull);
      expect(none.annual, isNull);
      expect(none.annualPerMonthText, isNull);
    });
  });
}
