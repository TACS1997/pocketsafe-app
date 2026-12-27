// PocketSafe's look (an account book: ruled lines, square corners, figures in columns), by day and by night.
import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/widgets/openPopup.dart' show RoutesToPopAfterDelete;
import 'package:budget/pages/budgetPage.dart';
import 'package:budget/pages/walletDetailsPage.dart';
import 'package:budget/pocketsafe/budgetCap.dart';
import 'package:budget/pocketsafe/holds.dart';
import 'package:budget/pocketsafe/negativeRed.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/walletEntry.dart' show setPrimaryWallet;
import 'package:drift/drift.dart' show leftOuterJoin, OrderingTerm, BooleanExpressionOperators, ComparableExpr;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:provider/provider.dart';

class _Ink {
  const _Ink(this.paper, this.ink, this.muted, this.line, this.accent, this.onAccent, this.income, this.soft, this.negative);
  final Color paper, ink, muted, line, accent, onAccent, income, soft, negative;
}

const _day = _Ink(Color(0xFFF6F8F5), Color(0xFF17201A), Color(0xFF566058), Color(0xFFC9CEC9), Color(0xFF0B6B45), Color(0xFFFFFFFF), Color(0xFF0B6B45), Color(0xFFE3EAE4), Color(0xFFB5483F));
const _night = _Ink(Color(0xFF0D100E), Color(0xFFECEDE6), Color(0xFFA3A89F), Color(0xFF2C312D), Color(0xFFFFC53D), Color(0xFF1A1200), Color(0xFF7BE0A2), Color(0xFF1A1F1B), Color(0xFFF0A096));

_Ink _of(Brightness b) => b == Brightness.light ? _day : _night;

ColorScheme livroScheme(Brightness b) {
  final c = _of(b), paper = b == Brightness.dark && appStateSettings["forceFullDarkBackground"] == true ? Colors.black : c.paper;
  return ColorScheme.fromSeed(seedColor: c.accent, brightness: b).copyWith(
    primary: c.accent, onPrimary: c.onAccent, primaryContainer: c.soft, onPrimaryContainer: c.ink,
    secondary: c.accent, onSecondary: c.onAccent, secondaryContainer: c.soft, onSecondaryContainer: c.ink,
    tertiary: c.muted, onTertiary: c.paper, tertiaryContainer: c.soft, onTertiaryContainer: c.ink,
    background: paper, onBackground: c.ink, surface: paper, onSurface: c.ink,
    surfaceVariant: c.soft, onSurfaceVariant: c.muted, surfaceTint: Colors.transparent,
    surfaceContainerLowest: paper, surfaceContainerLow: paper, surfaceContainer: c.soft, surfaceContainerHigh: c.soft, surfaceContainerHighest: c.soft,
    outline: c.muted, outlineVariant: c.line, error: c.negative, onError: c.paper,
  );
}

/// The names the app's pages ask for with getColor.
Map<String, Color?> livroColors(Brightness b, Map<String, Color?> before) {
  final c = _of(b);
  return {
    ...before,
    "white": c.paper, "black": c.ink, "textLight": c.muted,
    "lightDarkAccent": c.soft, "lightDarkAccentHeavyLight": c.soft, "lightDarkAccentHeavy": c.line,
    "canvasContainer": c.soft, "standardContainerColor": c.soft, "dividerColor": c.line,
    "shadowColor": Colors.transparent, "shadowColorLight": Colors.transparent,
    "incomeAmount": c.income, "expenseAmount": c.negative,
  };
}

ThemeData livroShapes(ThemeData t) {
  const square = RoundedRectangleBorder();
  final button = ButtonStyle(shape: WidgetStatePropertyAll(square), elevation: WidgetStatePropertyAll(0));
  final ink = t.colorScheme.onSurface, paper = t.colorScheme.background, line = ink.withValues(alpha: 0.2);
  return t.copyWith(
    filledButtonTheme: FilledButtonThemeData(style: button),
    elevatedButtonTheme: ElevatedButtonThemeData(style: button),
    outlinedButtonTheme: OutlinedButtonThemeData(style: button.copyWith(side: WidgetStatePropertyAll(BorderSide(color: ink)), foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? ink.withValues(alpha: 0.4) : ink))),
    textButtonTheme: TextButtonThemeData(style: button),
    segmentedButtonTheme: SegmentedButtonThemeData(style: button),
    // the chosen one in ink
    chipTheme: t.chipTheme.copyWith(
      shape: square,
      side: BorderSide(color: ink),
      backgroundColor: Colors.transparent,
      selectedColor: ink,
      showCheckmark: false,
      elevation: 0,
      labelStyle: TextStyle(fontFamily: appStateSettings["font"], fontSize: 15, color: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.selected) ? paper : ink)),
    ),
    progressIndicatorTheme: t.progressIndicatorTheme.copyWith(linearMinHeight: 8, borderRadius: BorderRadius.zero, linearTrackColor: line),
    checkboxTheme: t.checkboxTheme.copyWith(shape: square),
    popupMenuTheme: t.popupMenuTheme.copyWith(shape: square, elevation: 2),
    // questions come up as a drawer: at the bottom, full width, under a thick rule
    dialogTheme: t.dialogTheme.copyWith(
      alignment: Alignment.bottomCenter,
      insetPadding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 560, maxWidth: 560),
      shape: Border(top: BorderSide(color: t.colorScheme.onSurface, width: 3)),
      backgroundColor: t.colorScheme.background,
      elevation: 0,
      titleTextStyle: (t.textTheme.titleLarge ?? const TextStyle()).copyWith(fontSize: 21, fontWeight: FontWeight.w600, color: t.colorScheme.onSurface),
    ),
    cardTheme: t.cardTheme.copyWith(shape: Border(top: BorderSide(color: ink), bottom: BorderSide(color: line)), elevation: 0, color: Colors.transparent, margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6)),
  );
}

/// Calendars and clocks have their own width: they stay a window in the middle.
DialogThemeData livroPicker(BuildContext context) => DialogThemeData(shape: const RoundedRectangleBorder(), backgroundColor: Theme.of(context).dialogTheme.backgroundColor);

/// The book's own colours, until the person picks another colour in Settings.
bool get livroPalette => appStateSettings["accentColor"] == _accent && appStateSettings["materialYou"] != true && appStateSettings["accentSystemColor"] != true;
const _accent = "0xff0b6b45";

/// Once: the pages and choices this look is made for. Afterwards everything can be changed as usual.
void livroLook(Map<String, dynamic> settings) {
  // the slip has everything on one page, so it opens there; asking for the title first stays in Settings
  if (settings["livroSlip"] != true) settings.addAll({"askForTransactionTitle": false, "livroSlip": true});
  // the budget's graph up to today, not up to the end of a month still empty; the button on it brings the whole month back
  if (settings["psGraphToday"] != true) settings.addAll({"showCompressedViewBudgetGraph": true, "psGraphToday": true});
  if (settings["livro"] == true) return;
  final look = <String, dynamic>{
    "font": "IBMPlexSans", "materialYou": false, "accentSystemColor": false, "accentColor": _accent,
    "disableShadows": true, "outlinedIcons": true,
    "customNavBarShortcut0": "home", "customNavBarShortcut1": "transactions", "customNavBarShortcut2": "loans",
    "homePageOrder": [
      "walletsList", "budgets", "transactionsList",
      for (final k in settings["homePageOrder"] ?? []) if (!const ["walletsList", "budgets", "transactionsList"].contains(k)) k,
    ],
    "showWalletSwitcher": false, // the accounts at the top take its place; every other section stays, below
    for (final k in ["WalletList", "PinnedBudgets", "TransactionsList"]) "show$k": true,
  };
  // what was there before, so a version with the old look can put it back
  settings["psBeforeLivro"] = {for (final k in look.keys) k: settings[k]};
  settings.addAll({...look, "livro": true});
}

final _figures = RegExp(r"^[−+\-~≈×]? ?(?:[^\d\s\p{L}]{1,2}|[A-Z]{3}|R\$)? ?[−\-]?\d[\d\s.,/:]*(?:[^\d\s\p{L}]{1,2}|[A-Z]{3}|k|M)?$", unicode: true);

/// Amounts, dates and hours in the figures' typeface, so they line up in columns.
String? livroFont(String text) =>
    appStateSettings["font"] == "IBMPlexSans" && text.length < 24 && _figures.hasMatch(text) ? "IBMPlexMono" : appStateSettings["font"];

const livroSide = EdgeInsetsDirectional.symmetric(horizontal: 16);

class LivroRule extends StatelessWidget {
  const LivroRule({super.key, this.height = 1, this.ink = false});
  final double height;
  final bool ink;
  @override
  Widget build(BuildContext context) => Container(height: height, color: getColor(context, ink ? "black" : "dividerColor"));
}

/// "Dezembro", and the day under it.
class LivroTitle extends StatelessWidget {
  const LivroTitle({super.key});
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now(), l = context.locale.toString();
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextFont(text: DateFormat.MMMM(l).format(now).capitalizeFirst, fontSize: 28, fontWeight: FontWeight.bold, letterSpacing: -0.5, maxLines: 1),
        TextFont(text: DateFormat("d MMM, EEEE", l).format(now).replaceAll(".", ""), fontSize: 13, textColor: getColor(context, "textLight"), maxLines: 2),
      ]),
    );
  }
}

class LivroTopRule extends StatelessWidget {
  const LivroTopRule({super.key});
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 16, 4), child: LivroRule(height: 3, ink: true));
}

/// A part of Home set apart from the rest: a band across the page with its own title.
class LivroZone extends StatelessWidget {
  const LivroZone({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 6, bottom: 26),
        padding: const EdgeInsets.only(top: 16, bottom: 4),
        decoration: BoxDecoration(
          color: getColor(context, "lightDarkAccent"),
          border: Border.symmetric(horizontal: BorderSide(width: 2, color: getColor(context, "black"))),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: livroSide.add(const EdgeInsets.only(bottom: 12)), child: TextFont(text: title, fontSize: 22, fontWeight: FontWeight.bold)),
          ...children,
        ]),
      );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.end});
  final String text;
  final Widget? end;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: TextFont(text: text, fontSize: 17, fontWeight: FontWeight.bold, maxLines: 1)),
          if (end != null) end!,
        ]),
      );
}

/// Every account, then the total, underlined twice.
class LivroAccounts extends StatelessWidget {
  const LivroAccounts({super.key, required this.edit});
  final VoidCallback edit;
  @override
  Widget build(BuildContext context) {
    final all = Provider.of<AllWallets>(context);
    return StreamBuilder<List<WalletWithDetails>>(
      stream: database.watchAllWalletsWithDetails(),
      builder: (context, s) {
        if (!s.hasData) return SizedBox.shrink();
        // the list keeps the accounts chosen for Home; the total is always all of them
        final chosen = s.data!.where((w) => w.wallet.homePageWidgetDisplay?.contains(HomePageWidgetDisplay.WalletList) ?? false).toList();
        double balance(WalletWithDetails w) => authorisedBalance(w.wallet.walletPk, w.totalSpent ?? 0);
        final total = s.data!.fold(0.0, (double t, w) => t + balance(w) * amountRatioToPrimaryCurrency(all, w.wallet.currency));
        return Padding(
          padding: livroSide,
          child: Column(children: [
            for (final w in chosen.isEmpty ? s.data! : chosen)
              InkWell(
                onTap: () => pushRoute(context, WatchedWalletDetailsPage(walletPk: w.wallet.walletPk)),
                // the account new transactions go to, in bold (what a tap on the account cards did)
                onLongPress: () {
                  HapticFeedback.heavyImpact();
                  setPrimaryWallet(w.wallet.walletPk);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        TextFont(text: w.wallet.name, fontSize: 16, maxLines: 1, fontWeight: s.data!.length > 1 && w.wallet.walletPk == appStateSettings["selectedWalletPk"] ? FontWeight.bold : FontWeight.normal),
                        if (holdTotal(w.wallet.walletPk) != 0)
                          TextFont(text: "ps-hold-short".tr(namedArgs: {"amount": convertToMoney(all, holdTotal(w.wallet.walletPk), currencyKey: w.wallet.currency)}), fontSize: 12, textColor: getColor(context, "textLight")),
                      ]),
                    ),
                    SizedBox(width: 12),
                    TextFont(text: convertToMoney(all, balance(w), currencyKey: w.wallet.currency), fontSize: 16, textColor: psAmountColour(context, balance(w), getColor(context, "black"))),
                  ]),
                ),
              ),
            LivroRule(ink: true),
            InkWell(
              onLongPress: edit,
              child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                TextFont(text: "total".tr().capitalizeFirst, fontSize: 16, fontWeight: FontWeight.bold),
                SizedBox(width: 12),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextFont(text: convertToMoney(all, total), fontSize: 32, fontWeight: FontWeight.bold, textColor: psAmountColour(context, total, Theme.of(context).colorScheme.primary)),
                  ),
                ),
              ]),
            )),
            LivroRule(ink: true),
            SizedBox(height: 2),
            LivroRule(ink: true),
            SizedBox(height: 24),
          ]),
        );
      },
    );
  }
}

/// One pinned budget: what is spent of it, and a square bar for each of the categories that took most.
class LivroBudget extends StatelessWidget {
  const LivroBudget({super.key, required this.budget, required this.edit});
  final Budget budget;
  final VoidCallback edit;
  @override
  Widget build(BuildContext context) {
    final all = Provider.of<AllWallets>(context);
    final now = DateTime.now(), range = getBudgetDate(budget, now), full = budgetAmountToPrimaryCurrency(all, budget);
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
        if (!s.hasData) return SizedBox.shrink();
        final sign = determineBudgetPolarity(budget);
        final spent = s.data!.fold(0.0, (double t, c) => t + c.total) * sign;
        final amount = cappedBudget(budget, full, spent, range, context: context);
        final rows = [...s.data!]..sort((a, b) => (b.total * sign).compareTo(a.total * sign));
        double limit(CategoryWithTotal c) {
          final l = c.categoryBudgetLimit;
          if (l == null) return amount;
          return budget.isAbsoluteSpendingLimit ? categoryBudgetLimitToPrimaryCurrency(all, l) : amount * l.amount / 100;
        }

        return InkWell(
          onTap: () => pushRoute(context, BudgetPage(budgetPk: budget.budgetPk, dateForRange: now)),
          onLongPress: edit,
          child: Container(
            margin: livroSide.add(const EdgeInsetsDirectional.only(bottom: 16)),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, border: Border.all(color: getColor(context, "textLight").withOpacity(0.55))),
            child: Column(children: [
              _Heading(budget.name, end: TextFont(
                text: "ps-livro-of".tr(namedArgs: {"spent": convertToMoney(all, spent), "amount": convertToMoney(all, amount)}),
                fontSize: 14, textColor: spent > amount + 0.005 ? getColor(context, "expenseAmount") : getColor(context, "textLight"),
              )),
              LivroRule(ink: true),
              CapNote(budget: budget, spent: spent, range: range, color: getColor(context, "textLight")!),
              for (final c in rows.take(5).where((c) => c.total * sign > 0))
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(children: [
                    SizedBox(width: 104, child: TextFont(text: c.category.name, fontSize: 14, maxLines: 1)),
                    SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        height: 10,
                        color: getColor(context, "dividerColor"),
                        alignment: AlignmentDirectional.centerStart,
                        child: FractionallySizedBox(
                          widthFactor: limit(c) <= 0 ? 1 : (c.total * sign / limit(c)).clamp(0.0, 1.0).toDouble(),
                          heightFactor: 1,
                          child: ColoredBox(color: limit(c) + 0.005 < c.total * sign ? getColor(context, "expenseAmount") : Theme.of(context).colorScheme.primary),
                        ),
                      ),
                    ),
                    SizedBox(width: 10),
                    SizedBox(width: 84, child: TextFont(text: convertToMoney(all, c.total * sign), fontSize: 14, textAlign: TextAlign.end)),
                  ]),
                ),
            ]),
          ),
        );
      },
    );
  }
}

/// The last movements, each with what its account had after it.
class LivroMovements extends StatelessWidget {
  const LivroMovements({this.show = 1, this.onChanged, super.key});

  /// Called once the list for a newly chosen [show] is on screen.
  final VoidCallback? onChanged;

  /// 1 everything, 2 money out, 3 money in (the selector above the list).
  final int show;
  bool _shown(Transaction t) => show == 1 || (appStateSettings["homePageTransactionsListIncomeAndExpenseOnly"] == true ? t.income : t.amount > 0) == (show == 3);

  static const _scheduled = [TransactionSpecialType.upcoming, TransactionSpecialType.repetitive, TransactionSpecialType.subscription];

  Stream<List<(Transaction, TransactionCategory?)>> _rows({required bool paid}) {
    final t = database.transactions, c = database.categories;
    final q = database.select(t).join([leftOuterJoin(c, c.categoryPk.equalsExp(t.categoryFk))]);
    if (paid) {
      // no upper date: a balance only comes out right with everything newer than the row in the list
      q
        ..where(t.paid.equals(true))
        ..orderBy([OrderingTerm.desc(t.dateCreated), OrderingTerm.desc(t.transactionPk)])
        ..limit(show == 1 ? 12 : 300); // shortcut: a filtered list looks only through the newest 300, raise it if some rows go missing
    } else {
      final int days = appStateSettings["futureTransactionDaysHomePage"];
      q
        ..where(t.paid.equals(false) & t.skipPaid.equals(false) & t.type.isInValues(_scheduled) & t.dateCreated.isSmallerThanValue(psUntilPayday(DateTime.now().justDay(dayOffset: days + 1))))
        ..orderBy([OrderingTerm.desc(t.dateCreated)])
        ..limit(6);
    }
    return q.watch().map((rows) => [for (final r in rows) (r.readTable(t), r.readTableOrNull(c))]);
  }

  @override
  Widget build(BuildContext context) => _Streams(
        show: show,
        onChanged: onChanged,
        paid: _rows(paid: true),
        waiting: _rows(paid: false),
        wallets: database.watchAllWalletsWithDetails(),
        builder: (context, allPaid, allWaiting, wallets) {
          final all = Provider.of<AllWallets>(context);
          final after = balancesAfter({for (final w in wallets) w.wallet.walletPk: authorisedBalance(w.wallet.walletPk, w.totalSpent ?? 0)}, [for (final (t, _) in allPaid) t]);
          final waiting = allWaiting.where((r) => _shown(r.$1)).toList();
          final paid = [for (var i = 0; i < allPaid.length; i++) if (_shown(allPaid[i].$1)) (allPaid[i].$1, allPaid[i].$2, after[i])].take(12).toList();
          return Padding(
            padding: livroSide.add(const EdgeInsetsDirectional.only(bottom: 10)),
            child: Column(children: [
              _Heading("transactions".tr()),
              LivroRule(ink: true),
              for (final (t, c) in waiting) _row(context, all, t, c, null),
              for (var i = 0; i < paid.length; i++) _row(context, all, paid[i].$1, paid[i].$2, paid[i].$3, account: wallets.length > 1),
              if (paid.isEmpty && waiting.isEmpty)
                Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: TextFont(text: "no-transactions-found".tr(), fontSize: 14, textColor: getColor(context, "textLight"))),
            ]),
          );
        },
      );

  Widget _row(BuildContext context, AllWallets all, Transaction t, TransactionCategory? c, double? after, {bool account = false}) {
    final muted = getColor(context, "textLight"), currency = all.indexedByPk[t.walletFk]?.currency;
    final ink = after == null ? muted : t.income ? getColor(context, "incomeAmount") : psAmountColour(context, -1, getColor(context, "black"));
    return InkWell(
      onTap: () => pushRoute(context, AddTransactionPage(transaction: t, routesToPopAfterDelete: RoutesToPopAfterDelete.One)),
      child: Container(
        constraints: BoxConstraints(minHeight: 48),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "dividerColor")))),
        child: Row(children: [
          SizedBox(width: 30, child: TextFont(text: t.dateCreated.day.toString().padLeft(2, "0"), fontSize: 14, textColor: muted)),
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextFont(text: t.name.trim() != "" ? t.name : c?.name ?? "", fontSize: 15, maxLines: 1, textColor: after == null ? muted : null),
              if (account || after == null)
                TextFont(text: after == null ? "ps-livro-scheduled".tr() : all.indexedByPk[t.walletFk]?.name ?? "", fontSize: 12, maxLines: 1, textColor: muted),
            ]),
          ),
          SizedBox(width: 8),
          TextFont(text: (t.income ? "+" : "−") + convertToMoney(all, t.amount.abs(), currencyKey: currency), fontSize: 14, textColor: ink),
          SizedBox(width: 90, child: after == null ? null : TextFont(text: convertToMoney(all, after, currencyKey: currency), fontSize: 13, textAlign: TextAlign.end, textColor: psAmountColour(context, after, muted))),
        ]),
      ),
    );
  }
}

/// What each movement's account had right after it. [newestFirst] must start at the newest of all.
List<double> balancesAfter(Map<String, double> now, List<Transaction> newestFirst) {
  final left = {...now};
  return [
    for (final t in newestFirst)
      () {
        final b = left[t.walletFk] ?? 0;
        left[t.walletFk] = b - t.amount;
        return b;
      }(),
  ];
}

/// The streams are opened once, not on every redraw. When [show] changes, the old list stays until the new one is read.
class _Streams extends StatefulWidget {
  const _Streams({required this.show, this.onChanged, required this.paid, required this.waiting, required this.wallets, required this.builder});
  final int show;
  final VoidCallback? onChanged;
  final Stream<List<(Transaction, TransactionCategory?)>> paid, waiting;
  final Stream<List<WalletWithDetails>> wallets;
  final Widget Function(BuildContext, List<(Transaction, TransactionCategory?)>, List<(Transaction, TransactionCategory?)>, List<WalletWithDetails>) builder;
  @override
  State<_Streams> createState() => _StreamsState();
}

class _StreamsState extends State<_Streams> {
  late final waiting = widget.waiting, wallets = widget.wallets;
  late var paid = widget.paid;
  bool changed = false;
  Widget shown = SizedBox.shrink();

  @override
  void didUpdateWidget(_Streams old) {
    super.didUpdateWidget(old);
    if (old.show == widget.show) return;
    changed = true;
    if ((old.show == 1) != (widget.show == 1)) paid = widget.paid; // a filtered list reads further back
  }

  Widget _list(BuildContext context, AsyncSnapshot<List<(Transaction, TransactionCategory?)>> p, List<(Transaction, TransactionCategory?)> u, List<WalletWithDetails>? w) {
    if (!p.hasData || w == null || p.connectionState == ConnectionState.waiting) return shown;
    if (changed) {
      changed = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? widget.onChanged?.call() : null);
    }
    return shown = widget.builder(context, p.data!, u, w);
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: wallets,
        builder: (_, w) => StreamBuilder(
          stream: waiting,
          builder: (_, u) => StreamBuilder(
            stream: paid,
            builder: (context, p) => _list(context, p, u.data ?? [], w.data),
          ),
        ),
      );
}

/// A tab at the bottom: only its name, underlined when it's the one open.
class LivroTab extends StatelessWidget {
  const LivroTab({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final color = selected ? Theme.of(context).colorScheme.primary : getColor(context, "textLight");
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 56,
          child: Center(
            child: Container(
              padding: const EdgeInsets.only(bottom: 3),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(width: 2, color: selected ? color : Colors.transparent))),
              child: FittedBox(child: TextFont(text: label, fontSize: 14, fontWeight: selected ? FontWeight.bold : FontWeight.normal, textColor: color)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Brings the top of [context]'s widget to the top of the page, [gap] below its edge.
void scrollToTopOfPage(BuildContext? context, {double gap = 0}) {
  final box = context?.mounted == true ? context!.findRenderObject() : null;
  final position = box == null ? null : Scrollable.maybeOf(context!)?.position;
  if (position == null) return;
  final to = RenderAbstractViewport.of(box).getOffsetToReveal(box!, 0).offset - gap;
  position.animateTo(to.clamp(position.minScrollExtent, position.maxScrollExtent), duration: Duration(milliseconds: 300), curve: Curves.easeOutCubic);
}
