// Goals as wide bars, and the path of one goal or loan: a sentence, the line so far and how far it has to go.
import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addObjectivePage.dart';
import 'package:budget/pages/objectivePage.dart';
import 'package:budget/pages/objectivesListPage.dart';
import 'package:budget/pocketsafe/analysis.dart' show perMonthNeeded;
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/pocketsafe/people.dart' show SharedBadge;
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/widgets/openPopup.dart' show RoutesToPopAfterDelete;
import 'package:budget/widgets/textWidgets.dart';
import 'package:drift/drift.dart' show OrderingTerm, BooleanExpressionOperators;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

typedef _Goal = ({Objective goal, double amount, double total, double part});

class GoalsBody extends StatefulWidget {
  const GoalsBody({super.key});
  @override
  State<GoalsBody> createState() => _GoalsBodyState();
}

class _GoalsBodyState extends State<GoalsBody> {
  late final goals = database.watchAllObjectives(objectiveType: ObjectiveType.goal, hideArchived: true);

  /// Reads the goals one inside the other, so the sum and the "done" part know them all.
  Widget _read(List<Objective> left, List<_Goal> done) => left.isEmpty
      ? _page(done)
      : WatchTotalAndAmountOfObjective(
          key: ValueKey(left.first.objectivePk),
          objective: left.first,
          builder: (amount, total, part) => _read(left.sublist(1), [...done, (goal: left.first, amount: amount, total: total, part: part)]),
        );

  Widget _page(List<_Goal> all) {
    final wallets = Provider.of<AllWallets>(context), muted = getColor(context, "textLight");
    String money(double v) => convertToMoney(wallets, v);
    Widget row(_Goal g) => InkWell(
          onTap: () => pushRoute(context, ObjectivePage(objectivePk: g.goal.objectivePk)),
          onLongPress: () => pushRoute(context, AddObjectivePage(routesToPopAfterDelete: RoutesToPopAfterDelete.One, objective: g.goal)),
          child: Container(
            margin: livroSide,
            padding: const EdgeInsets.symmetric(vertical: 15),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "black")))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: TextFont(text: g.goal.name, fontSize: 20, fontWeight: FontWeight.bold, maxLines: 2)),
                SharedBadge(type: "goal", pk: g.goal.objectivePk, size: 22),
                SizedBox(width: 10),
                TextFont(text: convertToPercent(g.part * 100, useLessThanZero: true), fontSize: 19, textColor: Theme.of(context).colorScheme.primary),
              ]),
              SizedBox(height: 9),
              LivroBar(part: g.part, height: 14, colour: g.goal.colour == null ? null : HexColor(g.goal.colour)),
              SizedBox(height: 7),
              TextFont(text: "ps-livro-of".tr(namedArgs: {"spent": money(g.total), "amount": money(g.amount)}), fontSize: 14, maxLines: 2, textColor: muted),
              if (g.goal.endDate != null) TextFont(text: getObjectiveStatus(context, g.goal, g.total, g.part, g.amount), fontSize: 14, maxLines: 2, textColor: muted),
            ]),
          ),
        );
    final open = all.where((g) => g.part < 1), done = all.where((g) => g.part >= 1);
    final saved = all.where((g) => g.goal.income).fold(0.0, (double t, g) => t + g.total);
    return Column(children: [
      LivroBig(money(saved), sub: "ps-goals-saved".tr()),
      Padding(padding: livroSide, child: LivroRule(ink: true)),
      for (final g in open) row(g),
      if (all.isEmpty) LivroNote("ps-goals-none".tr()),
      if (done.isNotEmpty) ...[
        LivroHeading("ps-goals-done".tr(), end: TextFont(text: "${done.length}", fontSize: 14, textColor: muted)),
        for (final g in done) row(g),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Objective>>(stream: goals, builder: (context, s) => s.hasData ? _read(s.data!, []) : SizedBox.shrink());
}

/// The top of one goal's or loan's page.
class GoalPath extends StatefulWidget {
  const GoalPath({super.key, required this.objective, required this.amount, required this.total, required this.part});
  final Objective objective;
  final double amount, total, part;
  @override
  State<GoalPath> createState() => _GoalPathState();
}

class _GoalPathState extends State<GoalPath> {
  late final Stream<List<Transaction>> movements = () {
    final o = widget.objective;
    return (database.select(database.transactions)
          ..where((t) => (o.type == ObjectiveType.loan ? t.objectiveLoanFk : t.objectiveFk).equals(o.objectivePk) & t.paid.equals(true))
          ..orderBy([(t) => OrderingTerm.asc(t.dateCreated)]))
        .watch();
  }();

  @override
  Widget build(BuildContext context) {
    final o = widget.objective, all = Provider.of<AllWallets>(context), now = DateTime.now(), l = context.locale.toString();
    final loan = o.type == ObjectiveType.loan, good = getColor(context, "incomeAmount"), bad = getColor(context, "expenseAmount");
    String money(double v) => convertToMoney(all, v);
    if (getIsDifferenceOnlyLoan(o)) {
      final difference = getDifferenceOfLoan(o, widget.total, widget.amount);
      return Column(children: [
        LivroSay(
          widget.part >= 1 ? "all-settled".tr() : "ps-path-${difference > 0 ? "pay" : "collect"}".tr(namedArgs: {"amount": money(difference.abs())}),
          colours: [difference > 0 ? bad : good],
        ),
      ]);
    }
    final kind = loan ? (o.income ? "lent" : "owe") : (o.income ? "goal" : "spend");
    final left = widget.amount - widget.total, end = o.endDate;
    var say = "ps-path-$kind".tr(namedArgs: {"done": money(widget.total), "all": money(widget.amount)});
    if (left > 0.005 && end != null) {
      final days = end.difference(now.justDay()).inDays + 1, month = perMonthNeeded(widget.amount, widget.total, end, now);
      final date = DateFormat(end.year == now.year ? "MMMMd" : "yMMMMd", l).format(end);
      say += " " +
          (days <= 0
              ? "ps-path-late".tr(namedArgs: {"date": date})
              : days >= 60 && month != null
                  ? "ps-path-month".tr(namedArgs: {"amount": money(month), "date": date})
                  : "ps-path-day".tr(namedArgs: {"amount": money(left / days), "date": date}));
    }
    final from = DateFormat(o.dateCreated.year == now.year ? "d MMM" : "MMM y", l).format(o.dateCreated).replaceAll(".", "");
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      LivroSay(say, colours: [good]),
      LivroTwo(
        ((loan ? (o.income ? "collected" : "paid") : o.income ? "ps-goals-saved" : "ps-path-spent").tr().capitalizeFirst, money(widget.total), null),
        (left < -0.005 ? "ps-path-over".tr() : "ps-path-left".tr(), money(left.abs()), left > 0.005 ? Theme.of(context).colorScheme.primary : good),
      ),
      StreamBuilder<List<Transaction>>(
        stream: movements,
        builder: (context, s) {
          var sum = 0.0;
          final points = <(double, double)>[(o.dateCreated.millisecondsSinceEpoch.toDouble(), 0)];
          for (final t in s.data ?? <Transaction>[]) {
            if (loan && t.income != o.income) continue; // what made the loan bigger isn't progress
            final x = t.dateCreated.millisecondsSinceEpoch.toDouble();
            if (points.length == 1 && x < points.first.$1) points[0] = (x, 0);
            sum += t.amount * (o.income ? 1 : -1) * amountRatioToPrimaryCurrency(all, all.indexedByPk[t.walletFk]?.currency);
            points.add((x, sum));
          }
          if (points.length == 1) return SizedBox.shrink();
          if (points.last.$1 < now.millisecondsSinceEpoch) points.add((now.millisecondsSinceEpoch.toDouble(), sum));
          final target = left > 0.005 && end != null && end.isAfter(now) ? (end.millisecondsSinceEpoch.toDouble(), widget.amount) : null;
          return LivroLine(
            points: points,
            target: target,
            semantics: say.replaceAll("*", ""),
            labels: [from, target == null ? "today".tr().toLowerCase() : DateFormat(end!.year == now.year ? "d MMM" : "MMM y", l).format(end).replaceAll(".", "")],
          );
        },
      ),
      LivroBarRow(
        title: convertToPercent(widget.part * 100, useLessThanZero: true),
        value: end == null ? "ps-path-since".tr(namedArgs: {"date": from}) : "$from – ${DateFormat(end.year == now.year ? "d MMM" : "MMM y", l).format(end).replaceAll(".", "")}",
        valueColour: getColor(context, "textLight"),
        part: widget.part,
        height: 10,
      ),
    ]);
  }
}
