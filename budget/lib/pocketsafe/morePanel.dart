// The top of "More": what the bank connection has for you, and four pages with their figure on them.
import 'dart:math';

import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/budgetsListPage.dart';
import 'package:budget/pages/editBudgetPage.dart';
import 'package:budget/pages/objectivesListPage.dart';
import 'package:budget/pages/subscriptionsPage.dart';
import 'package:budget/pages/upcomingOverdueTransactionsPage.dart';
import 'package:budget/pocketsafe/bankLink.dart';
import 'package:budget/pocketsafe/bankPage.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/pocketsafe/negativeRed.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class MoreBankBlock extends StatefulWidget {
  const MoreBankBlock({super.key});
  @override
  State<MoreBankBlock> createState() => _MoreBankBlockState();
}

class _MoreBankBlockState extends State<MoreBankBlock> {
  int toCheck = 0;

  @override
  void initState() {
    super.initState();
    bankChanged.addListener(count);
    count();
  }

  @override
  void dispose() {
    bankChanged.removeListener(count);
    super.dispose();
  }

  Future count() async {
    var n = 0;
    for (final l in bankLinks()) for (final a in l["accounts"]) n += (await accountNews(a)).length;
    if (mounted) setState(() => toCheck = n);
  }

  @override
  Widget build(BuildContext context) {
    final colours = Theme.of(context).colorScheme;
    final last = [for (final l in bankLinks()) for (final a in l["accounts"]) (a["checked"] ?? 0) as int].fold(0, max);
    final bank = "ps-bank-title".tr();
    return Material(
      color: colours.primary,
      child: InkWell(
        onTap: () async {
          await pushRoute(context, BankPage());
          count();
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                TextFont(
                  text: last == 0 ? bank : toCheck > 0 ? toCheck == 1 ? "ps-more-to-check-1".tr() : "ps-more-to-check".tr(namedArgs: {"n": "$toCheck"}) : "ps-more-checked".tr(),
                  fontSize: 19, fontWeight: FontWeight.bold, textColor: colours.onPrimary, maxLines: 3,
                ),
                SizedBox(height: 3),
                TextFont(
                  text: last == 0
                      ? "ps-bank-short".tr()
                      : "$bank\n${"ps-bank-last".tr(namedArgs: {"when": DateFormat.MMMd(context.locale.toString()).add_Hm().format(DateTime.fromMillisecondsSinceEpoch(last))})}",
                  fontSize: 14, textColor: colours.onPrimary, maxLines: 4,
                ),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: colours.onPrimary),
          ]),
        ),
      ),
    );
  }
}

/// Subscriptions, Scheduled, Goals and Budgets, each with where it stands now.
class MoreTiles extends StatelessWidget {
  const MoreTiles({super.key});

  @override
  Widget build(BuildContext context) {
    final all = Provider.of<AllWallets>(context);
    String money(double v) => convertToMoney(all, v);
    void open(Widget page) => pushRoute(context, page);
    Widget pair(Widget a, Widget b) => IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: a), SizedBox(width: 8), Expanded(child: b)]),
        );

    final budgetsInBar = [for (var i = 0; i < 3; i++) appStateSettings["customNavBarShortcut$i"]].contains("budgets");
    return Column(children: [
      pair(
        StreamBuilder<List<Transaction>>(
          stream: database.getAllSubscriptions().$1,
          builder: (_, s) => LivroTile(
            label: "subscriptions".tr(),
            value: "${money(getTotalSubscriptions(all, SelectedSubscriptionsType.monthly, s.data).abs())} / ${"month".tr().toLowerCase()}",
            onTap: () => open(SubscriptionsPage()),
          ),
        ),
        StreamBuilder<TotalWithCount?>(
          stream: database.watchTotalWithCountOfUpcomingOverdue(allWallets: all, isOverdueTransactions: null),
          builder: (_, s) {
            final total = s.data?.total ?? 0;
            return LivroTile(
              label: "scheduled".tr(),
              value: money(total),
              colour: psAmountColour(context, total, getColor(context, "black")),
              onTap: () => open(UpcomingOverdueTransactions(overdueTransactions: null)),
            );
          },
        ),
      ),
      SizedBox(height: 8),
      pair(
        StreamBuilder<List<Objective>>(
          stream: database.watchAllObjectives(objectiveType: ObjectiveType.goal, hideArchived: true),
          builder: (_, s) {
            Widget tile(String value) => LivroTile(label: "goals".tr(), value: value, onTap: () => open(ObjectivesListPage(backButton: true)));
            final goals = s.data ?? [];
            if (goals.length != 1) return tile("${goals.length}");
            return WatchTotalAndAmountOfObjective(
              objective: goals.first,
              builder: (amount, total, _) => tile("ps-livro-of".tr(namedArgs: {"spent": money(total), "amount": money(amount)})),
            );
          },
        ),
        StreamBuilder<List<Budget>>(
          stream: database.watchAllBudgets(hideArchived: true),
          builder: (context, s) {
            // If the budgets have their own tab, this opens the page that edits them
            Widget tile(String value, [Color? colour]) =>
                LivroTile(label: "budgets".tr(), value: value, colour: colour, onTap: () => open(budgetsInBar ? EditBudgetPage() : BudgetsListPage(enableBackButton: true)));
            final budgets = s.data ?? [];
            if (budgets.length != 1 || budgets.first.income) return tile("${budgets.length}");
            return WatchBudgetSpent(
              budget: budgets.first,
              builder: (context, spent, amount) => amount - spent < -0.005
                  ? tile("ps-more-over".tr(namedArgs: {"amount": money(spent - amount)}), getColor(context, "expenseAmount"))
                  : tile("ps-more-left".tr(namedArgs: {"amount": money(amount - spent)}), readableOn(Theme.of(context).colorScheme.primary, [getColor(context, "lightDarkAccent")])),
            );
          },
        ),
      ),
    ]);
  }
}
