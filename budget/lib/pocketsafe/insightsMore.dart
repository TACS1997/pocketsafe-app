// PocketSafe: the extra cards at the bottom of Insights: net worth chart, spending calendar, no-spend days,
// age of money, unplanned spending, household view, and links to the other reports.
import 'package:budget/database/tables.dart';
import 'package:budget/colors.dart';
import 'package:budget/functions.dart';
import 'package:budget/pocketsafe/analysis.dart';
import 'package:budget/pocketsafe/analysisPages.dart';
import 'package:budget/pocketsafe/features.dart';
import 'package:budget/pocketsafe/irs.dart';
import 'package:budget/pocketsafe/people.dart' show personLabel, shareMembers;
import 'package:budget/pocketsafe/psData.dart';
import 'package:budget/pocketsafe/sharing.dart' show psInShare, shareLinks, shareType;
import 'package:budget/pocketsafe/spendSummary.dart';
import 'package:budget/pocketsafe/wishlist.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:flutter/material.dart';

/// This month's spending nobody planned: outside every budget (with the budgets' own rules: accounts, subcategories, dates,
/// lines left out) and neither scheduled nor put into a goal.
List<Transaction> unplannedSpending(PsData d, List<Budget> budgets, DateTime now) {
  final active = budgets.where((b) => !b.archived && !b.income).toList();
  bool any(List<String>? list, Transaction t) => list != null && (list.contains(t.categoryFk) || list.contains(t.subCategoryFk));
  bool covers(Budget b, Transaction t) {
    if (b.reoccurrence == BudgetReoccurence.custom && (t.dateCreated.justDay().isBefore(b.startDate.justDay()) || t.dateCreated.justDay().isAfter(b.endDate.justDay()))) return false;
    if (b.addedTransactionsOnly) return t.sharedReferenceBudgetPk == b.budgetPk;
    return ((b.walletFks ?? []).isEmpty || b.walletFks!.contains(t.walletFk)) &&
        t.budgetFksExclude?.contains(b.budgetPk) != true &&
        ((b.categoryFks ?? []).isEmpty || any(b.categoryFks, t)) &&
        !any(b.categoryFksExclude, t);
  }

  return [
    for (final t in d.spent)
      if (!t.income &&
          t.amount < 0 &&
          t.dateCreated.year == now.year &&
          t.dateCreated.month == now.month &&
          t.objectiveFk == null &&
          ![TransactionSpecialType.upcoming, TransactionSpecialType.subscription, TransactionSpecialType.repetitive].contains(t.type) &&
          !active.any((b) => covers(b, t)))
        t
  ];
}

class _More {
  _More(this.d, this.budgets, this.shareNames);
  final PsData d;
  final List<Budget> budgets;
  final Map<String, String> shareNames;
}

Future<_More> _load() async {
  final d = await psData();
  final names = <String, String>{};
  for (final e in shareLinks().entries) {
    final type = shareType(e.key);
    names[e.key] = type == "wallet"
        ? (await database.getWalletInstanceOrNull(e.value))?.name ?? "?"
        : type == "budget"
            ? (await database.getBudgetInstance(e.value)).name
            : (await database.getObjectiveInstance(e.value)).name;
  }
  return _More(d, await database.getAllBudgets(), names);
}

class InsightsMore extends StatefulWidget {
  const InsightsMore({super.key});
  @override
  State<InsightsMore> createState() => _InsightsMoreState();
}

class _InsightsMoreState extends State<InsightsMore> {
  late final Future<_More> future = _load();
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);

  Widget link(String feature, IconData icon, Widget page) => LivroRow(
        title: "ps-f-$feature".tr(),
        sub: "ps-f-$feature-desc".tr(),
        onTap: () => pushRoute(context, page),
      );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_More>(
      future: future,
      builder: (context, snap) {
        final m = snap.data;
        if (m == null) return Padding(padding: const EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()));
        final now = DateTime.now();
        final daily = dailySpend(m.d.spending, month);
        final isThisMonth = month.year == now.year && month.month == now.month;
        final (noDays, streak) = noSpendDays(daily, isThisMonth ? now : DateTime(month.year, month.month + 1, 0));
        final age = psOn("ageOfMoney") ? ageOfMoney(m.d.outside) : null;
        final unplanned = psOn("unplanned") ? unplannedSpending(m.d, m.budgets, now) : <Transaction>[];
        final pks = {for (final t in unplanned) t.transactionPk};
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (psOn("heatmap") || psOn("noSpend"))
            LivroNews(
              "ps-f-${psOn("heatmap") ? "heatmap" : "noSpend"}".tr(),
              !psOn("noSpend") ? null : "ps-news-nospend${isThisMonth && streak > 1 ? "-streak" : ""}".tr(namedArgs: {"n": "$noDays", "s": "$streak"}),
              children: [
                MonthPicker(month: month, onChanged: (v) => setState(() => month = v)),
                if (psOn("heatmap")) ...[SizedBox(height: 10), SpendingHeatmap(month: month, daily: daily, lines: m.d.spending)],
              ],
            ),
          if (psOn("netWorthChart"))
            () {
              final points = netWorthByMonth(m.d.paid, now), l = context.locale.toString();
              if (points.length < 2) return SizedBox.shrink();
              final grew = points.last.$2 - points.first.$2;
              return LivroNews(
                "ps-f-netWorthChart".tr(),
                "ps-news-${grew >= 0 ? "grew" : "fell"}".tr(namedArgs: {"amount": psMoney(context, grew.abs()), "month": DateFormat(points.first.$1.year == now.year ? "MMMM" : "MMMM y", l).format(points.first.$1)}),
                colours: [getColor(context, grew >= 0 ? "incomeAmount" : "expenseAmount")],
                children: [NetWorthChart(points: points)],
              );
            }(),
          if (age != null || unplanned.isNotEmpty) psHeader("ps-more-numbers"),
          if (age != null)
            LivroListTile(
              title: Text("ps-f-ageOfMoney".tr()),
              subtitle: Text("ps-age-desc".tr()),
              trailing: TextFont(text: age.round() == 1 ? "ps-day-one".tr() : "ps-days".tr(namedArgs: {"n": "${age.round()}"}), fontSize: 16),
            ),
          if (unplanned.isNotEmpty)
            LivroListTile(
              title: Text("ps-f-unplanned".tr()),
              subtitle: Text("ps-f-unplanned-desc".tr()),
              trailing: TextFont(text: psMoney(context, unplanned.fold(0.0, (a, t) => a - t.amount)), fontSize: 16),
              onTap: () => pushRoute(context, SpendSummaryPage(title: "ps-f-unplanned".tr(), of: (t) => pks.contains(t.transactionPk), from: DateTime(now.year, now.month))),
            ),
          if (psOn("household") && m.shareNames.isNotEmpty) ...[
            psHeader("ps-f-household"),
            for (final e in m.shareNames.entries)
              Builder(builder: (context) {
                final lines = m.d.all.where((t) =>
                    t.paid && t.amount < 0 && t.dateCreated.year == now.year && t.dateCreated.month == now.month && psInShare(e.key, t));
                final total = lines.fold(0.0, (a, t) => a - t.amount);
                final byWho = <String, double>{};
                for (final t in lines) {
                  final who = t.transactionOwnerEmail == null ? "ps-me".tr() : personLabel(t.transactionOwnerEmail!).split("@").first;
                  byWho[who] = (byWho[who] ?? 0) - t.amount;
                }
                return LivroListTile(
                  title: Text(e.value),
                  subtitle: Text([
                    (shareMembers()[e.key] ?? []).map((x) => personLabel(x).split("@").first).join(", "),
                    for (final w in byWho.entries) "${w.key}: ${psMoney(context, w.value)}",
                  ].where((s) => s.isNotEmpty).join(", ")),
                  trailing: TextFont(text: psMoney(context, total), fontSize: 16),
                );
              }),
          ],
          psHeader("ps-more-reports"),
          if (psOn("reports")) link("reports", Icons.summarize_rounded, ReportsPage()),
          if (psOn("moneyFlow")) link("moneyFlow", Icons.account_tree_rounded, MoneyFlowPage()),
          if (psOn("perShop")) link("perShop", Icons.storefront_rounded, PerShopPage()),
          if (psOn("billCalendar")) link("billCalendar", Icons.calendar_month_rounded, BillCalendarPage()),
          if (psOn("debtPlanner")) link("debtPlanner", Icons.trending_down_rounded, DebtPlannerPage()),
          if (psOn("irs")) link("irs", Icons.receipt_long_rounded, IrsPage()),
          if (psOn("wishlist")) link("wishlist", Icons.favorite_border_rounded, WishlistPage()),
          if (psOn("warranty")) link("warranty", Icons.verified_user_rounded, WarrantyPage()),
        ]);
      },
    );
  }
}
