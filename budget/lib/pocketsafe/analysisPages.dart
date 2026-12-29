// PocketSafe: charts and report pages (net worth, spending calendar, report, money flow, per shop,
// bill calendar, debt payoff plan). Opened from Insights; each can be switched off in Features.
import 'dart:math' as math;

import 'package:budget/pocketsafe/budgetCap.dart' show refreshMoneyFree;
import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addTransactionPage.dart' show AddTransactionPage;
import 'package:budget/pocketsafe/livro.dart' show livroSide;
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/pocketsafe/scheduledPages.dart' show dueOn, recurrenceText;
import 'package:budget/struct/currencyFunctions.dart';

import 'package:budget/widgets/openPopup.dart' show RoutesToPopAfterDelete;
import 'package:budget/widgets/transactionEntry/transactionEntryTypeButton.dart' show getTransactionActionNameFromType;
import 'package:budget/widgets/textInput.dart';
import 'package:budget/widgets/transactionEntry/transactionEntryTypeButton.dart' show openTransactionActionFromType;
import 'package:budget/widgets/selectAmount.dart' show removeTrailingZeroes;
import 'package:budget/pages/objectivesListPage.dart' show getIsDifferenceOnlyLoan;
import 'package:budget/pocketsafe/analysis.dart';
import 'package:budget/pocketsafe/psForm.dart';
import 'package:budget/pocketsafe/spendSummary.dart';
import 'package:budget/pocketsafe/insightsLogic.dart' show Line;
import 'package:budget/pocketsafe/features.dart';
import 'package:budget/pocketsafe/psData.dart';
import 'package:budget/pocketsafe/splitPage.dart' show askAmount;
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' hide TextInput;
import 'package:provider/provider.dart';
import 'package:budget/widgets/navigationFramework.dart' show navigatorKey;

String psMoney(BuildContext context, double v, {bool mask = true}) =>
    convertToMoney(mask: mask, Provider.of<AllWallets>(context, listen: false), v);

/// For notifications and other places without a widget context.
String psMoneyNoContext(double v) {
  final c = navigatorKey.currentContext;
  return c == null ? psPrivate ? psMask : "€" + v.toStringAsFixed(2) : psMoney(c, v);
}

/// Chart touch tooltips: money with 2 decimals (the library would show the raw number). [title] (x) goes on top
/// once, [name] (line index) before each value.
LineTouchData psLineTouch(BuildContext context, {String Function(int x)? title, String Function(int bar)? name}) => LineTouchData(
      touchTooltipData: LineTouchTooltipData(
        fitInsideHorizontally: true,
        fitInsideVertically: true,
        maxContentWidth: 280,
        tooltipRoundedRadius: 8,
        getTooltipColor: (_) => Colors.black.withOpacity(0.85),
        getTooltipItems: (spots) => [
          for (final (i, s) in spots.indexed)
            LineTooltipItem(
              (i == 0 && title != null ? title(s.x.round()) + "\n" : "") +
                  (name == null ? "" : name(s.barIndex) + ": ") +
                  psMoney(context, s.y),
              TextStyle(color: Color.lerp(s.bar.color ?? Colors.white, Colors.white, 0.35), fontWeight: FontWeight.bold, fontSize: 13),
            )
        ],
      ),
    );

Widget psHeader(String key) => LivroHeading(key.tr());

/// A month chooser: ‹ December 2026 ›
class MonthPicker extends StatelessWidget {
  const MonthPicker({super.key, required this.month, required this.onChanged, this.year = false});
  final DateTime month;
  final bool year;
  final ValueChanged<DateTime> onChanged;
  @override
  Widget build(BuildContext context) => LivroMonth(
        year ? "${month.year}" : DateFormat.yMMMM(context.locale.toString()).format(month).capitalizeFirst,
        onBack: () => onChanged(year ? DateTime(month.year - 1) : DateTime(month.year, month.month - 1)),
        onNext: () => onChanged(year ? DateTime(month.year + 1) : DateTime(month.year, month.month + 1)),
      );
}

// ---------- Net worth ----------

class NetWorthChart extends StatelessWidget {
  const NetWorthChart({super.key, required this.points});
  final List<(DateTime, double)> points;
  @override
  Widget build(BuildContext context) {
    if (points.length < 2) return SizedBox.shrink();
    final color = Theme.of(context).colorScheme.primary;
    final ys = points.map((p) => p.$2);
    final lo = ys.reduce(math.min), hi = ys.reduce(math.max);
    final pad = (hi - lo).abs() * 0.15 + 1;
    return SizedBox(
      height: 190,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 8, end: 20, top: 10),
        child: LineChart(LineChartData(
          minY: lo - pad,
          maxY: hi + pad,
          gridData: FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
                sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 52,
                    getTitlesWidget: (v, m) => v == m.min || v == m.max
                        ? SizedBox.shrink()
                        : Text(psPrivate ? psMask : NumberFormat.compact().format(v), style: TextStyle(fontSize: 11)))),
            bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                    showTitles: true,
                    interval: 1,
                    getTitlesWidget: (v, m) {
                      final i = v.round();
                      if (i < 0 || i >= points.length || (points.length > 6 && i.isOdd)) return SizedBox.shrink();
                      return Text(DateFormat.MMM(context.locale.toString()).format(points[i].$1), style: TextStyle(fontSize: 11));
                    })),
          ),
          lineTouchData: psLineTouch(context,
              title: (x) => x >= 0 && x < points.length ? DateFormat.yMMM(context.locale.toString()).format(points[x].$1) : ""),
          lineBarsData: [
            LineChartBarData(
              spots: [for (int i = 0; i < points.length; i++) FlSpot(i.toDouble(), points[i].$2)],
              isCurved: true,
              preventCurveOverShooting: true,
              color: color,
              barWidth: 3,
              dotData: FlDotData(show: false),
              belowBarData: BarAreaData(show: true, color: color.withOpacity(0.15)),
            ),
          ],
        )),
      ),
    );
  }
}

// ---------- Spending calendar (heatmap) ----------

class SpendingHeatmap extends StatelessWidget {
  const SpendingHeatmap({super.key, required this.month, required this.daily, this.lines = const []});
  final DateTime month;
  final Map<int, double> daily;
  final Iterable<Line> lines; // spending lines, for the day sheet

  void _openDay(BuildContext context, int d) {
    final day = [
      for (final l in lines)
        if (l.amount < 0 && l.date.year == month.year && l.date.month == month.month && l.date.day == d) l
    ]..sort((a, b) => a.amount.compareTo(b.amount));
    openBottomSheet(
      context,
      PopupFramework(
        hasPadding: false,
        title: DateFormat.yMMMMEEEEd(context.locale.toString()).format(DateTime(month.year, month.month, d)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextFont(
              text: day.isEmpty ? "ps-nospend-day".tr() : "ps-day-total".tr(namedArgs: {"amount": psMoney(context, daily[d] ?? 0)}),
              fontSize: 20,
              fontWeight: FontWeight.bold,
              textAlign: TextAlign.center,
              maxLines: 2),
          SizedBox(height: 8),
          for (final l in day)
            LivroListTile(
              title: Text(l.title.isEmpty ? (l.category ?? "") : l.title),
              subtitle: l.category == null || l.title.isEmpty ? null : Text(l.category!),
              trailing: Text(psMoney(context, -l.amount), style: TextStyle(fontWeight: FontWeight.bold)),
            ),
        ]),
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    final days = DateTime(month.year, month.month + 1, 0).day;
    final firstWeekday = DateTime(month.year, month.month, 1).weekday; // 1 = Monday
    final maxV = daily.values.fold(0.0, math.max);
    final today = DateTime.now();
    final scheme = Theme.of(context).colorScheme;
    return Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: 520), child: Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
      child: Column(children: [
        Row(children: [
          for (int i = 0; i < 7; i++)
            Expanded(
                child: Center(
                    child: Text(DateFormat.E(context.locale.toString()).format(DateTime(2024, 1, 1 + i)).substring(0, 1),
                        style: TextStyle(fontSize: 12, color: getColor(context, "textLight"))))),
        ]),
        SizedBox(height: 4),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: NeverScrollableScrollPhysics(),
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          childAspectRatio: 1.3,
          children: [
            for (int i = 1; i < firstWeekday; i++) SizedBox.shrink(),
            for (int d = 1; d <= days; d++)
              Builder(builder: (context) {
                final v = daily[d] ?? 0;
                final future = DateTime(month.year, month.month, d).isAfter(today);
                final t = maxV == 0 ? 0.0 : (v / maxV).clamp(0.0, 1.0);
                final back = future
                    ? Colors.transparent
                    : v == 0
                        ? getColor(context, "incomeAmount").withOpacity(0.18)
                        : Color.lerp(scheme.secondaryContainer, getColor(context, "expenseAmount"), t)!;
                return GestureDetector(
                  onTap: future ? null : () => _openDay(context, d),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: back,
                      borderRadius: BorderRadius.circular(0),
                      border: future ? Border.all(color: scheme.secondaryContainer) : null,
                    ),
                    child: Text("$d", style: TextStyle(fontSize: 12, color: v == 0 || future ? null : inkOn(back))),
                  ),
                );
              }),
          ],
        ),
      ]),
    )));
  }
}

// ---------- Report (month / year) ----------

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});
  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  bool year = false;
  PsData? data;

  @override
  void initState() {
    super.initState();
    psData().then((d) => mounted ? setState(() => data = d) : null);
  }

  String _money(double v) => psMoney(context, v);

  /// Costs, income and what was kept in one sentence.
  Widget _say(Report r, DateTime from, DateTime prev) {
    final l = context.locale.toString(), good = getColor(context, "incomeAmount"), bad = getColor(context, "expenseAmount");
    String name(DateTime d) => year ? "${d.year}" : DateFormat.MMMM(l).format(d);
    final pct = r.prevSpent > 0 ? ((r.spent / r.prevSpent - 1) * 100).round() : null;
    var text = "ps-rep-cost${pct == null || pct == 0 ? "" : pct > 0 ? "-more" : "-less"}"
        .tr(namedArgs: {"period": name(from).capitalizeFirst, "amount": _money(r.spent), "pct": "${pct?.abs()}%", "prev": name(prev)});
    if (r.income > 0) text += " " + "ps-rep-${r.saved >= 0 ? "kept" : "lost"}".tr(namedArgs: {"amount": _money(r.saved.abs())});
    return LivroSay(text, colours: [null, if (pct != null && pct != 0) pct > 0 ? bad : good, r.saved >= 0 ? good : bad]);
  }

  List<Widget> _lists(Report r, DateTime from, int months) => [
        if (r.categories.isNotEmpty) psHeader("ps-rep-most"),
        for (final t in r.categories.take(8)) LivroBarRow(title: t.name, value: _money(t.amount), part: t.amount / r.categories.first.amount, onTap: () => openCategorySummary(context, t.name, from, months: months)),
        if (r.shops.isNotEmpty) psHeader("ps-report-shops"),
        for (final t in r.shops.take(8)) LivroRow(title: t.name, sub: timesText(t.count), value: _money(t.amount), onTap: () => openShopSummary(context, t.name, from, months: months)),
      ];

  /// The whole year in twelve squares; a tap opens that month.
  List<Widget> _year(PsData d, Report r) {
    final now = DateTime.now(), l = context.locale.toString(), c = Theme.of(context).colorScheme, ink = getColor(context, "black");
    final months = [
      for (var m = 1; m <= 12; m++)
        d.spending.where((x) => x.amount < 0 && x.date.year == month.year && x.date.month == m).fold(0.0, (double t, x) => t - x.amount),
    ];
    final spent = [for (var i = 0; i < 12; i++) if (months[i] > 0) i]..sort((a, b) => months[a].compareTo(months[b]));
    String named(int i) => "${DateFormat.MMMM(l).format(DateTime(month.year, i + 1))}, ${_money(months[i])}";
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.65,
          children: [
            for (var i = 0; i < 12; i++)
              () {
                final here = month.year == now.year && i + 1 == now.month;
                return Material(
                  color: here ? c.primary : getColor(context, "lightDarkAccent"),
                  child: InkWell(
                    onTap: () => setState(() {
                      year = false;
                      month = DateTime(month.year, i + 1);
                    }),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        TextFont(text: DateFormat.MMM(l).format(DateTime(month.year, i + 1)).replaceAll(".", ""), fontSize: 14, textColor: here ? c.onPrimary : ink),
                        FittedBox(child: TextFont(text: months[i] == 0 ? "–" : _money(months[i]), fontSize: 16, textColor: here ? c.onPrimary : ink)),
                      ]),
                    ),
                  ),
                );
              }(),
          ],
        ),
      ),
      LivroTotal("${month.year}", _money(r.spent)),
      if (spent.length > 1) ...[
        LivroRow(title: "ps-rep-dearest".tr(), value: named(spent.last), valueColour: getColor(context, "expenseAmount")),
        LivroRow(title: "ps-rep-lightest".tr(), value: named(spent.first), valueColour: getColor(context, "incomeAmount")),
      ],
      LivroRow(title: "ps-rep-saved".tr(), value: _money(r.saved), valueColour: getColor(context, r.saved < 0 ? "expenseAmount" : "incomeAmount")),
      LivroNote("ps-rep-tap".tr()),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    final from = year ? DateTime(month.year) : month;
    final to = year ? DateTime(month.year + 1) : DateTime(month.year, month.month + 1);
    final prevFrom = year ? DateTime(month.year - 1) : DateTime(month.year, month.month - 1);
    final r = d == null ? null : report(d.spending, from, to, prevFrom);
    return PageFramework(
      title: "ps-f-reports".tr(),
      dragDownToDismiss: true,
      horizontalPaddingConstrained: true,
      listWidgets: [
        LivroTags(["ps-month".tr(), "ps-year".tr()], selected: {year ? 1 : 0}, onTap: (i) => setState(() => year = i == 1)),
        MonthPicker(month: month, year: year, onChanged: (m) => setState(() => month = m)),
        if (r == null) psWaiting(),
        if (r != null) ...[
          _say(r, from, prevFrom),
          if (year) ..._year(d!, r) else LivroTwo(("ps-in".tr(), _money(r.income), getColor(context, "incomeAmount")), ("ps-out".tr(), _money(r.spent), getColor(context, "expenseAmount"))),
          ..._lists(r, from, year ? 12 : 1),
        ],
        SizedBox(height: 40),
      ],
    );
  }
}

/// "6 vezes"
String timesText(int n) => "ps-times${n == 1 ? "-1" : ""}".tr(namedArgs: {"n": "$n"});

Widget psWaiting() => Padding(padding: const EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));

// ---------- Money flow ----------

class MoneyFlowPage extends StatefulWidget {
  const MoneyFlowPage({super.key});
  @override
  State<MoneyFlowPage> createState() => _MoneyFlowPageState();
}

class _MoneyFlowPageState extends State<MoneyFlowPage> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  PsData? data;
  @override
  void initState() {
    super.initState();
    psData().then((d) => mounted ? setState(() => data = d) : null);
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    final lines = d?.spending.where((l) => l.date.year == month.year && l.date.month == month.month).toList() ?? [];
    final ins = perCategory(lines, income: true), outs = perCategory(lines);
    final inTotal = ins.fold(0.0, (a, t) => a + t.amount), outTotal = outs.fold(0.0, (a, t) => a + t.amount);
    // money that came in climbs, every category goes down from there; what is left is the last step
    final incomes = [...ins.take(5), if (ins.length > 5) Total("ps-others".tr(), ins.skip(5).fold(0.0, (a, t) => a + t.amount), 0)];
    if (outTotal > inTotal + 0.005) incomes.add(Total("ps-from-savings".tr(), outTotal - inTotal, 0));
    final costs = [...outs.take(9), if (outs.length > 9) Total("ps-others".tr(), outs.skip(9).fold(0.0, (a, t) => a + t.amount), 0)];
    final top = math.max(inTotal, outTotal), left = inTotal - outTotal, good = getColor(context, "incomeAmount"), bad = getColor(context, "expenseAmount");
    var at = 0.0;
    final steps = <Widget>[];
    for (final t in incomes) {
      steps.add(_FlowStep(onTap: ins.contains(t) ? () => openCategorySummary(context, t.name, month, income: true) : null, name: t.name, value: "+" + psMoney(context, t.amount), from: at / top, part: t.amount / top, colour: good));
      at += t.amount;
    }
    for (final t in costs) {
      at -= t.amount;
      steps.add(_FlowStep(onTap: outs.contains(t) ? () => openCategorySummary(context, t.name, month) : null, name: t.name, value: "−" + psMoney(context, t.amount), from: math.max(0, at / top), part: t.amount / top, colour: bad));
    }
    return PageFramework(
      title: "ps-f-moneyFlow".tr(),
      dragDownToDismiss: true,
      horizontalPaddingConstrained: true,
      listWidgets: [
        MonthPicker(month: month, onChanged: (m) => setState(() => month = m)),
        if (d == null) psWaiting(),
        if (d != null && steps.isEmpty) LivroNote("ps-ins-none".tr()),
        if (steps.isNotEmpty) ...[
          LivroSay(
            "ps-flow-${inTotal == 0 ? "none" : left >= 0 ? "left" : "short"}".tr(namedArgs: {"in": psMoney(context, inTotal), "left": psMoney(context, left.abs()), "out": psMoney(context, outTotal)}),
            colours: [null, left >= 0 ? good : bad],
          ),
          ...steps,
          if (left > 0.005) _FlowStep(name: "ps-flow-stays".tr(), value: psMoney(context, left), from: 0, part: left / top, colour: Theme.of(context).colorScheme.primary),
        ],
        SizedBox(height: 40),
      ],
    );
  }
}

/// One step of the staircase: where it starts and how long it is, as parts of the whole width.
class _FlowStep extends StatelessWidget {
  const _FlowStep({required this.name, required this.value, required this.from, required this.part, required this.colour, this.onTap});
  final VoidCallback? onTap;
  final String name, value;
  final double from, part;
  final Color colour;
  @override
  Widget build(BuildContext context) => InkWell(
      onTap: onTap,
      child: Container(
        margin: livroSide,
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "dividerColor")))),
        child: Column(children: [
          Row(children: [Expanded(child: TextFont(text: name, fontSize: 16, maxLines: 2)), TextFont(text: value, fontSize: 15, textColor: colour)]),
          SizedBox(height: 6),
          ColoredBox(
            color: getColor(context, "lightDarkAccent"),
            child: LayoutBuilder(
              builder: (context, size) => SizedBox(
                height: 18,
                width: size.maxWidth,
                child: Stack(children: [Positioned(left: size.maxWidth * from, top: 0, bottom: 0, width: math.max(2, size.maxWidth * part), child: ColoredBox(color: colour))]),
              ),
            ),
          ),
        ]),
      ));
}

// ---------- Per shop ----------

class PerShopPage extends StatefulWidget {
  const PerShopPage({super.key});
  @override
  State<PerShopPage> createState() => _PerShopPageState();
}

class _PerShopPageState extends State<PerShopPage> {
  int months = 1;
  String? search; // null: closed
  PsData? data;
  @override
  void initState() {
    super.initState();
    psData().then((d) => mounted ? setState(() => data = d) : null);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month - months + 1);
    final shops = data == null ? <Total>[] : perShop(data!.spending.where((l) => !l.date.isBefore(from)));
    final max = shops.isEmpty ? 0.0 : shops.first.amount;
    final shown = search == null ? shops : shops.where((t) => t.name.toLowerCase().contains(search!.trim().toLowerCase())).toList();
    return PageFramework(
      title: "ps-f-perShop".tr(),
      dragDownToDismiss: true,
      horizontalPaddingConstrained: true,
      actions: [
        IconButton(tooltip: "search".tr(), icon: Icon(search == null ? Icons.search_rounded : Icons.search_off_rounded), onPressed: () => setState(() => search = search == null ? "" : null)),
      ],
      listWidgets: [
        if (search != null)
          TextInput(labelText: "search".tr(), icon: Icons.search_rounded, padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 0), autoFocus: true, onChanged: (v) => setState(() => search = v)),
        LivroTags(["ps-month".tr(), "ps-3-months".tr(), "ps-year".tr()], selected: {const [1, 3, 12].indexOf(months)}, onTap: (i) => setState(() => months = const [1, 3, 12][i])),
        if (data == null) psWaiting(),
        if (data != null && shown.isEmpty) LivroNote("ps-ins-none".tr()),
        for (final t in shown.take(40))
          LivroBarRow(
            title: t.name,
            value: psMoney(context, t.amount),
            part: max == 0 ? 0 : t.amount / max,
            sub: t.count == 1 ? timesText(1) : "${timesText(t.count)}, ${"ps-shop-each".tr(namedArgs: {"amount": psMoney(context, t.amount / t.count)})}",
            onTap: () => openShopSummary(context, t.name, from, months: months),
          ),
        SizedBox(height: 40),
      ],
    );
  }
}

// ---------- Bill calendar ----------

/// Bills, subscriptions and paydays falling in [month] (repeating ones counted every time), by day.
Map<int, List<Transaction>> billsByDay(List<Transaction> all, DateTime month) {
  final out = <int, List<Transaction>>{};
  final end = DateTime(month.year, month.month + 1);
  for (final t in all) {
    if (t.paid || t.skipPaid == true) continue;
    if (![TransactionSpecialType.upcoming, TransactionSpecialType.subscription, TransactionSpecialType.repetitive].contains(t.type)) continue;
    DateTime d = t.dateCreated;
    for (int i = 0; i < 400 && d.isBefore(end); i++) {
      if (!d.isBefore(month)) (out[d.day] ??= []).add(t);
      if (t.type == TransactionSpecialType.upcoming) break;
      final n = t.periodLength ?? 1;
      d = switch (t.reoccurrence) {
        BudgetReoccurence.daily => d.add(Duration(days: n)),
        BudgetReoccurence.weekly => d.add(Duration(days: 7 * n)),
        BudgetReoccurence.yearly => DateTime(d.year + n, d.month, d.day),
        _ => DateTime(d.year, d.month + n, d.day),
      };
    }
  }
  return out;
}

final _mbRef = RegExp(r"(?:entidade|ent\.?)\s*:?\s*(\d{5}).*?(?:refer[eê]ncia|ref\.?)\s*:?\s*([\d ]{9,11})", caseSensitive: false, dotAll: true);

class BillCalendarPage extends StatefulWidget {
  const BillCalendarPage({super.key});
  @override
  State<BillCalendarPage> createState() => _BillCalendarPageState();
}

class _BillCalendarPageState extends State<BillCalendarPage> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  PsData? data;
  int? selected;
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => psData().then((d) => mounted ? setState(() => data = d) : null);

  @override
  Widget build(BuildContext context) {
    final l = context.locale.toString(), all = Provider.of<AllWallets>(context), now = DateTime.now();
    final bills = data == null ? <int, List<Transaction>>{} : billsByDay(data!.all, month);
    final line = appStateSettings["psBillLine"] == true;
    final days = DateTime(month.year, month.month + 1, 0).day, firstWeekday = DateTime(month.year, month.month, 1).weekday;
    final payday = math.min((appStateSettings["psPayday"] ?? 0) as int, days);
    final scheme = Theme.of(context).colorScheme, ink = getColor(context, "black"), muted = getColor(context, "textLight");
    final good = getColor(context, "incomeAmount"), bad = getColor(context, "expenseAmount");
    double value(Transaction t) => t.amount * amountRatioToPrimaryCurrency(all, all.indexedByPk[t.walletFk]?.currency);
    double sum(Iterable<Transaction> list) => list.fold(0.0, (double x, t) => x + value(t));
    String signed(double v) => "${v > 0 ? "+" : "−"}${psMoney(context, v.abs())}";
    final everything = bills.values.expand((x) => x);

    /// The payment, its Multibanco reference and what can be done with it.
    List<Widget> bill(Transaction t, DateTime day) {
      final m = psOn("mbRefs") ? _mbRef.firstMatch(t.note) : null;
      final next = t.dateCreated.justDay() == day; // only the one still to come can be paid; the others are repeats of it
      return [
        LivroRow(
          title: t.name,
          sub: m == null ? [dueOn(day), if (recurrenceText(t) != "") recurrenceText(t)].join(", ") : "ps-bills-ref".tr(namedArgs: {"entity": m.group(1)!, "ref": m.group(2)!.replaceAll(" ", "")}),
          value: signed(value(t)),
          valueColour: t.income ? good : bad,
          onTap: () => pushRoute(context, AddTransactionPage(transaction: t, routesToPopAfterDelete: RoutesToPopAfterDelete.One)).then((_) => _load()),
        ),
        if (m != null || next)
          LivroButtons([
            if (next) LivroButton(getTransactionActionNameFromType(t), onTap: () async {
              await openTransactionActionFromType(context, t);
              _load();
            }),
            if (m != null) LivroButton("ps-copy-ref".tr(), filled: false, onTap: () => Clipboard.setData(ClipboardData(text: "${m.group(1)} ${m.group(2)!.replaceAll(" ", "")}"))),
          ]),
      ];
    }

    return PageFramework(
      title: "ps-f-billCalendar".tr(),
      dragDownToDismiss: true,
      horizontalPaddingConstrained: true,
      listWidgets: [
        LivroTags(["ps-bills-month".tr(), "ps-bills-line".tr()], selected: {line ? 1 : 0}, onTap: (i) async {
          await updateSettings("psBillLine", i == 1, updateGlobalState: false);
          setState(() {});
        }),
        MonthPicker(month: month, onChanged: (m) => setState(() {
              month = m;
              selected = null;
            })),
        LivroTwo(("ps-bills-topay".tr(), psMoney(context, sum(everything.where((t) => !t.income)).abs()), bad), ("ps-bills-comes".tr(), psMoney(context, sum(everything.where((t) => t.income))), good)),
        if (data != null && line) ...[
          SizedBox(height: 12),
          if (bills.isEmpty) LivroNote("ps-bills-none-month".tr()),
          for (final d in bills.keys.toList()..sort())
            for (final t in bills[d]!)
              InkWell(
                onTap: () => pushRoute(context, AddTransactionPage(transaction: t, routesToPopAfterDelete: RoutesToPopAfterDelete.One)).then((_) => _load()),
                child: Padding(
                  padding: livroSide,
                  child: IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      SizedBox(width: 26, child: Padding(padding: const EdgeInsets.only(top: 11), child: TextFont(text: "$d", fontSize: 16, textAlign: TextAlign.end, textColor: d == payday ? scheme.primary : null))),
                      SizedBox(
                        width: 32,
                        child: Stack(alignment: Alignment.topCenter, children: [
                          Container(width: 3, color: ink),
                          Positioned(top: 15, child: Container(width: 13, height: 13, color: t.income ? good : bad)),
                        ]),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 10, bottom: 14),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [Expanded(child: TextFont(text: t.name, fontSize: 17, maxLines: 2)), TextFont(text: signed(value(t)), fontSize: 16, textColor: t.income ? good : bad)]),
                            TextFont(text: [dueOn(DateTime(month.year, month.month, d)), if (recurrenceText(t) != "") recurrenceText(t)].join(", "), fontSize: 13, maxLines: 2, textColor: muted),
                          ]),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
        ],
        if (data != null && !line) ...[
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 700),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Column(children: [
                  Row(children: [
                    for (int i = 0; i < 7; i++)
                      Expanded(child: TextFont(text: DateFormat.E(l).format(DateTime(2024, 1, 1 + i)).substring(0, 1).toUpperCase(), fontSize: 12, textAlign: TextAlign.center, textColor: muted)),
                  ]),
                  SizedBox(height: 6),
                  GridView.count(
                    crossAxisCount: 7,
                    shrinkWrap: true,
                    physics: NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                    childAspectRatio: 0.92,
                    children: [
                      for (int i = 1; i < firstWeekday; i++) SizedBox.shrink(),
                      for (int d = 1; d <= days; d++)
                        () {
                          final day = bills[d] ?? [], total = sum(day), pay = d == payday;
                          return Semantics(
                            button: true,
                            selected: selected == d,
                            label: "$d${day.isEmpty ? "" : ", ${signed(total)}"}",
                            excludeSemantics: true,
                            child: Material(
                              color: pay ? scheme.primary : getColor(context, "lightDarkAccent"),
                              shape: Border.all(color: selected == d || month.year == now.year && month.month == now.month && d == now.day && selected == null ? ink : Colors.transparent, width: 2),
                              child: InkWell(
                                onTap: () => setState(() => selected = d),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    TextFont(text: "$d", fontSize: 13, textColor: pay ? scheme.onPrimary : ink),
                                    Spacer(),
                                    if (day.isNotEmpty)
                                      FittedBox(child: TextFont(text: psPrivate ? psMask : (total > 0 ? "+" : "−") + NumberFormat.compact(locale: l).format(total.abs().round()), fontSize: 13, textColor: pay ? scheme.onPrimary : total > 0 ? good : bad)),
                                  ]),
                                ),
                              ),
                            ),
                          );
                        }(),
                    ],
                  ),
                ]),
              ),
            ),
          ),
          if (payday > 0) LivroNote("ps-bills-payday".tr()),
          if (selected != null) ...[
            LivroHeading(
              DateFormat.MMMMEEEEd(l).format(DateTime(month.year, month.month, selected!)).capitalizeFirst,
              end: (bills[selected] ?? []).isEmpty ? null : TextFont(text: signed(sum(bills[selected]!)), fontSize: 14, textColor: muted),
            ),
            if ((bills[selected] ?? []).isEmpty) LivroNote("ps-bills-none".tr()),
            for (final t in bills[selected] ?? <Transaction>[]) ...bill(t, DateTime(month.year, month.month, selected!)),
          ],
        ],
        if (psOn("mbRefs") && (line || selected != null)) LivroNote("ps-mb-hint".tr()),
        SizedBox(height: 40),
      ],
    );
  }
}

// ---------- Debt payoff plan ----------

/// What's still owed on a loan (positive), the same way the loan cards count it.
Future<double> loanRemaining(AllWallets aw, Objective o) async {
  final done = await database.watchTotalTowardsObjective(aw, o).first ?? 0;
  final linked = await database.watchTotalAmountObjectiveLoan(aw, o).first ?? 0;
  double target = linked;
  if (!getIsDifferenceOnlyLoan(o)) target += o.amount * (o.income ? -1 : 1);
  final total = (done - linked) * -1;
  return (target - total).abs();
}

Map<String, dynamic> _terms() => Map<String, dynamic>.from(appStateSettings["psDebtTerms"] ?? {});

class DebtPlannerPage extends StatefulWidget {
  const DebtPlannerPage({super.key});
  @override
  State<DebtPlannerPage> createState() => _DebtPlannerPageState();
}

class _DebtPlannerPageState extends State<DebtPlannerPage> {
  List<(Objective, double)>? debts;
  double extra = 0;

  @override
  void initState() {
    super.initState();
    extra = ((appStateSettings["psDebtExtra"] ?? 0) as num).toDouble();
    _load();
  }

  Future _load() async {
    final aw = Provider.of<AllWallets>(context, listen: false);
    final loans = (await database.getAllObjectives(objectiveType: ObjectiveType.loan, isArchived: false)).where((o) => o.income == false);
    final out = <(Objective, double)>[];
    for (final o in loans) {
      final r = await loanRemaining(aw, o);
      if (r > 0.005) out.add((o, r));
    }
    if (mounted) setState(() => debts = out);
  }

  /// The chart colour of a debt: chosen here, else the loan's own colour, else one from the palette.
  Color _color(Objective o, int i) {
    final c = _terms()[o.objectivePk]?["color"];
    if (c is int) return Color(c);
    if (o.colour != null) return HexColor(o.colour);
    final p = selectableColors(context);
    return p[(i * 3) % p.length];
  }

  /// The month payment of a debt: from its "pay off by" date when it has one, else the payment chosen.
  double _pay(Map? t, double remaining) {
    final by = DateTime.tryParse((t?["by"] ?? "").toString());
    if (by != null) return paymentToClear(remaining, ((t?["rate"] ?? 0) as num).toDouble(), monthsUntil(by, DateTime.now()));
    return ((t?["pay"] ?? (remaining / 24).ceilToDouble()) as num).toDouble();
  }

  Future _edit(Objective o, double remaining) async {
    final t = Map<String, dynamic>.from(_terms()[o.objectivePk] ?? {});
    final now = DateTime.now();
    final v = await psForm(
      context,
      title: "ps-debt-how".tr(namedArgs: {"name": o.name}),
      // delete = back to the default terms
      onDelete: t.isEmpty
          ? null
          : () async {
              await updateSettings("psDebtTerms", _terms()..remove(o.objectivePk), updateGlobalState: false);
              if (mounted) setState(() {});
            },
      fields: [
        PsField.number("rate", "ps-debt-rate".tr(namedArgs: {"name": o.name}),
            initial: ((t["rate"] ?? 0) as num).toDouble(), suffix: "%", icon: Icons.percent_rounded),
        PsField.choice("how", "ps-debt-how-q".tr(),
            initial: t["by"] != null ? "date" : "pay",
            options: [("pay", "ps-debt-how-pay".tr()), ("date", "ps-debt-how-date".tr())]),
        PsField.money("pay", "ps-debt-pay".tr(namedArgs: {"name": o.name}),
            initial: _pay(t, remaining), icon: Icons.payments_rounded, showIf: (v) => v["how"] == "pay"),
        PsField.color("color", "ps-debt-color".tr(),
            colors: selectableColors(context), initial: _color(o, (debts ?? []).indexWhere((d) => d.$1.objectivePk == o.objectivePk)).value),
        PsField.date("by", "ps-debt-by".tr(),
            initial: DateTime.tryParse((t["by"] ?? "").toString()) ?? DateTime(now.year + 2, now.month, now.day),
            first: DateTime(now.year, now.month + 1, now.day),
            last: DateTime(now.year + 50),
            icon: Icons.event_rounded,
            showIf: (v) => v["how"] == "date"),
      ],
    );
    if (v == null || !mounted) return;
    final Map<String, dynamic> next = {"rate": v["rate"] ?? 0, "color": v["color"]};
    if (v["how"] == "date") {
      final DateTime by = v["by"];
      next["by"] = DateTime(by.year, by.month, by.day).toIso8601String().substring(0, 10);
    } else {
      next["pay"] = v["pay"];
    }
    await updateSettings("psDebtTerms", {..._terms(), o.objectivePk: next}, updateGlobalState: false);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final ds = debts;
    final terms = _terms();
    final list = [
      for (final (o, r) in ds ?? <(Objective, double)>[])
        Debt(o.name, r, ((terms[o.objectivePk]?["rate"] ?? 0) as num).toDouble(), _pay(terms[o.objectivePk], r))
    ];
    final snow = list.isEmpty ? null : payoff(list, extra);
    final aval = list.isEmpty ? null : payoff(list, extra, avalanche: true);
    final bool avalanche = appStateSettings["psDebtAvalanche"] == true;
    final plan = avalanche ? aval : snow;
    // the month each debt is paid off in the chosen plan (null = never)
    int? paidOffMonth(int i) {
      final s = plan?.perDebt.elementAtOrNull(i);
      if (s == null) return null;
      final m = s.indexWhere((v) => v <= 0.005);
      return m < 0 ? null : m + 1;
    }
    final debtList = ds ?? <(Objective, double)>[];
    String when(PayoffPlan? p) => p?.months == null
        ? "ps-debt-never".tr()
        : DateFormat.yMMMM(context.locale.toString()).format(DateTime(DateTime.now().year, DateTime.now().month + p!.months!));
    return PageFramework(
      title: "ps-f-debtPlanner".tr(),
      dragDownToDismiss: true,
      horizontalPaddingConstrained: true,
      listWidgets: [
        if (ds == null) psWaiting(),
        if (ds != null && ds.isEmpty) LivroNote("ps-debt-none".tr()),
        if (list.isNotEmpty)
          LivroBig(
            plan?.months == null ? "–" : DateFormat.yMMM(context.locale.toString()).format(DateTime(DateTime.now().year, DateTime.now().month + plan!.months!)).replaceAll(".", ""),
            sub: plan?.months == null ? "ps-debt-never".tr() : "ps-debt-free".tr(namedArgs: {"interest": psMoney(context, plan!.interest)}),
          ),
        if (list.isNotEmpty) ...[
          SizedBox(
            height: 200,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 8, end: 20, top: 10),
              child: LineChart(LineChartData(
                gridData: FlGridData(show: false),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 48,
                          getTitlesWidget: (v, m) => Text(psPrivate ? psMask : NumberFormat.compact().format(v), style: TextStyle(fontSize: 11)))),
                  bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 24,
                          interval: math.max(1, ((plan?.remaining.length ?? 6) / 6).ceilToDouble()),
                          getTitlesWidget: (v, m) => Text("${v.round()}m", style: TextStyle(fontSize: 11)))),
                ),
                lineTouchData: psLineTouch(context,
                    title: (x) => DateFormat.yMMM(context.locale.toString()).format(DateTime(DateTime.now().year, DateTime.now().month + x)),
                    name: (i) => i < debtList.length ? debtList[i].$1.name : ""),
                lineBarsData: [
                  // one line per debt, in its colour, ending on the month it is paid off
                  for (final (i, d) in list.indexed)
                    LineChartBarData(
                      spots: [
                        FlSpot(0, d.balance),
                        for (int m = 0; m < (plan?.perDebt.elementAtOrNull(i)?.length ?? 0); m++)
                          if (m == 0 || plan!.perDebt[i][m - 1] > 0.005) FlSpot(m + 1.0, plan!.perDebt[i][m])
                      ],
                      color: _color(debtList[i].$1, i),
                      barWidth: 3,
                      dotData: FlDotData(show: false),
                    ),
                ],
              )),
            ),
          ),
          LivroSlider(
            label: "ps-debt-extra".tr(),
            text: psMoney(context, extra),
            value: extra,
            max: math.max(math.max(100, (extra / 50).ceil() * 50.0), (list.fold(0.0, (double x, d) => x + d.minPay) / 50).ceil() * 50.0),
            step: 5,
            onChanged: (v) => setState(() => extra = v),
            onEnd: (v) => updateSettings("psDebtExtra", v, updateGlobalState: false),
            onTap: () async {
              final a = await askAmount(context, "ps-debt-extra".tr(), initial: extra);
              if (a == null) return;
              await updateSettings("psDebtExtra", a, updateGlobalState: false);
              setState(() => extra = a);
            },
          ),
          () {
            final without = payoff(list, 0, avalanche: avalanche);
            if (extra <= 0 || plan?.months == null) return LivroNote("ps-debt-extra-hint".tr());
            if (without.months == null) return LivroNote("ps-debt-extra-only".tr());
            final months = without.months! - plan!.months!;
            return LivroNote("ps-debt-extra-gain${months == 1 ? "-1" : ""}".tr(namedArgs: {"n": "$months", "amount": psMoney(context, math.max(0, without.interest - plan.interest))}));
          }(),
          psHeader("ps-debt-yours"),
        ],
        for (final (i, (o, r)) in debtList.indexed)
          LivroListTile(
            leading: Container(width: 14, height: 14, color: _color(o, i)),
            title: Text(o.name),
            subtitle: Text([
              "ps-debt-terms".tr(namedArgs: {
                "rate": removeTrailingZeroes(((terms[o.objectivePk]?["rate"] ?? 0) as num).toString()),
                "pay": psMoney(context, _pay(terms[o.objectivePk], r)),
              }),
              paidOffMonth(i) == null
                  ? "ps-debt-never".tr()
                  : "ps-debt-ends".tr(namedArgs: {"date": DateFormat.yMMM(context.locale.toString()).format(DateTime(DateTime.now().year, DateTime.now().month + paidOffMonth(i)!)).replaceAll(".", "")}),
            ].join(", ")),
            trailing: Text(psMoney(context, r)),
            onTap: () => _edit(o, r),
          ),
        if (list.isNotEmpty) ...[
          if (list.length > 1) ...[
            psHeader("ps-debt-order"),
            for (final (k, p, a) in [("ps-debt-snowball", snow, false), ("ps-debt-avalanche", aval, true)])
              LivroListTile(
                leading: LivroTick(avalanche == a),
                title: Text(k.tr()),
                subtitle: Text("ps-debt-plan".tr(namedArgs: {"date": when(p), "interest": psMoney(context, p?.interest ?? 0)})),
                onTap: () async {
                  await updateSettings("psDebtAvalanche", a, updateGlobalState: false);
                  setState(() {});
                },
              ),
          ],
          LivroNote("ps-debt-intro".tr()),
        ],
        SizedBox(height: 40),
      ],
    );
  }
}

void openPsPage(BuildContext context, Widget page) => pushRoute(context, page);

/// Settings → Budgets row for the debt plan, and a payday choice for "left to spend".
List<Widget> psBudgetsRows(BuildContext context) => [
      if (psOn("debtPlanner"))
        SettingsContainer(
          icon: Icons.trending_down_rounded,
          title: "ps-f-debtPlanner".tr(),
          description: "ps-f-debtPlanner-desc".tr(),
          afterWidget: Icon(Icons.chevron_right_rounded),
          onTap: () => pushRoute(context, DebtPlannerPage()),
        ),
        StatefulBuilder(
          builder: (context, setState) => SettingsContainer(
            icon: Icons.event_available_rounded,
            title: "ps-payday".tr(),
            description: (appStateSettings["psPayday"] ?? 0) == 0
                ? "ps-payday-end".tr()
                : "ps-payday-day".tr(namedArgs: {"day": "${appStateSettings["psPayday"]}"}),
            onTap: () async {
              int? picked;
              await openBottomSheet(
                context,
                PopupFramework(
                  title: "ps-payday".tr(),
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    for (int d = 0; d <= 31; d++)
                      ChoiceChip(
                        label: Text(d == 0 ? "ps-payday-end-short".tr() : "$d"),
                        selected: (appStateSettings["psPayday"] ?? 0) == d,
                        onSelected: (_) {
                          picked = d;
                          Navigator.pop(context);
                        },
                      ),
                  ]),
                ),
              );
              if (picked == null) return;
              await updateSettings("psPayday", picked, updateGlobalState: true);
              refreshMoneyFree();
              setState(() {});
            },
          ),
        ),
    ];
