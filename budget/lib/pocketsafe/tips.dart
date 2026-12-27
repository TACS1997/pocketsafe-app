// Now and then, on the way back to a main page, a suggestion of something the app can do. Tapping it opens that page.
import 'dart:math';
import 'package:budget/functions.dart';
import 'package:budget/pages/billSplitter.dart' show BillSplitter;
import 'package:budget/pages/editHomePage.dart';
import 'package:budget/pocketsafe/analysisPages.dart';
import 'package:budget/pocketsafe/autoSettings.dart';
import 'package:budget/pocketsafe/bankPage.dart';
import 'package:budget/pocketsafe/catchingPage.dart';
import 'package:budget/pocketsafe/features.dart';
import 'package:budget/pocketsafe/goHome.dart' show openRoutes;
import 'package:budget/pocketsafe/insights.dart';
import 'package:budget/pocketsafe/irs.dart';
import 'package:budget/pocketsafe/people.dart';
import 'package:budget/pocketsafe/repeatSplits.dart';
import 'package:budget/pocketsafe/wishlist.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/navigationFramework.dart' show entireAppLoaded, navigatorKey;
import 'package:budget/widgets/openSnackbar.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

/// The text is ps-tip-<key>; a tip about a switched-off feature (same key in features.dart) is not shown.
final Map<String, (IconData, Widget Function())> psTips = {
  "billCalendar": (Icons.calendar_month_rounded, () => BillCalendarPage()),
  "rules": (Icons.rule_rounded, () => RulesPage()),
  "roundUps": (Icons.toll_rounded, () => RoundUpsPage()),
  "salarySort": (Icons.call_split_rounded, () => SalarySortPage()),
  "debtPlanner": (Icons.trending_down_rounded, () => DebtPlannerPage()),
  "irs": (Icons.receipt_long_rounded, () => IrsPage()),
  "reports": (Icons.summarize_rounded, () => ReportsPage()),
  "moneyFlow": (Icons.account_tree_rounded, () => MoneyFlowPage()),
  "perShop": (Icons.storefront_rounded, () => PerShopPage()),
  "warranty": (Icons.verified_user_rounded, () => WarrantyPage()),
  "wishlist": (Icons.favorite_border_rounded, () => WishlistPage()),
  "repeatingSplits": (Icons.repeat_rounded, () => RepeatSplitsPage()),
  "bankSync": (Icons.account_balance_rounded, () => BankPage()),
  "catching": (Icons.edit_notifications_rounded, () => PurchaseCatchingPage()),
  "insights": (Icons.insights_rounded, () => InsightsPage()),
  "people": (Icons.people_rounded, () => PeoplePage()),
  "home": (Icons.dashboard_customize_rounded, () => EditHomePage()),
  "split": (Icons.group_rounded, () => BillSplitter()),
};

const Duration tipEvery = Duration(hours: 10);

/// The tip to show now, or none: at random, never sooner than [tipEvery] after the last, all of them once before any repeats.
String? pickTip(Random random, DateTime now) {
  final last = DateTime.tryParse(appStateSettings["psTipAt"] ?? "");
  if (!psOn("tips") || (last != null && now.difference(last) < tipEvery) || random.nextInt(6) != 0) return null;
  final on = psTips.keys.where(psOn).toList();
  final seen = List<String>.from(appStateSettings["psTipsSeen"] ?? []);
  var left = on.where((k) => !seen.contains(k)).toList();
  if (left.isEmpty) {
    seen.clear();
    left = on;
  }
  if (left.isEmpty) return null;
  final tip = left[random.nextInt(left.length)];
  updateSettings("psTipAt", now.toIso8601String(), updateGlobalState: false);
  updateSettings("psTipsSeen", [...seen, tip], updateGlobalState: false);
  return tip;
}

void maybeShowTip() {
  if (!entireAppLoaded) return;
  Future.delayed(Duration(milliseconds: 1200), () {
      if (openRoutes.routes.length != 1) return; // already somewhere else
      final tip = pickTip(Random(), DateTime.now());
      if (tip == null) return;
      openSnackbar(SnackbarMessage(
        title: "ps-tip-title".tr(),
        description: "ps-tip-$tip".tr(),
        icon: psTips[tip]!.$1,
        timeout: Duration(seconds: 8),
        onTap: () {
          final context = navigatorKey.currentContext;
          if (context != null) pushRoute(context, psTips[tip]!.$2());
        },
      ));
    });
}
