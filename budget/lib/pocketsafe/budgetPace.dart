// The top of a budget's page: whether it is ahead of the month or behind it, and where the money goes.
import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pocketsafe/budgetCap.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/settings.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// How far below the even pace [spent] is (negative: above it), counting today, and what each day left may still take.
({double below, double perDay}) budgetPace(double spent, double amount, DateTimeRange range, DateTime now) {
  int day(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  final days = day(range.end) - day(range.start) + 1;
  final gone = (day(now) - day(range.start) + 1).clamp(0, days), left = (day(range.end) - day(now) + 1).clamp(1, days);
  return (below: amount * gone / days - spent, perDay: (amount - spent) / left);
}

/// "You are 175 € below the pace. You can spend 57 € a day."
class BudgetPaceText extends StatelessWidget {
  const BudgetPaceText({super.key, required this.budget, required this.spent, required this.range, required this.past});
  final Budget budget;
  final double spent;
  final DateTimeRange range;
  final bool past;

  @override
  Widget build(BuildContext context) {
    final all = Provider.of<AllWallets>(context);
    final amount = cappedBudget(budget, budgetAmountToPrimaryCurrency(all, budget, at: range.start), spent, range, context: context);
    final pace = budgetPace(spent, amount, range, DateTime.now());
    final over = spent > amount + 0.005;
    String key;
    double first;
    bool good;
    if (over || past) {
      key = "ps-pace-${budget.income ? "saved" : "limit"}-${over ? "over" : "under"}";
      first = (amount - spent).abs();
      good = over == budget.income;
    } else {
      key = "ps-pace-${budget.income ? "saved" : "spent"}-${pace.below >= 0 ? "below" : "above"}";
      first = pace.below.abs();
      good = (pace.below >= 0) != budget.income;
    }
    final base = TextStyle(fontFamily: appStateSettings["font"], fontFamilyFallback: ["Inter"], fontSize: 20, height: 1.35, color: getColor(context, "black"));
    // the parts between asterisks stand out; the first one says if it's going well
    final parts = key.tr(namedArgs: {"amount": convertToMoney(all, first), "day": convertToMoney(all, pace.perDay)}).split("*");
    return Text.rich(
      TextSpan(style: base, children: [
        for (var i = 0; i < parts.length; i++)
          TextSpan(
            text: parts[i],
            style: i.isEven ? null : TextStyle(fontWeight: FontWeight.w600, color: i == 1 ? getColor(context, good ? "incomeAmount" : "expenseAmount") : null),
          ),
      ]),
    );
  }
}

/// One strip cut where each category ends, the biggest first. A tap picks the category.
class BudgetStrip extends StatelessWidget {
  const BudgetStrip({super.key, required this.categories, required this.sign, required this.selectedPk, required this.onTap});
  final List<CategoryWithTotal> categories;
  final int sign;
  final String? selectedPk;
  final void Function(TransactionCategory) onTap;

  @override
  Widget build(BuildContext context) {
    final parts = categories.where((c) => c.category.mainCategoryPk == null && c.total * sign > 0).toList()..sort((a, b) => (b.total * sign).compareTo(a.total * sign));
    if (parts.isEmpty) return SizedBox.shrink();
    const shades = [1.0, 0.75, 0.52, 0.32, 0.22];
    return SizedBox(
      height: 52,
      child: Row(children: [
        for (var i = 0; i < parts.length; i++)
          Expanded(
            flex: (parts[i].total * sign * 100).round().clamp(1, 1 << 40),
            child: Semantics(
              label: parts[i].category.name,
              button: true,
              selected: selectedPk == parts[i].category.categoryPk,
              child: GestureDetector(
                onTap: () => onTap(parts[i].category),
                child: Container(
                  margin: EdgeInsetsDirectional.only(end: i == parts.length - 1 ? 0 : 2),
                  color: Theme.of(context).colorScheme.primary.withOpacity(selectedPk == null
                      ? shades[i.clamp(0, shades.length - 1)]
                      : selectedPk == parts[i].category.categoryPk
                          ? 1
                          : 0.15),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
