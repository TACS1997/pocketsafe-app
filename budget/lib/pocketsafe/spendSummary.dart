// PocketSafe: what is behind a category or a shop in the reports: how much, how often, against the time before,
// where it went, the last six months and the lines themselves.
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addTransactionPage.dart' show AddTransactionPage;
import 'package:budget/pocketsafe/analysis.dart';
import 'package:budget/pocketsafe/analysisPages.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/pocketsafe/psData.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/openPopup.dart' show RoutesToPopAfterDelete;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

/// Opens the summary of the category called [name] (the reports group by name), for [months] months from [from].
void openCategorySummary(BuildContext context, String name, DateTime from, {int months = 1, bool income = false}) =>
    pushRoute(context, SpendSummaryPage(title: name, category: name, from: from, months: months, income: income));

void openShopSummary(BuildContext context, String name, DateTime from, {int months = 1}) =>
    pushRoute(context, SpendSummaryPage(title: name, shop: name, from: from, months: months));

class SpendSummaryPage extends StatefulWidget {
  const SpendSummaryPage({super.key, required this.title, required this.from, this.category, this.shop, this.of, this.months = 1, this.income = false});
  final String title;
  final String? category, shop;

  /// Any other choice of lines, only for the period it was made for.
  final bool Function(Transaction t)? of;
  final DateTime from;
  final int months;
  final bool income;
  @override
  State<SpendSummaryPage> createState() => _SpendSummaryPageState();
}

class _SpendSummaryPageState extends State<SpendSummaryPage> {
  late DateTime from = widget.from;
  late int months = widget.months;
  int shown = 50;
  PsData? data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future _load() async {
    final d = await psData();
    if (mounted) setState(() => data = d);
  }

  @override
  Widget build(BuildContext context) {
    final d = data, l = context.locale.toString();
    final word = widget.shop?.trim().toLowerCase();
    final mine = <Transaction>[
      if (d != null)
        for (final t in d.spent)
          if ((widget.income ? t.amount > 0 : t.amount < 0) &&
              (widget.category == null || (d.categories[t.categoryFk]?.name ?? "?") == widget.category) &&
              (word == null || t.name.trim().toLowerCase() == word) &&
              widget.of?.call(t) != false)
            t
    ];
    List<Transaction> within(DateTime a, int n) =>
        [for (final t in mine) if (!t.dateCreated.isBefore(a) && t.dateCreated.isBefore(DateTime(a.year, a.month + n))) t];
    double sum(Iterable<Transaction> list) => list.fold(0.0, (a, t) => a + t.amount.abs());
    final now = within(from, months)..sort((a, b) => b.dateCreated.compareTo(a.dateCreated));
    final total = sum(now), before = sum(within(DateTime(from.year, from.month - months), months));
    final last = DateTime(from.year, from.month + months - 1);
    final six = [for (var i = 5; i >= 0; i--) DateTime(last.year, last.month - i)];
    final perMonth = [for (final m in six) sum(within(m, 1))];
    final most = perMonth.fold(0.0, (a, b) => a > b ? a : b);
    final lines = [for (final t in now) d!.line(t)];
    final subs = <String, Total>{};
    for (final t in now) {
      final name = d!.categories[t.subCategoryFk]?.name;
      if (name != null) (subs[name] ??= Total(name, 0, 0))..amount += t.amount.abs()..count += 1;
    }
    Widget bar(Total t, {VoidCallback? onTap}) => LivroBarRow(title: t.name, value: psMoney(context, t.amount), part: total == 0 ? 0 : t.amount / total, sub: timesText(t.count), onTap: onTap);
    final wholeYear = months == 12 && from.month == 1;
    return PageFramework(
      title: widget.title,
      dragDownToDismiss: true,
      horizontalPaddingConstrained: true,
      listWidgets: [
        if (widget.of == null && (months == 1 || wholeYear))
          MonthPicker(month: from, year: wholeYear, onChanged: (m) => setState(() => from = m))
        else
          LivroNote([if (months > 1) DateFormat.yMMMM(l).format(from), DateFormat.yMMMM(l).format(last)].join(" – ")),
        if (d == null) psWaiting(),
        if (d != null) ...[
          LivroBig(psMoney(context, total), sub: now.isEmpty ? "ps-ins-none".tr() : timesText(now.length)),
          if (now.length > 1) LivroRow(title: "ps-sum-each".tr(), value: psMoney(context, total / now.length)),
          if (widget.of == null && before > 0) LivroRow(title: "ps-sum-before".tr(), value: psMoney(context, before)),
          if (widget.shop == null && subs.isNotEmpty) ...[
            psHeader("subcategories"),
            for (final t in subs.values.toList()..sort((a, b) => b.amount.compareTo(a.amount))) bar(t),
          ],
          if (widget.category == null && now.isNotEmpty) ...[
            psHeader("ps-irs-cats"),
            for (final t in perCategory(lines, income: widget.income)) bar(t, onTap: () => openCategorySummary(context, t.name, from, months: months, income: widget.income)),
          ],
          if (widget.shop == null && !widget.income && now.isNotEmpty) ...[
            psHeader("ps-report-shops"),
            for (final t in perShop(lines).take(8)) bar(t, onTap: () => openShopSummary(context, t.name, from, months: months)),
          ],
          if (widget.of == null && most > 0) ...[
            psHeader("ps-sum-months"),
            for (var i = 0; i < 6; i++)
              LivroBarRow(
                title: DateFormat.yMMMM(l).format(six[i]).capitalizeFirst,
                value: psMoney(context, perMonth[i]),
                part: perMonth[i] / most,
                onTap: () => setState(() {
                  from = six[i];
                  months = 1;
                }),
              ),
          ],
          if (now.isNotEmpty) psHeader("transactions"),
          for (final t in now.take(shown))
            LivroRow(
              title: t.name.trim() == "" ? d.categories[t.categoryFk]?.name ?? "" : t.name,
              sub: DateFormat.yMMMd(l).format(t.dateCreated),
              value: psMoney(context, t.amount.abs()),
              onTap: () => pushRoute(context, AddTransactionPage(transaction: t, routesToPopAfterDelete: RoutesToPopAfterDelete.One)).then((_) => _load()),
            ),
          if (now.length > shown) LivroButtons([LivroButton("ps-sum-more".tr(), filled: false, onTap: () => setState(() => shown += 100))]),
        ],
        SizedBox(height: 40),
      ],
    );
  }
}
