// Scheduled ("what stays after each payment, up to payday") and Subscriptions ("the next one first").
import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addBudgetPage.dart' show nameRecurrence, namesRecurrence;
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/subscriptionsPage.dart';
import 'package:budget/pocketsafe/analysisPages.dart' show psMoney;
import 'package:budget/pocketsafe/holds.dart';
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/pocketsafe/negativeRed.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/struct/upcomingTransactionsFunctions.dart' show otherSideOfRepeat;
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/openPopup.dart' show RoutesToPopAfterDelete;
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/transactionEntry/transactionEntry.dart' show globalSelectedID;
import 'package:budget/widgets/transactionEntry/transactionEntryTypeButton.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:provider/provider.dart';

double _inMain(AllWallets all, Transaction t) => t.amount * amountRatioToPrimaryCurrency(all, all.indexedByPk[t.walletFk]?.currency);

/// What is in the accounts after each payment, in the order given.
List<double> leftAfter(double now, List<double> amounts) {
  var left = now;
  return [for (final a in amounts) left += a];
}

/// "todos os meses", "a cada 3 semanas"… empty when it happens once.
String recurrenceText(Transaction t) {
  if (t.type != TransactionSpecialType.repetitive && t.type != TransactionSpecialType.subscription) return "";
  final name = (t.periodLength == 1 ? nameRecurrence : namesRecurrence)[t.reoccurrence];
  return name == null ? "" : "ps-sched-every".tr(namedArgs: {"n": "${t.periodLength ?? 1} ${name.toString().toLowerCase().tr().toLowerCase()}"});
}

/// "hoje", "daqui a 3 dias", "há 2 dias por pagar".
String dueText(Transaction t) => dueOn(t.dateCreated);

String dueOn(DateTime day) {
  final days = day.justDay().difference(DateTime.now().justDay()).inHours / 24;
  final n = days.round();
  if (n == 0) return "today".tr().toLowerCase();
  return "ps-sched-${n < 0 ? "late" : "in"}${n.abs() == 1 ? "-1" : ""}".tr(namedArgs: {"n": "${n.abs()}"});
}

/// The money in every account together, in the main currency (what Home shows as the total).
class WatchMoneyNow extends StatefulWidget {
  const WatchMoneyNow({super.key, required this.builder});
  final Widget Function(BuildContext, double) builder;
  @override
  State<WatchMoneyNow> createState() => _WatchMoneyNowState();
}

class _WatchMoneyNowState extends State<WatchMoneyNow> {
  late final wallets = database.watchAllWalletsWithDetails();
  @override
  Widget build(BuildContext context) {
    final all = Provider.of<AllWallets>(context);
    return StreamBuilder<List<WalletWithDetails>>(
      stream: wallets,
      builder: (context, s) => widget.builder(context,
          (s.data ?? []).fold(0.0, (double t, w) => t + authorisedBalance(w.wallet.walletPk, w.totalSpent ?? 0) * amountRatioToPrimaryCurrency(all, w.wallet.currency))),
    );
  }
}

/// One scheduled payment: the day, its button (pay, skip…), the name, the amount and [last] (what stays, for instance).
class ScheduledRow extends StatelessWidget {
  const ScheduledRow({super.key, required this.transaction, required this.listID, required this.sub, this.last, this.lastColour});
  final Transaction transaction;
  final String listID, sub;
  final String? last;
  final Color? lastColour;

  @override
  Widget build(BuildContext context) {
    final t = transaction, muted = getColor(context, "textLight"), all = Provider.of<AllWallets>(context);
    void select() {
      final list = globalSelectedID.value[listID] ??= [];
      list.contains(t.transactionPk) ? list.remove(t.transactionPk) : list.add(t.transactionPk);
      globalSelectedID.notifyListeners();
    }

    final late = t.dateCreated.justDay().isBefore(DateTime.now().justDay());
    return ValueListenableBuilder(
      valueListenable: globalSelectedID,
      builder: (context, ids, _) {
        final chosen = ids[listID]?.contains(t.transactionPk) == true;
        return Semantics(
          selected: chosen,
          child: Material(
            color: chosen ? getColor(context, "lightDarkAccent") : Colors.transparent,
            child: InkWell(
              onTap: () => ids[listID]?.isNotEmpty == true ? select() : pushRoute(context, AddTransactionPage(transaction: t, routesToPopAfterDelete: RoutesToPopAfterDelete.One)),
              onLongPress: () {
                HapticFeedback.heavyImpact();
                select();
              },
              child: Container(
                margin: livroSide,
                constraints: const BoxConstraints(minHeight: 56),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "dividerColor")))),
                child: Row(children: [
                  SizedBox(
                    width: 28,
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      TextFont(text: "${t.dateCreated.day}".padLeft(2, "0"), fontSize: 15, textColor: late ? getColor(context, "expenseAmount") : null),
                      TextFont(text: DateFormat.MMM(context.locale.toString()).format(t.dateCreated).replaceAll(".", ""), fontSize: 11, textColor: muted, maxLines: 1),
                    ]),
                  ),
                  TransactionEntryActionButton(transaction: t, iconColor: Theme.of(context).colorScheme.primary, allowOpenIntoObjectiveLoanPage: false, padding: const EdgeInsetsDirectional.only(start: 4, end: 8)),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (t.name.trim() != "")
                          TextFont(text: t.name, fontSize: 15, maxLines: 2)
                        else
                          StreamBuilder<TransactionCategory>(stream: database.getCategory(t.categoryFk).$1, builder: (_, s) => TextFont(text: s.data?.name ?? "", fontSize: 15, maxLines: 2)),
                        TextFont(text: sub, fontSize: 12, maxLines: 3, textColor: late ? getColor(context, "expenseAmount") : muted),
                        if (t.categoryFk == "0") _OtherSide(t),
                      ]),
                    ),
                  ),
                  SizedBox(width: 8),
                  TextFont(
                    text: (t.income ? "+" : "−") + convertToMoney(all, t.amount.abs(), currencyKey: all.indexedByPk[t.walletFk]?.currency),
                    fontSize: 14,
                    textColor: t.income ? getColor(context, "incomeAmount") : psAmountColour(context, -1, getColor(context, "black")),
                  ),
                  if (last != null) SizedBox(width: 82, child: TextFont(text: last!, fontSize: 13, maxLines: 2, textAlign: TextAlign.end, textColor: lastColour ?? muted)),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// "Bank already confirmed its side": what a repeating transfer still waits for.
class _OtherSide extends StatelessWidget {
  const _OtherSide(this.transaction);
  final Transaction transaction;
  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: otherSideOfRepeat(transaction),
        builder: (context, s) {
          final wallet = s.data?.paid == true ? Provider.of<AllWallets>(context).indexedByPk[s.data!.walletFk] : null;
          if (wallet == null) return SizedBox.shrink();
          return TextFont(text: "ps-transfer-half".tr(namedArgs: {"there": wallet.name}), fontSize: 12, maxLines: 3, textColor: getColor(context, "textLight"));
        },
      );
}

/// What the payments cost a month and a year, whatever their rhythm.
class _MonthAndYear extends StatelessWidget {
  _MonthAndYear(List<Transaction> all) : list = [for (final t in all) if (t.categoryFk != "0") t]; // moving money between accounts costs nothing
  final List<Transaction> list;
  @override
  Widget build(BuildContext context) {
    final all = Provider.of<AllWallets>(context);
    (String, String, Color?) side(String key, SelectedSubscriptionsType type) => (key.tr(), convertToMoney(all, getTotalSubscriptions(all, type, list).abs()), null);
    return LivroTwo(side("ps-sched-month", SelectedSubscriptionsType.monthly), side("ps-sched-year", SelectedSubscriptionsType.yearly));
  }
}

class ScheduledBody extends StatefulWidget {
  const ScheduledBody({super.key, required this.overdue, required this.onOverdue, required this.search, required this.listID});

  /// null everything, false still to come, true overdue
  final bool? overdue;
  final void Function(bool?) onOverdue;
  final String? search;
  final String listID;
  @override
  State<ScheduledBody> createState() => _ScheduledBodyState();
}

class _ScheduledBodyState extends State<ScheduledBody> {
  late final every = database.watchAllOverdueUpcomingTransactions(null);
  late Stream<List<Transaction>> shown = _open();
  Stream<List<Transaction>> _open() => database.watchAllOverdueUpcomingTransactions(widget.overdue, searchString: widget.search);

  @override
  void didUpdateWidget(ScheduledBody old) {
    super.didUpdateWidget(old);
    if (old.overdue != widget.overdue || old.search != widget.search) shown = _open();
  }

  @override
  Widget build(BuildContext context) {
    final all = Provider.of<AllWallets>(context), muted = getColor(context, "textLight"), payday = (appStateSettings["psPayday"] ?? 0) > 0;
    // the day after the last one counted is payday itself
    final end = psUpcomingEnd().add(Duration(milliseconds: payday ? 1 : 0));
    final until = "ps-sched-until${payday ? "" : "-end"}".tr(namedArgs: {"day": DateFormat.MMMMd(context.locale.toString()).format(end)});
    return WatchMoneyNow(
      builder: (context, now) => StreamBuilder<List<Transaction>>(
        stream: every,
        builder: (context, e) => StreamBuilder<List<Transaction>>(
          stream: shown,
          builder: (context, s) {
            final list = e.data ?? [], rows = s.data ?? [];
            // each row shows what stays counting every payment before it, also those a filter or search hides
            final after = leftAfter(now, [for (final t in list) _inMain(all, t)]);
            final left = {for (var i = 0; i < list.length; i++) list[i].transactionPk: after[i]};
            final total = rows.fold(0.0, (double t, r) => t + _inMain(all, r));
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              LivroBig(
                convertToMoney(all, total.abs(), finalNumber: total.abs()),
                sub: "${(total > 0 ? "ps-sched-get" : "ps-sched-pay").tr()}, $until",
                colour: total > 0 ? getColor(context, "incomeAmount") : null,
                onLongPress: () => copyToClipboard(convertToMoney(all, total.abs(), finalNumber: total)),
              ),
              LivroTags(
                ["all".tr(), "upcoming".tr(), "overdue".tr()],
                selected: {widget.overdue == null ? 0 : widget.overdue! ? 2 : 1},
                onTap: (i) => widget.onOverdue(i == 0 ? null : i == 2),
              ),
              if (s.hasData && rows.isEmpty) LivroNote("no-transactions-found".tr()),
              if (rows.isNotEmpty) ...[
                Container(
                  margin: livroSide,
                  padding: const EdgeInsets.only(top: 12, bottom: 6),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "black")))),
                  child: Row(children: [
                    Expanded(child: TextFont(text: "ps-sched-have".tr(namedArgs: {"amount": convertToMoney(all, now)}), fontSize: 13, textColor: muted, maxLines: 2)),
                    TextFont(text: "amount".tr().toLowerCase(), fontSize: 13, textColor: muted),
                    SizedBox(width: 82, child: TextFont(text: "ps-sched-stays".tr(), fontSize: 13, textColor: muted, textAlign: TextAlign.end)),
                  ]),
                ),
                for (final t in rows)
                  ScheduledRow(
                    key: ValueKey(t.transactionPk),
                    transaction: t,
                    listID: widget.listID,
                    sub: [dueText(t), if (recurrenceText(t) != "") recurrenceText(t)].join(", "),
                    last: left[t.transactionPk] == null ? "" : convertToMoney(all, left[t.transactionPk]!),
                    lastColour: psAmountColour(context, left[t.transactionPk] ?? 0, muted),
                  ),
                LivroTotal("ps-sched-end".tr(), convertToMoney(all, after.lastOrNull ?? now), colour: psAmountColour(context, after.lastOrNull ?? now, Theme.of(context).colorScheme.primary)),
                SizedBox(height: 14),
                LivroNote("ps-sched-rhythm".tr()),
                _MonthAndYear(rows),
              ],
            ]);
          },
        ),
      ),
    );
  }
}

class SubscriptionsBody extends StatefulWidget {
  const SubscriptionsBody({super.key, required this.listID});
  final String listID;
  @override
  State<SubscriptionsBody> createState() => _SubscriptionsBodyState();
}

class _SubscriptionsBodyState extends State<SubscriptionsBody> {
  late final list = database.getAllSubscriptions().$1;
  @override
  Widget build(BuildContext context) {
    final all = Provider.of<AllWallets>(context), l = context.locale.toString();
    return StreamBuilder<List<Transaction>>(
      stream: list,
      builder: (context, s) {
        final rows = s.data ?? [];
        Widget row(Transaction t) {
          final month = convertToMoney(all, getTotalSubscriptions(all, SelectedSubscriptionsType.monthly, [t]).abs());
          final each = t.reoccurrence == null || t.reoccurrence == BudgetReoccurence.monthly && t.periodLength == 1 ? "" : "ps-sched-a-month".tr(namedArgs: {"amount": month});
          return ScheduledRow(key: ValueKey(t.transactionPk), transaction: t, listID: widget.listID, sub: [dueText(t), recurrenceText(t), each].where((x) => x != "").join(", "));
        }

        Widget sum(Iterable<Transaction> of) =>
            TextFont(text: convertToMoney(all, of.fold(0.0, (double t, r) => t + _inMain(all, r))), fontSize: 14, textColor: getColor(context, "textLight"));
        final months = <DateTime, List<Transaction>>{};
        for (final t in rows.skip(1)) (months[DateTime(t.dateCreated.year, t.dateCreated.month)] ??= []).add(t);
        return Column(children: [
          _MonthAndYear(rows),
          if (s.hasData && rows.isEmpty) LivroNote("no-subscription-transactions".tr()),
          if (rows.isNotEmpty) ...[LivroHeading("ps-sched-next".tr()), row(rows.first)],
          for (final m in months.entries) ...[
            LivroHeading(DateFormat(m.key.year == DateTime.now().year ? "MMMM" : "MMMM y", l).format(m.key).capitalizeFirst, end: sum(m.value)),
            for (final t in m.value) row(t),
          ],
          if (rows.isNotEmpty) LivroTotal("total".tr().capitalizeFirst, convertToMoney(all, getTotalSubscriptions(all, SelectedSubscriptionsType.total, rows).abs())),
        ]);
      },
    );
  }
}
