// The list of budgets ("what is still left") and a budget's history (a column a period, the limit across them).
import 'dart:math' as math;

import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addBudgetPage.dart';
import 'package:budget/pages/budgetPage.dart';
import 'package:budget/pocketsafe/budgetPace.dart';
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/pocketsafe/negativeRed.dart';
import 'package:budget/pocketsafe/people.dart' show SharedBadge;
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/widgets/openPopup.dart' show RoutesToPopAfterDelete;
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// "dezembro", "dezembro 2025" for a whole month; "3 – 9 dez" for anything else.
String periodName(DateTimeRange r, String locale, {bool short = false}) {
  final thisYear = r.start.year == DateTime.now().year;
  String f(String pattern, DateTime d) => DateFormat(pattern, locale).format(d).replaceAll(".", "");
  final wholeMonth = r.start.day == 1 && r.end.month == r.start.month && r.end.year == r.start.year && r.end.add(Duration(days: 1)).month != r.start.month;
  if (short) return f(wholeMonth ? "MMM" : "d/M", r.start);
  if (wholeMonth) return f(thisYear ? "MMMM" : "MMMM y", r.start).capitalizeFirst;
  return "${f(r.start.month == r.end.month && r.start.year == r.end.year ? "d" : "d MMM", r.start)} – ${f(r.end.year == DateTime.now().year ? "d MMM" : "d MMM y", r.end)}";
}

void _edit(BuildContext context, Budget b) => pushRoute(context, AddBudgetPage(budget: b, routesToPopAfterDelete: RoutesToPopAfterDelete.All));

class BudgetsBody extends StatefulWidget {
  const BudgetsBody({super.key});
  @override
  State<BudgetsBody> createState() => _BudgetsBodyState();
}

class _BudgetsBodyState extends State<BudgetsBody> {
  late final budgets = database.watchAllBudgets();

  @override
  Widget build(BuildContext context) {
    final all = Provider.of<AllWallets>(context), l = context.locale.toString(), now = DateTime.now(), muted = getColor(context, "textLight");
    String money(double v) => convertToMoney(all, v);
    return StreamBuilder<List<Budget>>(
      stream: budgets,
      builder: (context, s) {
        if (!s.hasData) return SizedBox.shrink();
        bool stopped(Budget b) => b.archived || b.reoccurrence == BudgetReoccurence.custom && b.endDate.isBefore(now.justDay());
        final open = s.data!.where((b) => !stopped(b)).toList(), idle = s.data!.where(stopped).toList();
        final first = open.where((b) => !b.income).firstOrNull;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (first != null)
            WatchBudgetSpent(
              budget: first,
              builder: (context, spent, amount) {
                final range = getBudgetDate(first, now), day = budgetPace(spent, amount, range, now).perDay;
                return LivroSay(
                  day > 0
                      ? "ps-budgets-day".tr(namedArgs: {"amount": money(day), "name": first.name, "date": DateFormat.MMMMd(l).format(range.end)})
                      : "ps-budgets-gone".tr(namedArgs: {"name": first.name, "date": DateFormat.MMMMd(l).format(range.end)}),
                  colours: [getColor(context, day > 0 ? "incomeAmount" : "expenseAmount")],
                );
              },
            ),
          for (final b in open)
            WatchBudgetSpent(
              budget: b,
              builder: (context, spent, amount) {
                final range = getBudgetDate(b, now), left = amount - spent, days = range.end.justDay().difference(now.justDay()).inHours / 24;
                final over = left < -0.005 && !b.income;
                return InkWell(
                  onTap: () => pushRoute(context, BudgetPage(budgetPk: b.budgetPk)),
                  onLongPress: () => _edit(context, b),
                  child: Container(
                    margin: livroSide,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "black")))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: TextFont(text: b.name, fontSize: 20, fontWeight: FontWeight.bold, maxLines: 2)),
                        SharedBadge(type: "budget", pk: b.budgetPk, size: 22),
                        SizedBox(width: 10),
                        TextFont(text: money(left), fontSize: 21, textColor: over ? getColor(context, "expenseAmount") : Theme.of(context).colorScheme.primary),
                      ]),
                      SizedBox(height: 9),
                      LivroBar(part: amount == 0 ? 0 : spent / amount, height: 14, colour: over ? getColor(context, "expenseAmount") : b.colour == null ? null : HexColor(b.colour)),
                      SizedBox(height: 7),
                      TextFont(
                        text: "${"ps-livro-of".tr(namedArgs: {"spent": money(spent), "amount": money(amount)})}, " +
                            (days.round() <= 0 ? "ps-budgets-last" : days.round() == 1 ? "ps-budgets-days-1" : "ps-budgets-days").tr(namedArgs: {"n": "${days.round()}"}),
                        fontSize: 14,
                        maxLines: 2,
                        textColor: muted,
                      ),
                    ]),
                  ),
                );
              },
            ),
          if (open.isEmpty) LivroNote("ps-budgets-none".tr()),
          if (idle.isNotEmpty) ...[
            LivroHeading("ps-budgets-idle".tr(), end: TextFont(text: "${idle.length}", fontSize: 14, textColor: muted)),
            for (final b in idle)
              WatchBudgetSpent(
                budget: b,
                builder: (context, spent, amount) => LivroRow(
                  title: b.name,
                  sub: b.archived ? "ps-budgets-hidden".tr() : "ps-budgets-ended".tr(namedArgs: {"date": DateFormat.yMMMd(l).format(b.endDate)}),
                  value: money(amount - spent),
                  valueColour: psAmountColour(context, amount - spent, muted),
                  onTap: () => pushRoute(context, BudgetPage(budgetPk: b.budgetPk)),
                  onLongPress: () => _edit(context, b),
                ),
              ),
          ],
        ]);
      },
    );
  }
}

/// A column for each period, the oldest first. A tap keeps only that period in the list below; a second tap brings the others back.
class BudgetColumns extends StatefulWidget {
  const BudgetColumns({super.key, required this.budget, required this.ranges, required this.spent, required this.limit, required this.onPick});
  final Budget budget;
  final List<DateTimeRange> ranges; // the newest first
  final List<double> spent;
  final double limit;
  final void Function(int?) onPick;
  @override
  State<BudgetColumns> createState() => _BudgetColumnsState();
}

class _BudgetColumnsState extends State<BudgetColumns> {
  int? picked;
  @override
  Widget build(BuildContext context) {
    final all = Provider.of<AllWallets>(context), l = context.locale.toString(), c = Theme.of(context).colorScheme, bad = getColor(context, "expenseAmount");
    // the periods before the first movement would only be empty columns
    var count = math.min(widget.ranges.length, widget.spent.length);
    while (count > 1 && widget.spent[count - 1].abs() < 0.005) count--;
    final muted = getColor(context, "textLight");
    // the current period isn't over, so it doesn't count for the averages
    final done = [for (var i = 1; i < count; i++) if (widget.spent[i].abs() > 0.005) widget.spent[i]];
    final average = done.isEmpty ? 0.0 : done.reduce((a, b) => a + b) / done.length;
    // the limit is drawn when the spending is near it; far above, it would leave only empty space
    final most = widget.spent.take(count).fold(0.0, math.max), limit = widget.limit > 0 && widget.limit <= most * 1.25 ? widget.limit : null;
    final top = math.max(limit ?? 0, most) == 0 ? 1.0 : math.max(limit ?? 0, most);
    const height = 150.0;
    final columns = [
      for (var i = count - 1; i >= 0; i--)
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            setState(() => picked = picked == i ? null : i);
            widget.onPick(picked);
          },
          child: Semantics(
            button: true,
            selected: picked == i,
            label: "${periodName(widget.ranges[i], l)}, ${convertToMoney(all, widget.spent[i])}",
            excludeSemantics: true,
            child: Column(children: [
              Container(
                height: height,
                alignment: Alignment.bottomCenter,
                child: FractionallySizedBox(
                  widthFactor: 0.62,
                  child: Container(
                    height: math.max(2, height * widget.spent[i].clamp(0, top) / top),
                    color: (widget.spent[i] > widget.limit + 0.005 && !widget.budget.income ? bad : c.primary).withOpacity((picked ?? 0) == i ? 1 : 0.5),
                  ),
                ),
              ),
              Container(height: 1, color: getColor(context, "black")),
              SizedBox(height: 6),
              TextFont(text: periodName(widget.ranges[i], l, short: true), fontSize: 13, maxLines: 1, textColor: (picked ?? 0) == i ? c.primary : muted),
            ]),
          ),
        ),
    ];
    return Column(children: [
      LivroTwo(
        ("ps-history-${widget.budget.income ? "saved" : "spent"}".tr(), convertToMoney(all, average), null),
        (
          "ps-history-left".tr(),
          convertToMoney(all, done.isEmpty ? 0 : widget.limit - average),
          getColor(context, (widget.limit - average >= 0) == widget.budget.income && done.isNotEmpty && !widget.budget.income ? "expenseAmount" : "incomeAmount"),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
        child: LayoutBuilder(builder: (context, size) {
          final each = (size.maxWidth / count).clamp(44.0, 96.0);
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: SizedBox(
              width: each * count,
              child: Stack(children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final x in columns) SizedBox(width: each, child: x)]),
                if (limit != null)
                  Positioned(left: 0, right: 0, top: height * (1 - limit / top), child: IgnorePointer(child: CustomPaint(size: Size(each * count, 2), painter: _Dashes(muted)))),
              ]),
            ),
          );
        }),
      ),
    ]);
  }
}

class _Dashes extends CustomPainter {
  _Dashes(this.colour);
  final Color colour;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = colour
      ..strokeWidth = 2;
    for (var x = 0.0; x < size.width; x += 10) canvas.drawLine(Offset(x, 1), Offset(math.min(x + 6, size.width), 1), p);
  }

  @override
  bool shouldRepaint(_Dashes old) => old.colour != colour;
}

/// One period in the history: "Outubro, sobraram 234,00 €", "466 / 700".
class BudgetPeriodRow extends StatelessWidget {
  const BudgetPeriodRow({super.key, required this.budget, required this.range, required this.spent, required this.amount, required this.onTap});
  final Budget budget;
  final DateTimeRange range;
  final double spent, amount;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final all = Provider.of<AllWallets>(context), left = amount - spent, now = DateTime.now();
    final current = !range.end.isBefore(now.justDay()) && !range.start.isAfter(now);
    final over = left < -0.005;
    return LivroRow(
      title: periodName(range, context.locale.toString()),
      sub: "ps-history-${over ? "over" : current || budget.income ? "to-go" : "under"}".tr(namedArgs: {"amount": convertToMoney(all, left.abs())}),
      value: "${convertToMoney(all, spent)} / ${convertToMoney(all, amount)}",
      valueColour: over && !budget.income ? getColor(context, "expenseAmount") : current ? Theme.of(context).colorScheme.primary : null,
      onTap: onTap,
      onLongPress: () => _edit(context, budget),
    );
  }
}
