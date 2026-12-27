import 'package:budget/functions.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/transactionFilters.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/fab.dart';
import 'package:budget/widgets/fadeIn.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/selectedTransactionsAppBar.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textInput.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/transactionEntries.dart';
import 'package:budget/widgets/transactionEntry/transactionEntry.dart';
import 'package:budget/widgets/util/debouncer.dart';
import 'package:budget/widgets/util/showDatePicker.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:budget/database/tables.dart' show AllWallets, ExpenseIncome;
import 'package:budget/pocketsafe/autoSettings.dart' show pickWallets;
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:provider/provider.dart';
import 'package:budget/colors.dart';
import 'package:budget/widgets/framework/popupFramework.dart';

int roundToNearestNextFifthYear(int year) {
  return (((year + 5) / 5).ceil()) * 5;
}

class TransactionsSearchPage extends StatefulWidget {
  const TransactionsSearchPage({this.initialFilters, Key? key})
      : super(key: key);

  final SearchFilters? initialFilters;

  @override
  State<TransactionsSearchPage> createState() => TransactionsSearchPageState();
}

class TransactionsSearchPageState extends State<TransactionsSearchPage>
    with TickerProviderStateMixin {
  void refreshState() {
    setState(() {});
  }

  late AnimationController _animationControllerSearch;
  final _debouncer = Debouncer(milliseconds: 500);
  late SearchFilters searchFilters;
  TextEditingController searchInputController = new TextEditingController();

  @override
  void initState() {
    searchFilters = widget.initialFilters != null
        ? widget.initialFilters!
        : SearchFilters();
    if (widget.initialFilters == null) {
      searchFilters.loadFilterString(
        appStateSettings["searchTransactionsSetFiltersString"],
        skipDateTimeRange: false,
        skipSearchQuery: true,
      );
    }

    _animationControllerSearch = AnimationController(vsync: this, value: 1);
    super.initState();
  }

  @override
  void dispose() {
    searchInputController.dispose();
    super.dispose();
  }

  _scrollListener(position) {
    double percent = position / (MediaQuery.paddingOf(context).top + 65 + 50);
    if (percent >= 0 && percent <= 1) {
      _animationControllerSearch.value = 1 - percent;
    }
  }

  Future<void> selectFilters(BuildContext context) async {
    await openBottomSheet(
      context,
      PopupFramework(
        title: "filters".tr(),
        hasPadding: false,
        child: TransactionFiltersSelection(
          setSearchFilters: setSearchFilters,
          searchFilters: searchFilters,
          clearSearchFilters: clearSearchFilters,
          onPickDates: () => selectDateRange(context),
        ),
      ),
    );
    Future.delayed(Duration(milliseconds: 250), () {
      updateSettings(
        "searchTransactionsSetFiltersString",
        searchFilters.getFilterString(),
        updateGlobalState: false,
      );
      setState(() {});
    });
  }

  void setSearchFilters(SearchFilters searchFilters) {
    this.searchFilters = searchFilters;
  }

  void clearSearchFilters() {
    // Don't change the DateTime selected, as its handles separately
    DateTimeRange? dateTimeRange = searchFilters.dateTimeRange;
    // Only clear the search query if there are special filters
    // identified within the search query
    String? savedSearchQuery;
    ParsedDateTimeQuery? parsedDateTimeQuery = searchFilters.searchQuery == null
        ? null
        : parseSearchQueryForDateTimeText(searchFilters.searchQuery ?? "");
    (double, double)? bounds = searchFilters.searchQuery == null
        ? null
        : parseSearchQueryForAmountText(searchFilters.searchQuery ?? "");
    if (parsedDateTimeQuery != null || bounds != null) {
      savedSearchQuery = null;
      setTextInput(searchInputController, "");
    } else {
      savedSearchQuery = searchFilters.searchQuery;
    }
    searchFilters.clearSearchFilters();
    searchFilters.dateTimeRange = dateTimeRange;
    searchFilters.searchQuery = savedSearchQuery;
    updateSettings("searchTransactionsSetFiltersString", null,
        updateGlobalState: false);
    setState(() {});
  }

  void saveFilters() =>
      updateSettings("searchTransactionsSetFiltersString", searchFilters.getFilterString(), updateGlobalState: false);

  void quick(int i) async {
    final year = DateTime.now().year, f = searchFilters;
    void turn(ExpenseIncome k) => f.expenseIncome.contains(k) ? f.expenseIncome.remove(k) : f.expenseIncome.add(k);
    switch (i) {
      case 0:
        turn(ExpenseIncome.expense);
      case 1:
        turn(ExpenseIncome.income);
      case 2:
        f.dateTimeRange = thisYear ? null : DateTimeRange(start: DateTime(year), end: DateTime(year, 12, 31));
      case 3:
        return selectDateRange(context);
      case 4:
        final picked = await pickWallets(context, Provider.of<AllWallets>(context, listen: false).list, f.walletPks, title: "account".tr());
        if (picked != null) f.walletPks = picked;
      case 5:
        await pickFilterCategories(context, f);
      case 6:
        await openBottomSheet(
          context,
          PopupFramework(title: "amount".tr(), hasPadding: false, child: FilterAmount(filters: f, onChange: () {})),
        );
      default:
        return selectFilters(context);
    }
    if (!mounted) return;
    setState(() {});
    saveFilters();
  }

  bool get thisYear => searchFilters.dateTimeRange?.start == DateTime(DateTime.now().year) && searchFilters.dateTimeRange?.end == DateTime(DateTime.now().year, 12, 31);

  Future<void> selectDateRange(BuildContext context) async {
    final DateTimeRangeOrAllTime? picked = await showCustomDateRangePicker(
      context,
      DateTimeRangeOrAllTime(
        allTime: searchFilters.dateTimeRange == null,
        dateTimeRange: searchFilters.dateTimeRange,
      ),
      initialEntryMode: DatePickerEntryMode.input,
      allTimeButton: true,
    );
    if (picked != null) {
      if (searchFilters.dateTimeRange != picked.dateTimeRange)
        setState(() => searchFilters.dateTimeRange = picked.dateTimeRange);
      saveFilters();
    }
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        if ((globalSelectedID.value["TransactionsSearch"] ?? []).length > 0) {
          globalSelectedID.value["TransactionsSearch"] = [];
          globalSelectedID.notifyListeners();
          return false;
        } else {
          return true;
        }
      },
      child: PageFramework(
        scrollToTopButton: true,
        scrollToBottomButton: true,
        listID: "TransactionsSearch",
        dragDownToDismiss: true,
        onScroll: _scrollListener,
        title: "search".tr(),
        floatingActionButton: AnimateFABDelayed(
          fab: AddFAB(
            tooltip: "add-transaction".tr(),
            openPage: AddTransactionPage(
              routesToPopAfterDelete: RoutesToPopAfterDelete.None,
            ),
          ),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsetsDirectional.symmetric(
                  horizontal: getHorizontalPaddingConstrained(context)),
              child: AnimatedBuilder(
                animation: _animationControllerSearch,
                builder: (_, child) {
                  return Transform.translate(
                    offset: Offset(
                        0, 6.5 - 6.5 * (_animationControllerSearch.value)),
                    child: child,
                  );
                },
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Padding(padding: livroSide, child: TextInput(
                        controller: searchInputController,
                        // PocketSafe: only the search button opens the keyboard; "view all" lists (opened with filters) don't
                        autoFocus: widget.initialFilters == null,
                        labelText: "search-placeholder".tr(),
                        icon: appStateSettings["outlinedIcons"]
                            ? Icons.search_outlined
                            : Icons.search_rounded,
                        onSubmitted: (value) {
                          setState(() {
                            searchFilters.searchQuery = value;
                          });
                        },
                        onChanged: (value) {
                          _debouncer.run(() {
                            if (searchFilters.searchQuery != value)
                              setState(() {
                                searchFilters.searchQuery = value;
                              });
                          });
                        },
                        padding: EdgeInsetsDirectional.all(0),
                      )),
                  LivroTags(
                    ["expense".tr(), "income".tr(), "ps-se-year".tr(), "ps-se-when".tr(), "account".tr(), "category".tr().capitalizeFirst, "amount".tr(), "ps-se-more".tr()],
                    selected: {
                      if (searchFilters.expenseIncome.contains(ExpenseIncome.expense)) 0,
                      if (searchFilters.expenseIncome.contains(ExpenseIncome.income)) 1,
                      if (thisYear) 2 else if (searchFilters.dateTimeRange != null) 3,
                      if (searchFilters.walletPks.isNotEmpty) 4,
                      if (searchFilters.categoryPks.isNotEmpty) 5,
                      if (searchFilters.amountRange != null) 6,
                    },
                    onTap: quick,
                    bottom: 12,
                  ),
                ]),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsetsDirectional.symmetric(
                  horizontal: getHorizontalPaddingConstrained(context)),
              child: AppliedFilterChips(
                searchFilters: searchFilters,
                openFiltersSelection: () {
                  selectFilters(context);
                },
                clearSearchFilters: clearSearchFilters,
                //openSelectDate: () => selectDateRange(context),
              ),
            ),
          ),
          Builder(builder: (context) {
            final range = searchFilters.dateTimeRange;
            final dateRangeWidget = LivroButton(range == null ? "all-time".tr() : rangeText(range), filled: false, onTap: () => selectDateRange(context));
            return TransactionEntries(
              renderType:
                  appStateSettings["appAnimations"] != AppAnimations.all.index
                      ? TransactionEntriesRenderType.sliversNotSticky
                      : TransactionEntriesRenderType.slivers,
              null, null,
              listID: "TransactionsSearch",
              noResultsMessage: "no-transactions-found".tr(),
              noSearchResultsVariation: true,
              searchFilters: searchFilters,
              // limit: 250,
              noResultsExtraWidget: dateRangeWidget,
              totalOnTop: true,
            );
          }),
          SliverToBoxAdapter(
            child: SizedBox(height: 50),
          ),
        ],
        selectedTransactionsAppBar: SelectedTransactionsAppBar(
          pageID: "TransactionsSearch",
        ),
      ),
    );
  }
}

class AppliedFilterChip extends StatelessWidget {
  const AppliedFilterChip({
    required this.label,
    required this.openFiltersSelection,
    this.icon,
    this.customBorderColor,
    super.key,
  });
  final Color? customBorderColor;
  final String label;
  final IconData? icon;
  final Function openFiltersSelection;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 4),
      child: InkWell(
        onTap: () => openFiltersSelection(),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(border: Border.all(color: customBorderColor ?? getColor(context, "dividerColor"))),
          child: Row(children: [
            if (icon != null) Padding(padding: const EdgeInsetsDirectional.only(end: 5), child: Icon(icon, size: 20)),
            TextFont(text: label, fontSize: 14),
          ]),
        ),
      ),
    );
  }
}
