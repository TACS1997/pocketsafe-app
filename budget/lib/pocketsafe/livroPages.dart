// The parts the account book's pages are made of: ruled headings, ruled rows, tiles with a figure.
import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/budgetPage.dart';
import 'package:budget/pocketsafe/budgetCap.dart';
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// "Pessoas ........ 2" over a ruled line.
class LivroHeading extends StatelessWidget {
  const LivroHeading(this.text, {super.key, this.end, this.top = 22});
  final String text;
  final Widget? end;
  final double top;
  @override
  Widget build(BuildContext context) => Container(
        margin: EdgeInsetsDirectional.fromSTEB(16, top, 16, 0),
        padding: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "black")))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: TextFont(text: text, fontSize: 17, fontWeight: FontWeight.bold, maxLines: 2)),
          if (end != null) end!,
        ]),
      );
}

/// A ruled row: the name, a note under it, a value or a sign at the end.
class LivroRow extends StatelessWidget {
  const LivroRow({super.key, required this.title, this.sub, this.value, this.valueColour, this.titleColour, this.end, this.onTap, this.onLongPress});
  final String title;
  final String? sub, value;
  final Color? valueColour, titleColour;
  final Widget? end;
  final VoidCallback? onTap, onLongPress;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          margin: livroSide,
          padding: const EdgeInsets.symmetric(vertical: 9),
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "dividerColor")))),
          child: Row(children: [
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                TextFont(text: title, fontSize: 16, maxLines: 4, textColor: titleColour),
                if (sub != null) TextFont(text: sub!, fontSize: 13, maxLines: 6, textColor: getColor(context, "textLight")),
              ]),
            ),
            if (value != null) ...[SizedBox(width: 12), TextFont(text: value!, fontSize: 15, textColor: valueColour)],
            if (end != null) ...[SizedBox(width: 12), end!],
          ]),
        ),
      );
}

/// A square bar, [part] of it filled.
class LivroBar extends StatelessWidget {
  const LivroBar({super.key, required this.part, this.colour, this.height = 8});
  final double part, height;
  final Color? colour;
  @override
  Widget build(BuildContext context) => Container(
        height: height,
        color: getColor(context, "dividerColor"),
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: part.isFinite ? part.clamp(0.0, 1.0).toDouble() : 0,
          heightFactor: 1,
          child: ColoredBox(color: colour ?? Theme.of(context).colorScheme.primary),
        ),
      );
}

/// A square with a name and one figure.
class LivroTile extends StatelessWidget {
  const LivroTile({super.key, required this.label, required this.value, this.colour, required this.onTap});
  final String label, value;
  final Color? colour;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: getColor(context, "lightDarkAccent"),
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 78),
            padding: const EdgeInsets.all(13),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              TextFont(text: label, fontSize: 15, maxLines: 1),
              SizedBox(height: 6),
              FittedBox(fit: BoxFit.scaleDown, child: TextFont(text: value, fontSize: 19, textColor: colour)),
            ]),
          ),
        ),
      );
}

/// What a budget spent (always positive when spending), and what it may spend, over the period of [on].
class WatchBudgetSpent extends StatelessWidget {
  const WatchBudgetSpent({super.key, required this.budget, required this.builder});
  final Budget budget;
  final Widget Function(BuildContext, double spent, double amount) builder;
  @override
  Widget build(BuildContext context) {
    final all = Provider.of<AllWallets>(context), range = getBudgetDate(budget, DateTime.now());
    return StreamBuilder<List<CategoryWithTotal>>(
      stream: database.watchTotalSpentInEachCategoryInTimeRangeFromCategories(
        allWallets: all,
        start: range.start,
        end: range.end,
        categoryFks: budget.categoryFks,
        categoryFksExclude: budget.categoryFksExclude,
        budgetTransactionFilters: budget.budgetTransactionFilters,
        memberTransactionFilters: budget.memberTransactionFilters,
        onlyShowTransactionsBelongingToBudgetPk: budget.sharedKey != null || budget.addedTransactionsOnly == true ? budget.budgetPk : null,
        budget: budget,
      ),
      builder: (context, s) {
        final spent = (s.data ?? []).fold(0.0, (double t, c) => t + c.total) * determineBudgetPolarity(budget);
        return builder(context, spent, cappedBudget(budget, budgetAmountToPrimaryCurrency(all, budget), spent, range, context: context));
      },
    );
  }
}
