import 'package:budget/pocketsafe/accountPages.dart';
import 'package:budget/pocketsafe/budgetPages.dart' show periodName;
import 'package:budget/pocketsafe/holds.dart' show HoldsSummary;
import 'package:budget/pocketsafe/livro.dart' show livroSide;
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addBudgetPage.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/addWalletPage.dart';
import 'package:budget/pages/creditDebtTransactionsPage.dart';
import 'package:budget/pages/homePage/homePageLineGraph.dart';
import 'package:budget/pages/homePage/homePageNetWorth.dart';
import 'package:budget/pages/pastBudgetsPage.dart';
import 'package:budget/pages/transactionFilters.dart';
import 'package:budget/pages/transactionsSearchPage.dart';
import 'package:budget/pages/upcomingOverdueTransactionsPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/struct/spendingSummaryHelper.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/budgetHistoryLineGraph.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/countNumber.dart';
import 'package:budget/widgets/dropdownSelect.dart';
import 'package:budget/widgets/editRowEntry.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/iconButtonScaled.dart';
import 'package:budget/widgets/incomeExpenseTabSelector.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/navigationSidebar.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openContainerNavigation.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/periodCyclePicker.dart';
import 'package:budget/widgets/scrollbarWrap.dart';
import 'package:budget/widgets/selectedTransactionsAppBar.dart';
import 'package:budget/widgets/categoryEntry.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/pieChart.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/transactionEntries.dart';
import 'package:budget/widgets/transactionEntry/incomeAmountArrow.dart';
import 'package:budget/widgets/transactionEntry/transactionEntry.dart';
import 'package:budget/widgets/transactionsAmountBox.dart';
import 'package:budget/widgets/util/sliverPinnedOverlapInjector.dart';
import 'package:budget/widgets/util/widgetSize.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:budget/colors.dart';
import 'package:budget/widgets/viewAllTransactionsButton.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:provider/provider.dart';
import 'package:budget/widgets/fab.dart';
import 'package:budget/widgets/fadeIn.dart';
import 'package:async/async.dart' show StreamZip;
import 'package:sliver_tools/sliver_tools.dart';
import 'package:budget/widgets/util/fullPageDoubleColumnLayout.dart';
import 'package:budget/widgets/util/contextMenu.dart';

// Also known as the all spending page

DateTimeRange? createSafeDateTimeRange({DateTime? start, DateTime? end}) {
  if (start == null || end == null) {
    return null;
  } else if (start.isAfter(end)) {
    return DateTimeRange(start: end, end: start);
  } else if (start.isBefore(end)) {
    return DateTimeRange(start: start, end: end);
  } else if (start.isAtSameMomentAs(end) || start == end) {
    return DateTimeRange(start: start, end: start);
  }
  return null;
}

DateTimeRange? getDateTimeRangeForPassedSearchFilters(
    {required String cycleSettingsExtension,
    DateTimeRange? selectedDateTimeRange}) {
  if (selectedDateTimeRange != null) return selectedDateTimeRange;
  if (getStartDateOfSelectedCustomPeriod(cycleSettingsExtension) == null)
    return null;
  return createSafeDateTimeRange(
    start: getStartDateOfSelectedCustomPeriod(cycleSettingsExtension) ??
        DateTime.now().justDay(),
    end: getEndDateOfSelectedCustomPeriod(cycleSettingsExtension) ??
        DateTime.now().justDay(yearOffset: 100),
  );
}

class WatchedWalletDetailsPage extends StatelessWidget {
  const WatchedWalletDetailsPage({required this.walletPk, super.key});
  final String walletPk;
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<TransactionWallet>(
      stream: database.getWallet(walletPk),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          Color? accentColor = HexColor(snapshot.data?.colour);
          return CustomColorTheme(
            accentColor: snapshot.data?.colour == null ? null : accentColor,
            child: WalletDetailsPage(
              wallet: snapshot.data,
            ),
          );
        }
        return SizedBox.shrink();
      },
    );
  }
}

bool categoryIsSelectedOnAllSpending = false;

class WalletDetailsPage extends StatefulWidget {
  final TransactionWallet? wallet;
  final SearchFilters? initialSearchFilters;
  const WalletDetailsPage(
      {required this.wallet, this.initialSearchFilters, Key? key})
      : super(key: key);

  @override
  State<WalletDetailsPage> createState() => WalletDetailsPageState();
}

class WalletDetailsPageState extends State<WalletDetailsPage>
    with SingleTickerProviderStateMixin {
  late String listID = widget.wallet == null
      ? "All Spending Summary"
      : widget.wallet!.walletPk.toString() + " Wallet Summary";
  GlobalKey<PageFrameworkState> pageState = GlobalKey();
  SearchFilters? searchFilters;
  late ScrollController _scrollController = ScrollController();
  late TabController _tabController = TabController(
    length: widget.wallet == null ? 2 : 1,
    vsync: this,
    initialIndex: widget.wallet == null
        ? (appStateSettings["allSpendingLastPage"] == 1 ? 1 : 0)
        : 0,
  );

  DateTimeRange? selectedDateTimeRange;
  int? selectedDateTimeRangeIndex;
  bool moneyOfPeriod = false; // All spending: "All the money" follows the chosen period instead of all time

  bool appStateSettingsNetAllSpendingTotal =
      appStateSettings["netAllSpendingTotal"] == true;

  void scrollToTop() {
    pageState.currentState?.scrollToTop();
  }

  @override
  void initState() {
    _tabController.addListener(onTabController);
    searchFilters = SearchFilters();
    if (widget.initialSearchFilters != null) {
      searchFilters = widget.initialSearchFilters;
      selectedDateTimeRange = widget.initialSearchFilters?.dateTimeRange;
    } else if (widget.wallet == null) {
      searchFilters?.loadFilterString(
        appStateSettings["allSpendingSetFiltersString"],
        skipDateTimeRange: true,
        skipSearchQuery: true,
      );
    }
    super.initState();
    // opens on the month; a period chosen by the owner stays as it is
    if (widget.initialSearchFilters == null && getStartDateOfSelectedCustomPeriod("") == null) _setPeriod(0);
  }

  void _setPeriod(int? index) {
    selectedDateTimeRangeIndex = index;
    selectedDateTimeRange = index == null
        ? null
        : getCycleDateTimeRange("", currentDate: getCycleDatePastToDetermineBudgetDate("", index));
  }

  void onTabController() {
    setState(() {});
    updateSettings(
      "allSpendingLastPage",
      _tabController.index == 1 ? 1 : 0,
      updateGlobalState: false,
    );
  }

  @override
  void dispose() {
    _tabController.removeListener(onTabController);
    _tabController.dispose();
    // PageFramework takes care of the dispose lifecycle
    // _scrollController.dispose();
    super.dispose();
  }

  void selectAllSpendingPeriod({bool onlyShowCycleOption = false}) async {
    await openBottomSheet(
      context,
      PopupFramework(
        title: "select-period".tr(),
        child: WalletPickerPeriodCycle(
          allWalletsSettingKey: null,
          cycleSettingsExtension: "",
          homePageWidgetDisplay: null,
          onlyShowCycleOption: onlyShowCycleOption,
        ),
      ),
    );
    setState(() => _setPeriod(null));
    homePageStateKey.currentState?.refreshState();
  }

  void selectAllSpendingFilters() async {
    if (widget.wallet == null && searchFilters != null) {
      await openBottomSheet(
        context,
        PopupFramework(
          title: "filters".tr(),
          hasPadding: false,
          child: TransactionFiltersSelection(
            setSearchFilters: setSearchFilters,
            searchFilters: searchFilters!,
            clearSearchFilters: clearSearchFilters,
          ),
        ),
      );
      Future.delayed(Duration(milliseconds: 250), () {
        updateSettings(
          "allSpendingSetFiltersString",
          searchFilters?.getFilterString(),
          updateGlobalState: false,
        );
        setState(() {});
      });
      setState(() {});
      homePageStateKey.currentState?.refreshState();
    }
  }

  void clearSearchFilters() {
    searchFilters?.clearSearchFilters();
    updateSettings("allSpendingSetFiltersString", null,
        updateGlobalState: false);
    setState(() {});
  }

  void setSearchFilters(SearchFilters searchFilters) {
    this.searchFilters = searchFilters;
  }

  @override
  Widget build(BuildContext context) {
    // Make the information displayed follow the date range of search filters
    // Force set date time range in case its set back to null we want to override its original value
    searchFilters = searchFilters?.copyWith(
      dateTimeRange: getDateTimeRangeForPassedSearchFilters(
          cycleSettingsExtension: "",
          selectedDateTimeRange: selectedDateTimeRange),
      forceSetDateTimeRange: true,
    );

    List<String>? walletPks =
        widget.wallet == null ? null : [widget.wallet?.walletPk ?? ""];

    final account = widget.wallet, all = Provider.of<AllWallets>(context), l = context.locale.toString();
    final wide = enableDoubleColumn(context) && account == null;
    final good = getColor(context, "incomeAmount"), bad = getColor(context, "expenseAmount"), ink = getColor(context, "black");
    final side = getHorizontalPaddingConstrained(context, enabled: !wide);
    Widget box(Widget child) => Padding(padding: EdgeInsets.symmetric(horizontal: side), child: child);

    final range = getDateTimeRangeForPassedSearchFilters(cycleSettingsExtension: "", selectedDateTimeRange: selectedDateTimeRange);
    SearchFilters within(DateTimeRange? r) => (searchFilters ?? SearchFilters()).copyWith(dateTimeRange: r, forceSetDateTimeRange: true, walletPks: walletPks);

    // ---- the period: ‹ December ›, a tap on it for any other
    final thisCycle = getCycleDateTimeRange("");
    final index = selectedDateTimeRangeIndex ?? (range == thisCycle ? 0 : null);
    final previous = index != null
        ? getCycleDateTimeRange("", currentDate: getCycleDatePastToDetermineBudgetDate("", index + 1))
        : range == null || range.duration.inDays > 3700
            ? null
            : DateTimeRange(start: range.start.subtract(range.duration + Duration(days: 1)), end: range.start.subtract(Duration(days: 1)));
    final periodText = selectedDateTimeRange != null ? periodName(selectedDateTimeRange!, l) : index == 0 ? periodName(thisCycle, l) : getLabelOfSelectedCustomPeriod("");
    final period = LivroMonth(
      periodText,
      onBack: () => setState(() => _setPeriod(index == null ? 0 : index + 1)),
      onNext: index == null || index == 0 ? null : () => setState(() => _setPeriod(index - 1)),
      onTap: () => selectAllSpendingPeriod(),
    );

    final cycle = getCustomCycleTempBudget("");
    final historyHeader = Row(children: [
      Expanded(
        child: LivroTags(
          ["${cycle.periodLength} ${(cycle.periodLength == 1 ? nameRecurrence : namesRecurrence)[cycle.reoccurrence].toString().toLowerCase().tr().toLowerCase()}"],
          selected: const {},
          onTap: (_) => selectAllSpendingPeriod(onlyShowCycleOption: true),
        ),
      ),
      Flexible(
        child: LivroTags(["per-period".tr(), "cumulative".tr()], selected: {appStateSettingsNetAllSpendingTotal ? 1 : 0}, onTap: (i) {
          updateSettings("netAllSpendingTotal", i == 1, updateGlobalState: false);
          setState(() => appStateSettingsNetAllSpendingTotal = i == 1);
        }),
      ),
    ]);

    final historyTabPage = <Widget>[
      AllSpendingPastSpendingGraph(
        appStateSettingsNetAllSpendingTotal: appStateSettingsNetAllSpendingTotal,
        searchFilters: searchFilters,
        onEntryTapped: (DateTimeRange tappedRange, int tappedRangeIndex) {
          // on a wide screen a second tap clears it
          setState(() => _setPeriod(wide && tappedRange == selectedDateTimeRange ? null : tappedRangeIndex));
          Future.delayed(Duration(milliseconds: 100), () => _tabController.animateTo(0));
        },
        selectedDateTimeRange: selectedDateTimeRange,
      )
    ];

    final filterChips = searchFilters != null && account == null
        ? box(AppliedFilterChips(
            padding: EdgeInsetsDirectional.only(top: 10),
            searchFilters: searchFilters!,
            openFiltersSelection: selectAllSpendingFilters,
            clearSearchFilters: clearSearchFilters,
          ))
        : SizedBox.shrink();

    // ---- streams and the pages behind them, for a period (null: all time)
    Stream<TotalWithCount?> total(bool? income, DateTimeRange? r, {bool onlyIncomeAndExpense = false, SearchFilters? filters}) => database.watchTotalWithCountOfWallet(
          isIncome: income,
          allWallets: all,
          followCustomPeriodCycle: false,
          cycleSettingsExtension: "",
          searchFilters: filters ?? within(r),
          forcedDateTimeRange: r,
          onlyIncomeAndExpense: onlyIncomeAndExpense,
        );
    Widget search(DateTimeRange? r, {List<ExpenseIncome>? kinds, List<TransactionSpecialType>? types, List<PaidStatus>? paid}) =>
        TransactionsSearchPage(initialFilters: within(r).copyWith(expenseIncome: kinds, transactionTypes: types, paidStatus: paid));
    Color? netColour(double v) => appStateSettings["netTotalsColorful"] != true || absoluteZero(double.parse(v.toStringAsFixed(2))) == 0 ? null : v > 0 ? good : bad;

    final flow = [
      AmountSpentEntryRow(
        forceShow: true,
        openPage: search(range, kinds: [ExpenseIncome.expense]),
        textColor: bad,
        label: "expense".tr(),
        totalWithCountStream: total(false, range, onlyIncomeAndExpense: true),
      ),
      AmountSpentEntryRow(
        forceShow: true,
        openPage: search(range, kinds: [ExpenseIncome.income]),
        textColor: good,
        label: "income".tr(),
        totalWithCountStream: total(true, range, onlyIncomeAndExpense: true),
      ),
    ];
    final net = [
      AmountSpentEntryRow(
        hide: account != null && range == null,
        openPage: search(range),
        absolute: false,
        textColor: ink,
        label: "net-total".tr(),
        totalWithCountStream: total(null, range),
      ),
      StreamBuilder<TransactionCategory?>(
        stream: database.watchBalanceCorrectionCategory(),
        builder: (context, snapshot) {
          final f = within(range).copyWith(categoryPks: ["0"], objectiveLoanPks: [null]);
          return AmountSpentEntryRow(
            hide: snapshot.data == null,
            openPage: TransactionsSearchPage(initialFilters: f),
            textColor: ink,
            label: snapshot.data?.name ?? "",
            absolute: false,
            totalWithCountStream: database.watchTotalCountOfTransactionsWithSearchFilters(
              allWallets: all,
              followCustomPeriodCycle: false,
              cycleSettingsExtension: "",
              searchFilters: f,
              forcedDateTimeRange: range,
            ),
          );
        },
      ),
    ];

    final moneyRange = account != null || moneyOfPeriod ? range : null;
    final everything = account == null && moneyRange == null && searchFilters?.isClear(ignoreDateTimeRange: true) != false;
    const scheduled = [TransactionSpecialType.upcoming, TransactionSpecialType.repetitive, TransactionSpecialType.subscription];
    final owed = [
      for (final lent in [true, false])
        AmountSpentEntryRow(
          openPage: everything ? CreditDebtTransactions(isCredit: lent) : search(moneyRange, types: [lent ? TransactionSpecialType.credit : TransactionSpecialType.debt]),
          textColor: getColor(context, lent ? "unPaidUpcoming" : "unPaidOverdue"),
          label: (lent ? "lent" : "borrowed").tr(),
          absolute: false,
          invertSign: lent,
          totalWithCountStream: database.watchTotalWithCountOfCreditDebt(
            isCredit: lent,
            allWallets: all,
            followCustomPeriodCycle: false,
            cycleSettingsExtension: "",
            searchFilters: within(moneyRange),
            forcedDateTimeRange: moneyRange,
            selectedTab: null,
          ),
          totalWithCountStream2: database.watchTotalWithCountOfCreditDebtLongTermLoansOffset(
            isCredit: lent,
            allWallets: all,
            followCustomPeriodCycle: false,
            cycleSettingsExtension: "",
            searchFilters: within(moneyRange),
            forcedDateTimeRange: moneyRange,
            selectedTab: null,
          ),
        ),
      for (final overdue in [false, true])
        AmountSpentEntryRow(
          openPage: everything
              ? UpcomingOverdueTransactions(overdueTransactions: overdue)
              : search(
                  overdue
                      ? (moneyRange == null ? null : createSafeDateTimeRange(start: moneyRange.start, end: DateTime.now()))
                      : createSafeDateTimeRange(start: DateTime.now(), end: psUntilPayday(moneyRange?.end ?? psUpcomingEnd())),
                  types: scheduled,
                  paid: [PaidStatus.notPaid],
                ),
          textColor: getColor(context, "textLight"),
          label: (overdue ? "overdue" : "upcoming").tr(),
          absolute: false,
          totalWithCountStream: database.watchTotalWithCountOfUpcomingOverdue(
            isOverdueTransactions: overdue,
            allWallets: all,
            followCustomPeriodCycle: false,
            cycleSettingsExtension: "",
            searchFilters: within(moneyRange),
            forcedDateTimeRange: moneyRange,
          ),
        ),
    ];

    final graph = WalletDetailsLineGraph(
      walletPks: walletPks,
      followCustomPeriodCycle: moneyRange != null,
      cycleSettingsExtension: "",
      searchFilters: within(moneyRange),
      selectedDateTimeRange: moneyRange,
    );

    final categories = WalletDetailsCategorySelection(
      walletPks: walletPks,
      searchFilters: searchFilters,
      range: range,
      previous: previous,
      wallet: account,
      listID: listID,
      sidePadding: side,
    );

    // ---- an account: its balance, what came in and went out, and the month
    final accountHeader = account == null
        ? null
        : box(Column(children: [
            StreamBuilder<double?>(
              stream: database.watchTotalOfWalletNoConversion(account.walletPk),
              builder: (context, balance) => StreamBuilder<TotalWithCount?>(
                stream: total(null, null, filters: SearchFilters().copyWith(walletPks: walletPks)),
                builder: (context, snapshot) {
                  final v = balance.data ?? 0, main = all.indexedByPk[appStateSettings["selectedWalletPk"]]?.currency;
                  return LivroBig(
                    convertToMoney(all, v, currencyKey: account.currency),
                    colour: netColour(v),
                    sub: [
                      if (account.currency != main) convertToMoney(all, snapshot.data?.total ?? 0),
                      "ps-moves${snapshot.data?.count == 1 ? "-1" : ""}".tr(namedArgs: {"n": "${snapshot.data?.count ?? 0}"}),
                    ].join(", "),
                    onTap: () => pushRoute(context, TransactionsSearchPage(initialFilters: SearchFilters().copyWith(walletPks: walletPks))),
                  );
                },
              ),
            ),
            HoldsSummary(wallet: account),
            StreamBuilder<TotalWithCount?>(
              stream: total(true, range, onlyIncomeAndExpense: true),
              builder: (context, came) => StreamBuilder<TotalWithCount?>(
                stream: total(false, range, onlyIncomeAndExpense: true),
                builder: (context, went) => LivroTwo(
                  ("ps-in".tr(), "+${convertToMoney(all, (came.data?.total ?? 0).abs())}", good),
                  ("ps-out".tr(), "−${convertToMoney(all, (went.data?.total ?? 0).abs())}", bad),
                  onLeft: () => pushRoute(context, search(range, kinds: [ExpenseIncome.income])),
                  onRight: () => pushRoute(context, search(range, kinds: [ExpenseIncome.expense])),
                ),
              ),
            ),
            period,
          ]));

    final currentTabPage = account != null
        ? <Widget>[
            SliverToBoxAdapter(child: box(Column(children: [graph, ...net, ...owed]))),
            categories,
            SliverToBoxAdapter(child: SizedBox(height: 80)),
          ]
        : <Widget>[
            categories,
            SliverToBoxAdapter(
              child: box(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                LivroHeading(periodText),
                ...flow,
                ...net,
                StreamBuilder<TotalWithCount?>(
                  stream: total(null, null),
                  builder: (context, snapshot) => LivroHeading(
                    "ps-all-money".tr(),
                    end: TextFont(text: convertToMoney(all, snapshot.data?.total ?? 0), fontSize: 17, fontWeight: FontWeight.bold, textColor: netColour(snapshot.data?.total ?? 0)),
                  ),
                ),
                if (range != null) LivroTags(["all-time".tr(), periodText], selected: {moneyOfPeriod ? 1 : 0}, onTap: (i) => setState(() => moneyOfPeriod = i == 1)),
                graph,
                ...owed,
              ])),
            ),
            SliverToBoxAdapter(child: SizedBox(height: 80)),
          ];

    final filterButton = IconButton(
      tooltip: "filters".tr(),
      icon: Icon(
        appStateSettings["outlinedIcons"] ? Icons.filter_alt_outlined : Icons.filter_alt_rounded,
        color: searchFilters?.isClear(ignoreDateTimeRange: true) == false ? Theme.of(context).colorScheme.primary : null,
      ),
      onPressed: selectAllSpendingFilters,
    );

    return WillPopScope(
      onWillPop: () async {
        if ((globalSelectedID.value[listID] ?? []).length > 0) {
          globalSelectedID.value[listID] = [];
          globalSelectedID.notifyListeners();
          return false;
        } else {
          return true;
        }
      },
      child: PageFramework(
        dragDownToDismiss: true,
        dragDownToDismissEnabled: !wide,
        expandedHeight: wide ? 56 : null,
        backgroundColor: Theme.of(context).colorScheme.background,
        scrollController: _scrollController,
        key: pageState,
        listID: listID,
        floatingActionButton: AnimateFABDelayed(
          fab: AddFAB(
            tooltip: "add-transaction".tr(),
            openPage: AddTransactionPage(
              routesToPopAfterDelete: RoutesToPopAfterDelete.One,
            ),
          ),
        ),
        title: account == null ? "all-spending".tr() : account.name,
        capitalizeTitle: account == null,
        actions: account == null
            ? [filterButton]
            : [
                // PocketSafe: balance correction as a visible button, not only in the ⋮ menu
                IconButton(
                  tooltip: "correct-total-balance".tr(),
                  icon: Icon(Icons.library_add_rounded),
                  onPressed: () => openBottomSheet(context, fullSnap: true, CorrectBalancePopup(wallet: account)),
                ),
                  CustomPopupMenuButton(
                    showButtons: enableDoubleColumn(context),
                    keepOutFirst: true,
                    items: [
                      DropdownItemMenu(
                        id: "edit-account",
                        label: "edit-account".tr(),
                        icon: appStateSettings["outlinedIcons"]
                            ? Icons.edit_outlined
                            : Icons.edit_rounded,
                        action: () {
                          pushRoute(
                            context,
                            AddWalletPage(
                              wallet: account,
                              routesToPopAfterDelete:
                                  RoutesToPopAfterDelete.All,
                            ),
                          );
                        },
                      ),
                      DropdownItemMenu(
                        id: "correct-total-balance",
                        label: "correct-total-balance".tr(),
                        icon: appStateSettings["outlinedIcons"]
                            ? Icons.library_add_outlined
                            : Icons.library_add_rounded,
                        action: () {
                          openBottomSheet(
                            context,
                            fullSnap: true,
                            CorrectBalancePopup(wallet: account),
                          );
                        },
                      ),
                      DropdownItemMenu(
                        id: "transfer-balance",
                        label: "transfer-balance".tr(),
                        icon: appStateSettings["outlinedIcons"]
                            ? Icons.compare_arrows_outlined
                            : Icons.compare_arrows_rounded,
                        action: () {
                          openBottomSheet(
                            context,
                            fullSnap: true,
                            TransferBalancePopup(
                                wallet: account, allowEditWallet: false),
                          );
                        },
                      ),
                    ],
                  ),
              ],
        bodyBuilder: (scrollController, scrollPhysics, sliverAppBar) {
          if (wide) {
            return FullPageDoubleColumnLayout(
              heightOfBanner: 56,
              sliverAppBar: sliverAppBar,
              leftWidget: ScrollbarWrap(
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    SliverToBoxAdapter(child: SizedBox(height: 10)),
                    SliverToBoxAdapter(child: period),
                    SliverToBoxAdapter(child: filterChips),
                    ...currentTabPage,
                  ],
                ),
              ),
              rightWidget: ScrollbarWrap(
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: SizedBox(height: 10)),
                    SliverToBoxAdapter(child: historyHeader),
                    ...historyTabPage,
                  ],
                ),
              ),
            );
          }
          return Stack(
            children: [
              NestedScrollView(
                controller: _scrollController,
                headerSliverBuilder: (BuildContext contextHeader, bool innerBoxIsScrolled) => <Widget>[
                  SliverOverlapAbsorber(
                    handle: NestedScrollView.sliverOverlapAbsorberHandleFor(contextHeader),
                    sliver: MultiSliver(
                      children: [
                        sliverAppBar,
                        SliverToBoxAdapter(
                          child: accountHeader ??
                              box(Column(children: [
                                LivroTags(["current".tr(), "history".tr()], selected: {_tabController.index}, onTap: (i) => _tabController.animateTo(i)),
                                _tabController.index == 1 ? historyHeader : period,
                              ])),
                        ),
                        if (account == null) SliverToBoxAdapter(child: filterChips),
                      ],
                    ),
                  ),
                ],
                body: Builder(
                  builder: (contextPageView) => TabBarView(
                    controller: _tabController,
                    children: [
                      for (final slivers in [currentTabPage, if (account == null) historyTabPage])
                        ScrollbarWrap(
                          child: CustomScrollView(
                            slivers: [
                              SliverPinnedOverlapInjector(handle: NestedScrollView.sliverOverlapAbsorberHandleFor(contextPageView)),
                              ...slivers,
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              // the period again, once it has scrolled out of sight
              AnimatedBuilder(
                animation: _tabController.animation!,
                builder: (BuildContext context, Widget? child) => SelectedPeriodAppBar(
                  scrollController: _scrollController,
                  forceHide: false,
                  animationProgress: _tabController.animation!.value,
                  selectPeriodContent: period,
                ),
              ),
            ],
          );
        },
        selectedTransactionsAppBar: SelectedTransactionsAppBar(
          pageID: listID,
        ),
      ),
    );
  }
}

class DisabledButton extends StatelessWidget {
  const DisabledButton({required this.child, required this.disabled, super.key});
  final Widget child;
  final bool disabled;
  @override
  Widget build(BuildContext context) => IgnorePointer(ignoring: disabled, child: Opacity(opacity: disabled ? 0.5 : 1, child: child));
}

class SelectedPeriodAppBar extends StatefulWidget {
  const SelectedPeriodAppBar({
    required this.scrollController,
    required this.forceHide,
    required this.selectPeriodContent,
    required this.animationProgress,
    Key? key,
  }) : super(key: key);

  final ScrollController scrollController;
  final bool forceHide;
  final Widget selectPeriodContent;
  final double animationProgress;

  @override
  _SelectedPeriodAppBarState createState() => _SelectedPeriodAppBarState();
}

class _SelectedPeriodAppBarState extends State<SelectedPeriodAppBar> {
  bool dropdown = false;

  @override
  void initState() {
    super.initState();
    widget.scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    bool tempDropdown;
    if (widget.scrollController.offset /
            widget.scrollController.position.maxScrollExtent >=
        0.99)
      tempDropdown = true;
    else
      tempDropdown = false;

    if (tempDropdown != dropdown) {
      setState(() {
        dropdown = tempDropdown;
      });
    }
  }

  Size bannerSize = Size(0, 0);

  @override
  Widget build(BuildContext context) {
    double totalTranslation = 56 + MediaQuery.of(context).padding.top;
    return Transform.translate(
      offset: Offset(0, -1),
      child: ClipRRect(
        clipper: TopSideClipper(totalTranslation),
        child: Stack(
          children: [
            AnimatedPositionedDirectional(
              curve: Curves.easeInOutCubicEmphasized,
              duration: Duration(milliseconds: 650),
              top: (dropdown &&
                      widget.animationProgress < 0.5 &&
                      widget.forceHide == false)
                  ? totalTranslation
                  : (-bannerSize.height),
              start: 0,
              end: 0,
              child: WidgetSize(
                onChange: (size) {
                  bannerSize = size;
                },
                child: Container(
                  child: widget.selectPeriodContent,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.background,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TopSideClipper extends CustomClipper<RRect> {
  final double customAmount;

  TopSideClipper(this.customAmount);

  @override
  RRect getClip(Size size) {
    final radius = Radius.circular(0);
    final topRect = RRect.fromRectAndRadius(
      Rect.fromPoints(Offset(0, customAmount), Offset(size.width, size.height)),
      radius,
    );
    return topRect;
  }

  @override
  bool shouldReclip(CustomClipper<RRect> oldClipper) {
    return false;
  }
}

class SizeOut extends StatefulWidget {
  const SizeOut({super.key});

  @override
  State<SizeOut> createState() => _SizeOutState();
}

class _SizeOutState extends State<SizeOut> {
  bool expanded = true;
  @override
  void initState() {
    super.initState();
    Future.delayed(Duration.zero, () {
      setState(() {
        expanded = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: Duration(milliseconds: 700),
      curve: Curves.easeInOutCubicEmphasized,
      child: Container(
        height: expanded ? 1000 : 0,
      ),
    );
  }
}

class WalletDetailsCategorySelection extends StatefulWidget {
  const WalletDetailsCategorySelection({
    required this.walletPks,
    required this.searchFilters,
    required this.range,
    required this.previous,
    required this.wallet,
    required this.listID,
    required this.sidePadding,
    super.key,
  });

  final List<String>? walletPks;
  final SearchFilters? searchFilters;
  final DateTimeRange? range, previous;
  final TransactionWallet? wallet;
  final String listID;
  final double sidePadding;

  @override
  State<WalletDetailsCategorySelection> createState() =>
      _WalletDetailsCategorySelectionState();
}

class _WalletDetailsCategorySelectionState
    extends State<WalletDetailsCategorySelection> {
  TransactionCategory? selectedCategory;
  bool? isIncome = false; // null: both

  @override
  Widget build(BuildContext context) {
    return MultiSliver(children: [
      SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: widget.sidePadding),
          child: CategoriesOfPeriod(
            walletPks: widget.walletPks,
            searchFilters: widget.searchFilters,
            range: widget.range,
            previous: widget.previous,
            table: widget.wallet == null,
            onCategory: (category) {
              setState(() => selectedCategory = category);
              categoryIsSelectedOnAllSpending = category != null;
            },
            onIncome: (income) => setState(() => isIncome = income),
          ),
        ),
      ),
      if (selectedCategory != null)
        TransactionEntries(
          enableFutureTransactionsCollapse: false,
          widget.range?.start,
          widget.range?.end,
          categoryFks:
              selectedCategory != null ? [selectedCategory!.categoryPk] : [],
          walletFks: widget.walletPks ?? [],
          limit: selectedCategory == null ? 0 : 10,
          listID: widget.listID,
          showNoResults: false,
          // isIncome should be treated like outgoing/incoming
          searchFilters: widget.searchFilters?.copyWith(
            positiveCashFlow: isIncome,
          ),
          useHorizontalPaddingConstrained:
              enableDoubleColumn(context) == false && widget.wallet == null,
        ),
      // Animates the size when a category is deselected
      if (selectedCategory == null) SliverToBoxAdapter(child: SizeOut()),
      SliverToBoxAdapter(
        child: Center(
          child: Padding(
            padding: const EdgeInsetsDirectional.only(top: 8.0),
            child: ViewAllTransactionsButton(
              onPress: () {
                pushRoute(
                  context,
                  TransactionsSearchPage(
                    initialFilters: (widget.searchFilters == null
                            ? SearchFilters()
                            : widget.searchFilters)
                        ?.copyWith(
                      dateTimeRange: widget.range,
                      walletPks: widget.wallet == null
                          ? null
                          : [widget.wallet?.walletPk ?? ""],
                      categoryPks: selectedCategory?.mainCategoryPk != null
                          ? [selectedCategory!.mainCategoryPk ?? ""]
                          : selectedCategory == null
                              ? null
                              : [selectedCategory!.categoryPk],
                      subcategoryPks: selectedCategory != null &&
                              selectedCategory?.mainCategoryPk != null
                          ? [selectedCategory!.categoryPk]
                          : null,
                      positiveCashFlow:
                          selectedCategory == null ? null : isIncome,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    ]);
  }
}

class WalletDetailsLineGraph extends StatelessWidget {
  const WalletDetailsLineGraph({
    super.key,
    required this.walletPks,
    required this.followCustomPeriodCycle,
    required this.cycleSettingsExtension,
    this.searchFilters,
    this.selectedDateTimeRange,
  });
  final List<String>? walletPks;
  final bool followCustomPeriodCycle;
  final String cycleSettingsExtension;
  final SearchFilters? searchFilters;
  final DateTimeRange? selectedDateTimeRange;

  @override
  Widget build(BuildContext context) {
    DateTime? customPeriodStartDate = getStartDateOfSelectedCustomPeriod("",
        forcedDateTimeRange: selectedDateTimeRange);
    DateTime? customPeriodEndDate = getEndDateOfSelectedCustomPeriod("",
        forcedDateTimeRange: selectedDateTimeRange);
    return PastSpendingGraph(
      allTimeUpToFirstTransaction: selectedDateTimeRange == null,
      isIncome: null,
      walletPks: walletPks,
      followCustomPeriodCycle: followCustomPeriodCycle,
      cycleSettingsExtension: cycleSettingsExtension,
      forcedDateTimeRange: selectedDateTimeRange,
      // If all spending, earliestDateTime is used
      customStartDate:
          followCustomPeriodCycle == true ? customPeriodStartDate : null,
      customEndDate:
          followCustomPeriodCycle == true ? customPeriodEndDate : null,
      searchFilters: searchFilters,
      hideIfOnlyOneEntry: true,
      // extraLeftPaddingIfSmall:
      //     10, //we want this because the corner has the load more dates button
      builder: (Widget spendingGraph) {
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: 13),
          child: Container(
            child: spendingGraph,
          ),
        );
      },
    );
  }
}


class AllSpendingPastSpendingGraph extends StatefulWidget {
  const AllSpendingPastSpendingGraph({
    required this.searchFilters,
    required this.onEntryTapped,
    required this.selectedDateTimeRange,
    required this.appStateSettingsNetAllSpendingTotal,
    super.key,
  });
  final SearchFilters? searchFilters;
  final Function(DateTimeRange tappedRange, int tappedRangeIndex) onEntryTapped;
  final DateTimeRange? selectedDateTimeRange;
  final bool appStateSettingsNetAllSpendingTotal;

  @override
  State<AllSpendingPastSpendingGraph> createState() =>
      _AllSpendingPastSpendingGraphState();
}

class _AllSpendingPastSpendingGraphState
    extends State<AllSpendingPastSpendingGraph> {
  Stream<List<TotalWithCount?>>? mergedStreamsIncome;
  Stream<List<TotalWithCount?>>? mergedStreamsExpense;
  Stream<List<TotalWithCount?>>? mergedStreamsNet;
  List<DateTimeRange> dateTimeRanges = [];
  int amountLoaded = 8;
  bool amountLoadedPressedOnce = false;
  initState() {
    Future.delayed(Duration.zero, () async {
      loadLines(amountLoaded);
    });
    super.initState();
  }

  @override
  void didUpdateWidget(covariant AllSpendingPastSpendingGraph oldWidget) {
    loadLines(amountLoaded);
    super.didUpdateWidget(oldWidget);
  }

  void loadLines(amountLoaded) async {
    dateTimeRanges = [];
    List<Stream<TotalWithCount?>> watchedStreamsIncome = [];
    List<Stream<TotalWithCount?>> watchedStreamsExpense = [];
    List<Stream<TotalWithCount?>> watchedStreamsNet = [];

    for (int index = 0; index < amountLoaded; index++) {
      DateTime datePast = getCycleDatePastToDetermineBudgetDate("", index);
      DateTimeRange budgetRange =
          getCycleDateTimeRange("", currentDate: datePast);
      dateTimeRanges.add(budgetRange);
      watchedStreamsIncome.add(
        database.watchTotalWithCountOfWallet(
          isIncome: true,
          includeBalanceCorrection: false,
          allWallets: Provider.of<AllWallets>(context, listen: false),
          followCustomPeriodCycle: false,
          cycleSettingsExtension: "",
          searchFilters:
              widget.searchFilters?.copyWith(dateTimeRange: budgetRange),
        ),
      );
      watchedStreamsExpense.add(
        database.watchTotalWithCountOfWallet(
          isIncome: false,
          includeBalanceCorrection: false,
          allWallets: Provider.of<AllWallets>(context, listen: false),
          followCustomPeriodCycle: false,
          cycleSettingsExtension: "",
          searchFilters:
              widget.searchFilters?.copyWith(dateTimeRange: budgetRange),
        ),
      );
      watchedStreamsNet.add(
        database.watchTotalWithCountOfWallet(
          isIncome: null,
          includeBalanceCorrection: true,
          allWallets: Provider.of<AllWallets>(context, listen: false),
          followCustomPeriodCycle: false,
          cycleSettingsExtension: "",
          searchFilters:
              widget.searchFilters?.copyWith(dateTimeRange: budgetRange),
        ),
      );
    }

    setState(() {
      mergedStreamsIncome = StreamZip(watchedStreamsIncome);
      mergedStreamsExpense = StreamZip(watchedStreamsExpense);
      mergedStreamsNet = StreamZip(watchedStreamsNet);
    });
  }

  Widget buildSpendingHistorySummaryContainer({
    required int index,
    required Color containerColor,
    required DateTimeRange budgetRange,
    required double netSpending,
    required double incomeSpending,
    required double expenseSpending,
  }) {
    final all = Provider.of<AllWallets>(context), now = getPercentBetweenDates(budgetRange, DateTime.now()) <= 100;
    final good = getColor(context, "incomeAmount"), bad = getColor(context, "expenseAmount"), on = widget.selectedDateTimeRange == budgetRange;
    return FadeIn(
      duration: Duration(milliseconds: 400),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: getHorizontalPaddingConstrained(context, enabled: enableDoubleColumn(context) == false)),
        child: LivroListTile(
          leading: on ? Container(width: 6, height: 36, color: Theme.of(context).colorScheme.primary) : null,
          title: TextFont(text: periodName(budgetRange, context.locale.toString()), fontSize: 17, fontWeight: on || now ? FontWeight.bold : FontWeight.normal),
          subtitle: Text.rich(TextSpan(
            style: TextStyle(fontSize: 13, fontFamily: appStateSettings["font"], fontFamilyFallback: ['Inter']),
            children: [
              if (now) TextSpan(text: "${"current-period".tr()}  ", style: TextStyle(color: getColor(context, "textLight"))),
              TextSpan(text: "−${convertToMoney(all, expenseSpending.abs())}", style: TextStyle(color: bad)),
              TextSpan(text: "  +${convertToMoney(all, incomeSpending.abs())}", style: TextStyle(color: good)),
            ],
          )),
          trailing: TextFont(
            text: convertToMoney(all, netSpending),
            fontSize: 16,
            fontWeight: FontWeight.bold,
            textColor: appStateSettings["netTotalsColorful"] == true && netSpending != 0 ? (netSpending > 0 ? good : bad) : null,
          ),
          onTap: () => widget.onEntryTapped(budgetRange, index),
        ),
      ),
    );
  }

  Widget setupStreamBuilders(
    Widget builder({
      required double totalNetBefore,
      required double totalIncomeBefore,
      required double totalExpenseBefore,
      required List<TotalWithCount?> netData,
      required List<TotalWithCount?> incomeData,
      required List<TotalWithCount?> expenseData,
    }),
  ) {
    if (mergedStreamsIncome == null && mergedStreamsExpense == null)
      return SliverToBoxAdapter(child: SizedBox.shrink());
    return StreamBuilder<double?>(
      stream: database.watchTotalNetBeforeStartDate(
        searchFilters: widget.searchFilters
            ?.copyWith(forceSetDateTimeRange: true, dateTimeRange: null),
        allWallets: Provider.of<AllWallets>(context, listen: true),
        startDate:
            nullIfIndexOutOfRange(dateTimeRanges, dateTimeRanges.length - 1)
                    ?.start ??
                DateTime.now(),
        isIncome: false,
      ),
      builder: (context, snapshotTotalExpenseBefore) {
        return StreamBuilder<double?>(
          stream: database.watchTotalNetBeforeStartDate(
            searchFilters: widget.searchFilters
                ?.copyWith(forceSetDateTimeRange: true, dateTimeRange: null),
            allWallets: Provider.of<AllWallets>(context, listen: true),
            startDate:
                nullIfIndexOutOfRange(dateTimeRanges, dateTimeRanges.length - 1)
                        ?.start ??
                    DateTime.now(),
            isIncome: true,
          ),
          builder: (context, snapshotTotalIncomeBefore) {
            double totalNetBefore = (snapshotTotalIncomeBefore.data ?? 0) +
                (snapshotTotalExpenseBefore.data ?? 0);
            double totalIncomeBefore = snapshotTotalIncomeBefore.data ?? 0;
            double totalExpenseBefore = snapshotTotalExpenseBefore.data ?? 0;
            return StreamBuilder<List<TotalWithCount?>>(
              stream: mergedStreamsNet,
              builder: (context, snapshotNet) {
                List<TotalWithCount?> netData = snapshotNet.data ?? [];
                return StreamBuilder<List<TotalWithCount?>>(
                  stream: mergedStreamsIncome,
                  builder: (context, snapshotIncome) {
                    List<TotalWithCount?> incomeData =
                        snapshotIncome.data ?? [];
                    return StreamBuilder<List<TotalWithCount?>>(
                      stream: mergedStreamsExpense,
                      builder: (context, snapshotExpense) {
                        List<TotalWithCount?> expenseData =
                            snapshotExpense.data ?? [];
                        if (expenseData.length <= 0 && incomeData.length <= 0)
                          return SliverToBoxAdapter(
                            child: SizedBox.shrink(),
                          );
                        return builder(
                          totalNetBefore: totalNetBefore,
                          totalIncomeBefore: totalIncomeBefore,
                          totalExpenseBefore: totalExpenseBefore,
                          netData: netData,
                          incomeData: incomeData,
                          expenseData: expenseData,
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return setupStreamBuilders((
        {required expenseData,
        required incomeData,
        required netData,
        required totalExpenseBefore,
        required totalIncomeBefore,
        required totalNetBefore}) {
      double minimumYValue = 0.00000000001;
      List<List<FlSpot>> allSpots = [];
      if (widget.appStateSettingsNetAllSpendingTotal) {
        List<FlSpot> spots = [];
        double total = totalNetBefore;
        for (int i = netData.length - 1; i >= 0; i--) {
          double netSpending = (nullIfIndexOutOfRange(netData, i) ??
                  TotalWithCount(total: 0, count: 0))
              .total;

          total = total + netSpending;
          spots.add(FlSpot(
            netData.length - 1 - i.toDouble(),
            (total).abs() == 0 ? minimumYValue : total,
          ));
        }
        allSpots.add(spots);
      } else {
        List<FlSpot> spots = [];

        if ((expenseData.every((item) => item?.total == 0.0)) == false) {
          if (expenseData.toSet().length > 1) {
            for (int i = expenseData.length - 1; i >= 0; i--) {
              double expenseSpending = (nullIfIndexOutOfRange(expenseData, i) ??
                      TotalWithCount(total: 0, count: 0))
                  .total;

              spots.add(FlSpot(
                expenseData.length - 1 - i.toDouble(),
                expenseSpending.abs() == 0
                    ? minimumYValue
                    : expenseSpending.abs(),
              ));
            }
            allSpots.add(spots);
          }
        }

        if ((incomeData.every((item) => item?.total == 0.0)) == false) {
          spots = [];
          for (int i = incomeData.length - 1; i >= 0; i--) {
            if (incomeData[i] == null) continue;
            double incomeSpending = (nullIfIndexOutOfRange(incomeData, i) ??
                    TotalWithCount(total: 0, count: 0))
                .total;
            spots.add(FlSpot(
              incomeData.length - 1 - i.toDouble(),
              incomeSpending.abs() == 0 ? minimumYValue : incomeSpending.abs(),
            ));
          }
          allSpots.add(spots);
        }
      }

      return SliverStickyHeader(
        header: Transform.translate(
          offset: Offset(0, -1),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                color: Theme.of(context).colorScheme.background,
                child: Container(
                  child: Stack(
                    children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                            vertical: 7, horizontal: 0),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(end: 5),
                          child: ClipRRect(
                            child: BudgetHistoryLineGraph(
                              forceMinYIfPositive:
                                  widget.appStateSettingsNetAllSpendingTotal
                                      ? null
                                      : 0,
                              showDateOnHover: true,
                              onTouchedIndex: (index) {},
                              color: dynamicPastel(
                                context,
                                Theme.of(context).colorScheme.primary,
                                amountLight: 0.4,
                                amountDark: 0.2,
                              ),
                              dateRanges: dateTimeRanges,
                              lineColors: allSpots.length > 1
                                  ? [
                                      getColor(context, "expenseAmount"),
                                      getColor(context, "incomeAmount"),
                                    ]
                                  : null,
                              spots: allSpots,
                              horizontalLineAt: null,
                              budget: getCustomCycleTempBudget(""),
                              extraCategorySpots: {},
                              categoriesMapped: {},
                              loadAllEvenIfZero: amountLoadedPressedOnce,
                              setNoPastRegionsAreZero: (bool value) {
                                amountLoadedPressedOnce = true;
                              },
                            ),
                          ),
                        ),
                      ),
                      LoadMorePeriodsButton(
                        onPressed: () {
                          if (amountLoadedPressedOnce == false) {
                            setState(() {
                              amountLoadedPressedOnce = true;
                            });
                          } else {
                            int amountMoreToLoad =
                                getIsFullScreen(context) == false ? 3 : 5;
                            loadLines(amountLoaded + amountMoreToLoad);
                            setState(() {
                              amountLoaded = amountLoaded + amountMoreToLoad;
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              Transform.translate(
                offset: Offset(0, -1),
                child: Container(
                  height: 12,
                  foregroundDecoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Theme.of(context).colorScheme.background,
                        Theme.of(context)
                            .colorScheme
                            .background
                            .withOpacity(0.0),
                      ],
                      begin: AlignmentDirectional.topCenter,
                      end: AlignmentDirectional.bottomCenter,
                      stops: [0.1, 1],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        sliver: MultiSliver(
          children: [
            Builder(builder: (context) {
              double currentTotalNetSpending =
                  totalExpenseBefore + totalIncomeBefore;
              double currentTotalNetIncome = totalIncomeBefore;
              double currentTotalNetExpense = totalExpenseBefore;
              List<double> totalNetPoints = [];
              List<double> totalIncomePoints = [];
              List<double> totalExpensePoints = [];
              for (int i = amountLoaded - 1; i >= 0; i--) {
                double expenseSpending =
                    (nullIfIndexOutOfRange(expenseData, i) ??
                            TotalWithCount(total: 0, count: 0))
                        .total;
                double incomeSpending = (nullIfIndexOutOfRange(incomeData, i) ??
                        TotalWithCount(total: 0, count: 0))
                    .total;

                double netSpending = (nullIfIndexOutOfRange(netData, i) ??
                        TotalWithCount(total: 0, count: 0))
                    .total;

                if (widget.appStateSettingsNetAllSpendingTotal) {
                  currentTotalNetSpending += netSpending;
                  currentTotalNetIncome += incomeSpending;
                  currentTotalNetExpense += expenseSpending;
                } else {
                  currentTotalNetSpending = netSpending;
                  currentTotalNetIncome = incomeSpending;
                  currentTotalNetExpense = expenseSpending;
                }

                totalNetPoints.add(currentTotalNetSpending);
                totalIncomePoints.add(currentTotalNetIncome);
                totalExpensePoints.add(currentTotalNetExpense);
              }

              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (BuildContext context, int index) {
                    DateTime datePast = getDatePastToDetermineBudgetDate(
                        index, getCustomCycleTempBudget(""));
                    DateTimeRange budgetRange =
                        getCycleDateTimeRange("", currentDate: datePast);
                    Color containerColor = getPlatform() == PlatformOS.isIOS
                        ? widget.selectedDateTimeRange == budgetRange
                            ? Theme.of(context)
                                .colorScheme
                                .secondaryContainer
                                .withOpacity(0.3)
                            : Colors.transparent
                        : getColor(context, "standardContainerColor");

                    return buildSpendingHistorySummaryContainer(
                      index: index,
                      containerColor: containerColor,
                      budgetRange: budgetRange,
                      netSpending:
                          totalNetPoints[totalNetPoints.length - 1 - index],
                      incomeSpending: totalIncomePoints[
                          totalIncomePoints.length - 1 - index],
                      expenseSpending: totalExpensePoints[
                          totalExpensePoints.length - 1 - index],
                    );
                  },
                  childCount: amountLoaded,
                ),
              );
            }),
            SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    bottom: 45,
                    top: getPlatform() == PlatformOS.isIOS ? 10 : 0,
                  ),
                  child: LowKeyButton(
                    onTap: () {
                      if (amountLoadedPressedOnce == false) {
                        setState(() {
                          amountLoadedPressedOnce = true;
                        });
                      } else {
                        int amountMoreToLoad =
                            getIsFullScreen(context) == false ? 3 : 5;
                        loadLines(amountLoaded + amountMoreToLoad);
                        setState(() {
                          amountLoaded = amountLoaded + amountMoreToLoad;
                        });
                      }
                    },
                    text: "view-more".tr(),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

class AmountSpentEntryRow extends StatelessWidget {
  const AmountSpentEntryRow({
    super.key,
    required this.openPage,
    required this.textColor,
    required this.label,
    required this.totalWithCountStream,
    this.totalWithCountStream2,
    this.hide = false,
    this.forceShow = false,
    this.extraText,
    this.absolute = true,
    this.invertSign = false,
  });
  final Color textColor;
  final String label;
  final Widget openPage;
  final Stream<TotalWithCount?> totalWithCountStream;
  final Stream<TotalWithCount?>? totalWithCountStream2;
  final bool hide;
  final bool forceShow;
  final String? extraText;
  final bool absolute;
  final bool invertSign;

  @override
  Widget build(BuildContext context) {
    return DoubleTotalWithCountStreamBuilder(
      totalWithCountStream: totalWithCountStream,
      totalWithCountStream2: totalWithCountStream2,
      builder: (context, snapshot) {
        double totalSpent = absolute
            ? (snapshot.data?.total ?? 0).abs()
            : (snapshot.data?.total ?? 0) * (invertSign == true ? -1 : 1);
        int totalCount = snapshot.data?.count ?? 0;
        return CustomContextMenu(
          buttonItems: [
            ContextMenuButtonItem(
              type: ContextMenuButtonType.copy,
              onPressed: () {
                ContextMenuController.removeAny();
                copyToClipboard(label +
                    addAmountToString("", totalCount, extraText: extraText) +
                    " • " +
                    convertToMoney(
                      Provider.of<AllWallets>(context, listen: false),
                      totalSpent,
                      finalNumber: totalSpent.abs(),
                    ));
              },
            ),
          ],
          tappableBuilder: (onLongPress) => AnimatedExpanded(
            axis: Axis.vertical,
            expand: forceShow ||
                ((totalCount > 0 || totalSpent != 0) && hide == false),
            child: OpenContainerNavigation(
              borderRadius: 0,
              openPage: openPage,
              closedColor: Theme.of(context).colorScheme.background,
              button: (openContainer) {
                return InkWell(
                  child: Container(
                    margin: livroSide,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    constraints: const BoxConstraints(minHeight: 46),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "dividerColor")))),
                    child: Row(children: [
                      Expanded(
                        child: Text.rich(TextSpan(
                          text: label,
                          style: TextStyle(fontSize: 16, color: getColor(context, "black"), fontFamily: appStateSettings["font"], fontFamilyFallback: ['Inter']),
                          children: [
                            TextSpan(text: addAmountToString(" ", totalCount, extraText: extraText), style: TextStyle(fontSize: 13, color: getColor(context, "textLight"))),
                          ],
                        )),
                      ),
                      SizedBox(width: 12),
                      TextFont(text: convertToMoney(Provider.of<AllWallets>(context), totalSpent, finalNumber: totalSpent.abs()), fontSize: 16, textColor: textColor),
                    ]),
                  ),
                  onTap: () async {
                    openContainer();
                  },
                  onLongPress: onLongPress,
                );
              },
            ),
          ),
        );
      },
    );
  }
}
