import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/pocketsafe/people.dart' show SharedBadge, psIsPersonDebt, psLoanLabel, psShowTotal;
import 'package:budget/pocketsafe/splitPage.dart';
import 'package:budget/pages/objectivePage.dart';
import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addObjectivePage.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/editObjectivesPage.dart';
import 'package:budget/pages/objectivesListPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/fab.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/listItem.dart';
import 'package:budget/widgets/noResults.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:budget/widgets/selectedTransactionsAppBar.dart';
import 'package:budget/widgets/fadeIn.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/transactionEntry/transactionEntry.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:budget/widgets/textInput.dart';

class CreditDebtTransactions extends StatefulWidget {
  const CreditDebtTransactions({required this.isCredit, super.key});
  final bool? isCredit;

  @override
  State<CreditDebtTransactions> createState() => CreditDebtTransactionsState();
}

class CreditDebtTransactionsState extends State<CreditDebtTransactions> {
  final String pageId = "CreditDebt";
  late bool? isCredit = widget.isCredit; // null: both sides
  String? searchValue;
  bool allSettled = false;
  final FocusNode _searchFocusNode = FocusNode();
  GlobalKey<PageFrameworkState> pageState = GlobalKey();

  void scrollToTop() {
    pageState.currentState?.scrollToTop();
  }

  @override
  void dispose() {
    _searchFocusNode.dispose();
    super.dispose();
  }

  /// One side of the account: what they owe me, or what I owe. A tap shows only that side, another shows both again.
  Widget side(BuildContext context, bool lent) {
    final all = Provider.of<AllWallets>(context);
    return Expanded(
      child: Semantics(
        button: true,
        selected: isCredit == lent,
        child: InkWell(
          onTap: () => setState(() => isCredit = isCredit == lent ? null : lent),
          child: AnimatedOpacity(
            duration: Duration(milliseconds: 200),
            opacity: isCredit == !lent ? 0.4 : 1,
            child: Padding(
              padding: EdgeInsetsDirectional.only(top: 8, bottom: 12, start: lent ? 0 : 12, end: lent ? 12 : 0),
              child: StreamBuilder<TotalWithCount?>(
                stream: database.watchTotalWithCountOfCreditDebt(allWallets: all, isCredit: lent, searchString: searchValue, selectedTab: null),
                builder: (context, a) => StreamBuilder<TotalWithCount?>(
                  stream: database.watchTotalWithCountOfCreditDebtLongTermLoansOffset(allWallets: all, isCredit: lent, searchString: searchValue, selectedTab: null),
                  builder: (context, b) {
                    // what I lent went out, so it is negative until it comes back
                    final total = ((a.data?.total ?? 0) + (b.data?.total ?? 0)) * (lent ? -1 : 1);
                    return Column(crossAxisAlignment: lent ? CrossAxisAlignment.start : CrossAxisAlignment.end, children: [
                      TextFont(text: (lent ? "ps-owed-to-me" : "ps-owed-by-me").tr(), fontSize: 15, textColor: getColor(context, "textLight")),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: TextFont(
                          text: convertToMoney(all, total.abs() < 0.005 ? 0 : total),
                          fontSize: 27,
                          fontWeight: FontWeight.bold,
                          textColor: total.abs() < 0.005 ? getColor(context, "black") : getColor(context, lent ? "incomeAmount" : "expenseAmount"),
                        ),
                      ),
                    ]);
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget count(BuildContext context, int n) => TextFont(text: "$n", fontSize: 14, textColor: getColor(context, "textLight"));

  Widget entries(List<Transaction> list) => SliverList.builder(
        itemCount: list.length,
        itemBuilder: (context, i) => TransactionEntry(
          key: ValueKey(list[i].transactionPk),
          openPage: AddTransactionPage(transaction: list[i], routesToPopAfterDelete: RoutesToPopAfterDelete.One),
          transaction: list[i],
          listID: pageId,
          transactionAfter: nullIfIndexOutOfRange(list, i + 1),
          transactionBefore: nullIfIndexOutOfRange(list, i - 1),
        ),
      );

  /// With my people, long loans, and what is paid back.
  List<Widget> sections(BuildContext context, List<Transaction> oneTime, List<Objective> loans) {
    final open = oneTime.where((t) => t.paid).toList(), settled = oneTime.where((t) => !t.paid).toList();
    bool withPerson(Objective o) => o.income || getIsDifferenceOnlyLoan(o) || psIsPersonDebt(o.objectivePk); // what I lent is always to someone
    final people = loans.where(withPerson).toList(), long = loans.where((o) => !withPerson(o)).toList();
    final shown = allSettled || searchValue != null ? settled : settled.take(5).toList();
    Widget box(Widget child) => SliverToBoxAdapter(child: child);
    return [
      if (open.isEmpty && people.isEmpty && long.isEmpty)
        box(Padding(padding: const EdgeInsets.only(top: 20), child: NoResults(message: (searchValue == null ? "ps-loans-none" : "no-transactions-found").tr()))),
      if (open.isNotEmpty || people.isNotEmpty) ...[
        box(LivroHeading("ps-people".tr(), end: count(context, open.length + people.length))),
        SliverList.list(children: [for (final o in people) LivroLoan(objective: o, key: ValueKey(o.objectivePk))]),
        entries(open),
      ],
      if (long.isNotEmpty) ...[
        box(LivroHeading("long-term".tr(), end: count(context, long.length))),
        SliverList.list(children: [for (final o in long) LivroLoan(objective: o, key: ValueKey(o.objectivePk))]),
      ],
      if (settled.isNotEmpty) ...[
        box(LivroHeading("ps-loans-settled".tr(), end: count(context, settled.length))),
        entries(shown),
        if (shown.length < settled.length)
          box(LivroRow(title: "ps-loans-settled-all".tr(namedArgs: {"n": "${settled.length}"}), titleColour: Theme.of(context).colorScheme.primary, onTap: () => setState(() => allSettled = true))),
      ],
      box(SizedBox(height: 90)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final ink = getColor(context, "black");
    final type = isCredit == false ? TransactionSpecialType.debt : TransactionSpecialType.credit;
    return WillPopScope(
      onWillPop: () async {
        if ((globalSelectedID.value[pageId] ?? []).length > 0) {
          globalSelectedID.value[pageId] = [];
          globalSelectedID.notifyListeners();
          return false;
        } else {
          return true;
        }
      },
      child: StreamBuilder<List<Objective>>(
        stream: database.watchAllObjectives(objectiveType: ObjectiveType.loan, searchFor: searchValue),
        builder: (context, loans) => StreamBuilder<List<Transaction>>(
          stream: database.watchAllCreditDebtTransactions(isCredit, searchValue),
          builder: (context, oneTime) => PageFramework(
            key: pageState,
            resizeToAvoidBottomInset: true,
            horizontalPaddingConstrained: true,
            listID: pageId,
            title: isCredit == true ? "lent".tr() : isCredit == false ? "ps-debts-title".tr() : "loans".tr(),
            dragDownToDismiss: true,
            actions: [
              // PocketSafe: split an expense with friends; shares land in their loans here
              IconButton(tooltip: "ps-split-new-entry".tr(), icon: Icon(Icons.call_split_rounded), onPressed: () => pushRoute(context, SplitEntryPage())),
              if (loans.data?.isNotEmpty == true)
                IconButton(
                  tooltip: "edit".tr(),
                  icon: Icon(appStateSettings["outlinedIcons"] ? Icons.edit_outlined : Icons.edit_rounded),
                  onPressed: () => pushRoute(context, EditObjectivesPage(objectiveType: ObjectiveType.loan)),
                ),
              IconButton(
                tooltip: "search-loans-placeholder".tr(),
                icon: Icon(searchValue == null ? Icons.search_rounded : Icons.search_off_rounded),
                onPressed: () {
                  setState(() => searchValue = searchValue == null ? "" : null);
                  if (searchValue != null) WidgetsBinding.instance.addPostFrameCallback((_) => _searchFocusNode.requestFocus());
                },
              ),
            ],
            floatingActionButton: AnimateFABDelayed(
              fab: AddFAB(
                tooltip: isCredit == false ? "add-debt".tr() : "add-credit".tr(),
                onTap: () => openBottomSheet(context, AddLoanPopup(selectedTransactionType: type)),
              ),
            ),
            selectedTransactionsAppBar: SelectedTransactionsAppBar(pageID: pageId, enableSettleAllButton: true),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: livroSide,
                  child: Column(children: [
                    if (searchValue != null)
                      TextInput(
                        labelText: "search-loans-placeholder".tr(),
                        icon: Icons.search_rounded,
                        focusNode: _searchFocusNode,
                        padding: const EdgeInsetsDirectional.only(bottom: 8),
                        onChanged: (value) => setState(() => searchValue = value),
                        autoFocus: false,
                      ),
                    IntrinsicHeight(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [side(context, true), Container(width: 1, color: ink), side(context, false)]),
                    ),
                    LivroRule(ink: true),
                    SizedBox(height: 2),
                    LivroRule(ink: true),
                  ]),
                ),
              ),
              if (loans.hasData && oneTime.hasData)
                ...sections(context, oneTime.data!, [
                  for (final o in loans.data!)
                    if (!o.archived && (getIsDifferenceOnlyLoan(o) ? appStateSettings["longTermLoansDifferenceFeature"] != false : isCredit == null || o.income == isCredit)) o
                ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// A loan that is paid bit by bit: what's left (or paid) of it, a bar, and when it ends.
class LivroLoan extends StatelessWidget {
  const LivroLoan({super.key, required this.objective});
  final Objective objective;
  @override
  Widget build(BuildContext context) => WatchTotalAndAmountOfObjective(
        objective: objective,
        builder: (amount, total, part) {
          final muted = getColor(context, "textLight"), running = getIsDifferenceOnlyLoan(objective);
          // a running account may lean either way; the others say it themselves
          final lent = running ? getDifferenceOfLoan(objective, total, amount) < 0 : objective.income;
          final done = part >= 1;
          final showTotal = running ? appStateSettings["showTotalSpentForObjective"] == true : psShowTotal(objective);
          final colour = getColor(context, done ? "black" : lent ? "incomeAmount" : "expenseAmount");
          final status = getObjectiveStatus(context, objective, total, part, amount);
          return InkWell(
            onTap: () => pushRoute(context, ObjectivePage(objectivePk: objective.objectivePk)),
            onLongPress: () => pushRoute(context, AddObjectivePage(routesToPopAfterDelete: RoutesToPopAfterDelete.One, objective: objective)),
            child: Container(
              margin: livroSide,
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "dividerColor")))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: TextFont(text: objective.name, fontSize: 16, maxLines: 2)),
                  SharedBadge(type: "loan", pk: objective.objectivePk, size: 22),
                  SizedBox(width: 10),
                  TextFont(
                    text: getObjectiveAmountSpentLabel(context: context, objective: objective, showTotalSpent: showTotal, objectiveAmount: amount, totalAmount: total),
                    fontSize: 15, textColor: colour,
                  ),
                  if (!running)
                    TextFont(text: objectiveRemainingAmountText(showTotalSpent: showTotal, objectiveAmount: amount, totalAmount: total, context: context), fontSize: 13, textColor: muted),
                ]),
                if (running)
                  TextFont(text: (done ? "settled" : lent ? "to-collect" : "to-pay").tr().capitalizeFirst, fontSize: 13, textColor: muted)
                else ...[
                  SizedBox(height: 8),
                  LivroBar(part: part),
                  SizedBox(height: 5),
                  Row(children: [
                    TextFont(text: "ps-loan-paid".tr(namedArgs: {"percent": convertToPercent(part * 100)}), fontSize: 13, textColor: muted),
                    SizedBox(width: 12),
                    Expanded(child: TextFont(text: status != "" ? status : psLoanLabel(objective), fontSize: 13, textColor: muted, textAlign: TextAlign.end, maxLines: 2)),
                  ]),
                ],
              ]),
            ),
          );
        },
      );
}

class AddLoanPopup extends StatelessWidget {
  const AddLoanPopup({required this.selectedTransactionType, super.key});
  final TransactionSpecialType selectedTransactionType;

  @override
  Widget build(BuildContext context) {
    return PopupFramework(
      // PocketSafe: from the Debts page it adds a debt
      title: selectedTransactionType == TransactionSpecialType.debt ? "ps-add-debt".tr() : "add-loan".tr(),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: OutlinedButtonStacked(
                  alignStart: true,
                  alignBeside: true,
                  padding: EdgeInsetsDirectional.symmetric(
                      horizontal: 20, vertical: 20),
                  text: (selectedTransactionType == TransactionSpecialType.debt ? "ps-long-term-debt" : "long-term-loan").tr(),
                  iconData: appStateSettings["outlinedIcons"]
                      ? Icons.av_timer_outlined
                      : Icons.av_timer_rounded,
                  onTap: () {
                    popRoute(context);
                    pushRoute(
                      context,
                      AddObjectivePage(
                        routesToPopAfterDelete: RoutesToPopAfterDelete.None,
                        objectiveType: ObjectiveType.loan,
                        selectedIncome: selectedTransactionType ==
                            TransactionSpecialType.credit,
                      ),
                    );
                  },
                  afterWidget: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListItem(
                        "long-term-loan-description-1".tr(),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 13),
          Row(
            children: [
              Expanded(
                child: OutlinedButtonStacked(
                  alignStart: true,
                  alignBeside: true,
                  padding: EdgeInsetsDirectional.symmetric(
                      horizontal: 20, vertical: 20),
                  text: (selectedTransactionType == TransactionSpecialType.debt ? "ps-one-time-debt" : "one-time-loan").tr(),
                  iconData: appStateSettings["outlinedIcons"]
                      ? Icons.event_available_outlined
                      : Icons.event_available_rounded,
                  onTap: () {
                    popRoute(context);
                    pushRoute(
                      context,
                      AddTransactionPage(
                        routesToPopAfterDelete: RoutesToPopAfterDelete.None,
                        selectedType: selectedTransactionType,
                      ),
                    );
                  },
                  afterWidget: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListItem(
                        "one-time-loan-description-1".tr(),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
