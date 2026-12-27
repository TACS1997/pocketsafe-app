// PocketSafe: the parts of an account's page ("folha da conta") and of All spending ("balancete").
import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addCategoryPage.dart';
import 'package:budget/pages/transactionFilters.dart';
import 'package:budget/pocketsafe/analysisPages.dart' show timesText;
import 'package:budget/pocketsafe/budgetPages.dart' show periodName;
import 'package:budget/pocketsafe/livro.dart' show livroSide;
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/struct/spendingSummaryHelper.dart';
import 'package:budget/widgets/openPopup.dart' show RoutesToPopAfterDelete;
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Where the money went (or came from) in [range]. In an account: a strip and one line per category.
/// In All spending ([previous] and [table]): the balance sheet, beside the period before.
class CategoriesOfPeriod extends StatefulWidget {
  const CategoriesOfPeriod({super.key, required this.walletPks, required this.searchFilters, required this.range, this.previous, required this.table, required this.onCategory, required this.onIncome});
  final List<String>? walletPks;
  final SearchFilters? searchFilters;
  final DateTimeRange? range, previous;
  final bool table;
  final void Function(TransactionCategory?) onCategory;
  final void Function(bool?) onIncome; // null: both
  @override
  State<CategoriesOfPeriod> createState() => _CategoriesOfPeriodState();
}

class _CategoriesOfPeriodState extends State<CategoriesOfPeriod> {
  TransactionCategory? selected;
  int kind = 0; // out, in, both
  bool subs = appStateSettings["showAllSubcategories"] == true;

  Stream<List<CategoryWithTotal>> _watch(DateTimeRange? r) => database.watchTotalSpentInEachCategoryInTimeRangeFromCategories(
        allWallets: Provider.of<AllWallets>(context),
        start: DateTime.now(),
        end: DateTime.now(),
        categoryFks: null,
        categoryFksExclude: null,
        budgetTransactionFilters: null,
        memberTransactionFilters: null,
        allTime: true,
        walletPks: widget.walletPks,
        isIncome: const [false, true, null][kind],
        forcedDateTimeRange: r,
        countUnassignedTransactions: true,
        includeAllSubCategories: true,
        searchFilters: (widget.searchFilters ?? SearchFilters()).copyWith(forceSetDateTimeRange: true, dateTimeRange: r),
      );

  void _kind(int k) {
    setState(() {
      kind = k;
      selected = null;
    });
    widget.onIncome(const [false, true, null][k]);
    widget.onCategory(null);
  }

  void _pick(TransactionCategory c) {
    setState(() => selected = selected?.categoryPk == c.categoryPk ? null : c);
    widget.onCategory(selected);
  }

  void _edit(TransactionCategory c) => pushRoute(context, AddCategoryPage(category: c, routesToPopAfterDelete: RoutesToPopAfterDelete.One));

  Widget _subsTag() => LivroTags(["subcategories".tr()], selected: {if (subs) 0}, onTap: (_) {
        setState(() => subs = !subs);
        updateSettings("showAllSubcategories", subs, updateGlobalState: false);
      });

  bool _open(TransactionCategory main) => subs || main.categoryPk == selected?.categoryPk || main.categoryPk == selected?.mainCategoryPk;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<CategoryWithTotal>>(
        stream: _watch(widget.range),
        builder: (context, now) => widget.table && widget.previous != null
            ? StreamBuilder<List<CategoryWithTotal>>(stream: _watch(widget.previous), builder: (context, before) => _table(now.data ?? [], before.data ?? []))
            : widget.table
                ? _table(now.data ?? [], null)
                : _list(now.data ?? []),
      );

  Widget _list(List<CategoryWithTotal> data) {
    final s = watchTotalSpentInTimeRangeHelper(dataInput: data, showAllSubcategories: subs, multiplyTotalBy: 1), total = s.totalSpent.abs();
    final ink = getColor(context, "black"), muted = getColor(context, "textLight"), all = Provider.of<AllWallets>(context);
    Color colour(TransactionCategory c) => HexColor(c.colour, defaultColor: Theme.of(context).colorScheme.primary);
    Widget row(CategoryWithTotal c, double of, {bool sub = false}) {
      final on = selected?.categoryPk == c.category.categoryPk;
      final pct = of == 0 ? 0 : c.total.abs() / of * 100;
      return Padding(
        padding: EdgeInsetsDirectional.only(start: sub ? 27 : 0),
        child: LivroListTile(
          leading: sub ? null : Container(width: 14, height: 14, color: colour(c.category)),
          title: TextFont(text: c.category.name, fontSize: sub ? 15 : 16, maxLines: 2, fontWeight: on ? FontWeight.bold : FontWeight.normal, textColor: selected == null || on ? ink : muted),
          subtitle: Text("${pct > 0 && pct < 1 ? "< 1" : pct.round()}%, ${"ps-moves${c.transactionCount == 1 ? "-1" : ""}".tr(namedArgs: {"n": "${c.transactionCount}"})}"),
          trailing: Text(convertToMoney(all, c.total.abs()), style: TextStyle(color: on ? Theme.of(context).colorScheme.primary : null)),
          onTap: () => _pick(c.category),
          onLongPress: () => _edit(c.category),
        ),
      );
    }

    final parts = s.dataFilterUnassignedTransactions.where((c) => c.total != 0).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LivroHeading(
        (kind == 1 ? "ps-came-from" : "ps-went-to").tr(),
        end: InkWell(
          onTap: () => _kind(1 - kind),
          child: Padding(padding: const EdgeInsets.fromLTRB(12, 6, 0, 0), child: TextFont(text: (kind == 1 ? "ps-outs" : "ps-ins").tr(), fontSize: 14, textColor: Theme.of(context).colorScheme.primary)),
        ),
      ),
      if (data.isEmpty) LivroNote("ps-ins-none".tr()),
      if (parts.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: SizedBox(
            height: 22,
            child: Row(children: [
              for (final (i, c) in parts.indexed) ...[
                if (i > 0) SizedBox(width: 2),
                Expanded(
                  flex: (c.total.abs() / (total == 0 ? 1 : total) * 1000).round().clamp(8, 1000).toInt(),
                  child: Semantics(
                    label: c.category.name,
                    button: true,
                    child: GestureDetector(
                      onTap: () => _pick(c.category),
                      child: Container(color: colour(c.category).withOpacity(selected == null || selected!.categoryPk == c.category.categoryPk || selected!.mainCategoryPk == c.category.categoryPk ? 1 : 0.3)),
                    ),
                  ),
                ),
              ],
            ]),
          ),
        ),
      for (final c in data)
        if (c.category.mainCategoryPk == null) ...[
          row(c, total),
          if (_open(c.category))
            for (final x in s.subCategorySpendingIndexedByMainCategoryPk[c.category.categoryPk] ?? <CategoryWithTotal>[]) row(x, c.total.abs(), sub: true),
        ],
      if (s.hasSubCategories) _subsTag(),
    ]);
  }

  Widget _table(List<CategoryWithTotal> now, List<CategoryWithTotal>? before) {
    final l = context.locale.toString(), all = Provider.of<AllWallets>(context);
    final muted = getColor(context, "textLight"), good = getColor(context, "incomeAmount"), bad = getColor(context, "expenseAmount"), accent = Theme.of(context).colorScheme.primary;
    final cur = {for (final c in now) c.category.categoryPk: c}, old = {for (final c in before ?? <CategoryWithTotal>[]) c.category.categoryPk: c};
    final cats = {for (final c in [...now, ...?before]) c.category.categoryPk: c.category}.values.toList();
    double shown(double v) => kind == 2 ? v : v.abs();
    String plain(double v) => convertToMoney(all, v, customSymbol: "").trim();
    Color diffColour(double d) => d.abs() < 0.5 ? muted : (kind == 0 ? d < 0 : d > 0) ? good : bad;

    Widget cells(String name, double a, double? b, {TransactionCategory? cat, bool sub = false, bool total = false}) {
      final on = cat != null && selected?.categoryPk == cat.categoryPk, d = a - (b ?? 0);
      Widget cell(String text, double width, double size, Color? colour, {bool bold = false}) => SizedBox(
            width: width,
            child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerEnd, child: TextFont(text: text, fontSize: size, textColor: colour, fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
          );
      return InkWell(
        onTap: cat == null ? null : () => _pick(cat),
        onLongPress: cat == null ? null : () => _edit(cat),
        child: Container(
          margin: livroSide,
          padding: EdgeInsetsDirectional.fromSTEB(sub ? 14 : 0, 8, 0, 8),
          constraints: BoxConstraints(minHeight: total ? 54 : 46),
          decoration: total ? null : BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "dividerColor")))),
          child: Row(children: [
            Expanded(child: TextFont(text: name, fontSize: total ? 17 : sub ? 14 : 16, maxLines: 2, fontWeight: total || on ? FontWeight.bold : FontWeight.normal, textColor: on ? accent : null)),
            cell(plain(a), b == null ? 120 : 78, total ? 16 : 15, total ? accent : null, bold: total),
            if (b != null) ...[
              SizedBox(width: 8),
              cell(plain(b), 78, 15, muted),
              SizedBox(width: 8),
              cell(psPrivate ? psMask : d.abs() < 0.5 ? "0" : "${d > 0 ? "+" : "−"}${NumberFormat.decimalPattern(l).format(d.abs().round())}", 52, 15, diffColour(d)),
            ],
          ]),
        ),
      );
    }

    double sum(Iterable<CategoryWithTotal> list) => list.where((c) => c.category.mainCategoryPk == null).fold(0.0, (double t, c) => t + c.total);
    double? was(String pk) => before == null ? null : shown(old[pk]?.total ?? 0);
    Widget head(String text, double width) => SizedBox(width: width, child: TextFont(text: text, fontSize: 14, textAlign: TextAlign.end, maxLines: 1, textColor: muted));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LivroTags(["ps-outs".tr(), "ps-ins".tr(), "ps-both".tr()], selected: {kind}, onTap: _kind),
      Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        padding: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "black")))),
        child: Row(children: [
          Spacer(),
          head(widget.range == null ? "all-time".tr() : before == null ? periodName(widget.range!, l) : periodName(widget.range!, l, short: true), before == null ? 160 : 78),
          if (before != null) ...[SizedBox(width: 8), head(periodName(widget.previous!, l, short: true), 78), SizedBox(width: 8), head("ps-diff".tr(), 52)],
        ]),
      ),
      if (cats.isEmpty) LivroNote("ps-ins-none".tr()),
      for (final c in cats)
        if (c.mainCategoryPk == null) ...[
          cells(c.name, shown(cur[c.categoryPk]?.total ?? 0), was(c.categoryPk), cat: c),
          if (_open(c))
            for (final x in cats)
              if (x.mainCategoryPk == c.categoryPk) cells(x.name, shown(cur[x.categoryPk]?.total ?? 0), was(x.categoryPk), cat: x, sub: true),
        ],
      if (cats.isNotEmpty) ...[
        cells("ps-total".tr(), shown(sum(now)), before == null ? null : shown(sum(before)), total: true),
        LivroDouble(),
      ],
      if (cats.any((c) => c.mainCategoryPk != null)) _subsTag(),
    ]);
  }
}
