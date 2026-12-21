import 'package:purchases_flutter/purchases_flutter.dart';

/// The Monthly and Annual plans of an offering, with what the paywall adds to
/// the store's own price: how much cheaper the annual plan is, and what it
/// comes to per month. Everything here is worked out from the prices the store
/// sends (so it is right in any country and any currency: US dollars, Indian
/// rupees, Pakistani rupees...). No price is written in the app.
class PlanPrices {
  const PlanPrices({this.monthly, this.annual, this.savingPercent, this.annualPerMonthText});

  final Package? monthly;
  final Package? annual;

  /// Whole percent the annual plan saves against 12 monthly payments; null
  /// when that cannot be worked out or is too small to mention.
  final int? savingPercent;

  /// The annual price spread over 12 months, in the store's own format; null if unknown.
  final String? annualPerMonthText;
}

/// Whole percent saved by paying [annualPrice] a year instead of [monthlyPrice]
/// twelve times; null if either price is missing or the saving is under 5%.
int? annualSavingPercent({required double? monthlyPrice, required double? annualPrice}) {
  if (monthlyPrice == null || annualPrice == null || monthlyPrice <= 0 || annualPrice <= 0) return null;
  final percent = ((1 - annualPrice / (monthlyPrice * 12)) * 100).round();
  return percent >= 5 && percent <= 95 ? percent : null;
}

PlanPrices planPricesOf(List<Package> packages) {
  Package? of(PackageType type) {
    for (final p in packages) {
      if (p.packageType == type) return p;
    }
    return null;
  }

  final monthly = of(PackageType.monthly);
  final annual = of(PackageType.annual);
  // Both plans must be in the same currency for the comparison to mean anything.
  final sameCurrency = monthly != null && annual != null && monthly.storeProduct.currencyCode == annual.storeProduct.currencyCode;
  return PlanPrices(
    monthly: monthly,
    annual: annual,
    savingPercent: sameCurrency
        ? annualSavingPercent(monthlyPrice: monthly.storeProduct.price, annualPrice: annual.storeProduct.price)
        : null,
    annualPerMonthText: annual?.storeProduct.pricePerMonthString,
  );
}
