import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/subscriptionsPage.dart';
import 'package:budget/pocketsafe/scheduledPages.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/initializeNotifications.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/struct/upcomingTransactionsFunctions.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/dropdownSelect.dart';
import 'package:budget/widgets/fab.dart';
import 'package:budget/widgets/fadeIn.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/navigationSidebar.dart';
import 'package:budget/widgets/noResults.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/selectedTransactionsAppBar.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:budget/widgets/slidingSelectorIncomeExpense.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/transactionEntry/transactionEntry.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:implicitly_animated_reorderable_list/implicitly_animated_reorderable_list.dart';
import 'package:implicitly_animated_reorderable_list/transitions.dart';
import 'package:provider/provider.dart';
import 'package:budget/widgets/textInput.dart';

import 'package:budget/widgets/transactionEntry/incomeAmountArrow.dart';

class UpcomingOverdueTransactions extends StatefulWidget {
  const UpcomingOverdueTransactions(
      {required this.overdueTransactions, super.key});
  final bool? overdueTransactions;

  @override
  State<UpcomingOverdueTransactions> createState() =>
      UpcomingOverdueTransactionsState();
}

class UpcomingOverdueTransactionsState
    extends State<UpcomingOverdueTransactions> {
  late bool? overdueTransactions = widget.overdueTransactions;
  String? searchValue;
  FocusNode _searchFocusNode = FocusNode();
  GlobalKey<PageFrameworkState> pageState = GlobalKey();

  void scrollToTop() {
    pageState.currentState?.scrollToTop();
  }

  @override
  Widget build(BuildContext context) {
    String pageId = "OverdueUpcoming";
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
      child: PageFramework(
        key: pageState,
        resizeToAvoidBottomInset: true,
        // PocketSafe: also on Upcoming (dated tomorrow) and Overdue (dated yesterday, still unpaid)
        floatingActionButton: AnimateFABDelayed(
          enabled: true,
          fab: AnimateFABDelayed(
            fab: AddFAB(
              tooltip: "add-upcoming".tr(),
              openPage: AddTransactionPage(
                selectedType: TransactionSpecialType.upcoming,
                selectedDate: overdueTransactions == null
                    ? null
                    : DateTime.now().add(Duration(days: overdueTransactions! ? -1 : 1)),
                routesToPopAfterDelete: RoutesToPopAfterDelete.None,
              ),
            ),
          ),
        ),
        listID: pageId,
        title: "scheduled".tr(),
        dragDownToDismiss: true,
        actions: [
          IconButton(
            tooltip: "search-transactions-placeholder".tr(),
            icon: Icon(searchValue == null ? Icons.search_rounded : Icons.search_off_rounded),
            onPressed: () {
              setState(() => searchValue = searchValue == null ? "" : null);
              if (searchValue != null) WidgetsBinding.instance.addPostFrameCallback((_) => _searchFocusNode.requestFocus());
            },
          ),
          CustomPopupMenuButton(
            showButtons: enableDoubleColumn(context),
            keepOutFirst: true,
            items: [
              DropdownItemMenu(
                id: "settings",
                label: "settings".tr(),
                icon: appStateSettings["outlinedIcons"]
                    ? Icons.more_vert_outlined
                    : Icons.more_vert_rounded,
                action: () {
                  openBottomSheet(
                      context,
                      PopupFramework(
                        hasPadding: false,
                        child: UpcomingOverdueSettings(),
                      ));
                },
              ),
            ],
          ),
        ],
        slivers: [
          if (searchValue != null)
            SliverToBoxAdapter(
              child: TextInput(
                labelText: "search-transactions-placeholder".tr(),
                icon: Icons.search_rounded,
                focusNode: _searchFocusNode,
                padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 0),
                onChanged: (value) => setState(() => searchValue = value),
                autoFocus: false,
              ),
            ),
          SliverToBoxAdapter(
            child: ScheduledBody(
              overdue: overdueTransactions,
              onOverdue: (value) => setState(() => overdueTransactions = value),
              search: searchValue == "" ? null : searchValue,
              listID: pageId,
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(height: 75),
          ),
        ],
        selectedTransactionsAppBar: SelectedTransactionsAppBar(
          pageID: pageId,
        ),
      ),
    );
  }
}

class DoubleTotalWithCountStreamBuilder extends StatelessWidget {
  const DoubleTotalWithCountStreamBuilder({
    required this.totalWithCountStream,
    this.totalWithCountStream2,
    required this.builder,
    super.key,
  });

  final Stream<TotalWithCount?> totalWithCountStream;
  final Stream<TotalWithCount?>? totalWithCountStream2;
  final Widget Function(BuildContext, AsyncSnapshot<TotalWithCount?>) builder;

  @override
  Widget build(BuildContext context) {
    if (totalWithCountStream2 != null) {
      return StreamBuilder<TotalWithCount?>(
        stream: totalWithCountStream,
        builder: (context, snapshot1) {
          return StreamBuilder<TotalWithCount?>(
            stream: totalWithCountStream2,
            builder: (context, snapshot2) {
              final total1 = snapshot1.data;
              final total2 = snapshot2.data;
              return builder(
                context,
                AsyncSnapshot<TotalWithCount>.withData(
                  ConnectionState.done,
                  TotalWithCount(
                    total: (total1?.total ?? 0) + (total2?.total ?? 0),
                    count: (total1?.count ?? 0) + (total2?.count ?? 0),
                  ),
                ),
              );
            },
          );
        },
      );
    }
    return StreamBuilder<TotalWithCount?>(
      stream: totalWithCountStream,
      builder: builder,
    );
  }
}

class AutoPayUpcomingSetting extends StatelessWidget {
  const AutoPayUpcomingSetting({super.key});

  @override
  Widget build(BuildContext context) {
    return SettingsContainerSwitch(
      title: "pay-upcoming".tr(),
      description: "pay-upcoming-description".tr(),
      onSwitched: (value) async {
        // Need to change setting first, otherwise the function would not run!
        await updateSettings("automaticallyPayUpcoming", value,
            updateGlobalState: false);
        await markUpcomingAsPaid();
        await setUpcomingNotifications(context);
      },
      initialValue: appStateSettings["automaticallyPayUpcoming"],
      icon: getTransactionTypeIcon(TransactionSpecialType.upcoming),
    );
  }
}

class AutoPayRepetitiveSetting extends StatelessWidget {
  const AutoPayRepetitiveSetting({super.key});

  @override
  Widget build(BuildContext context) {
    return SettingsContainerSwitch(
      title: "pay-repetitive".tr(),
      description: "pay-repetitive-description".tr(),
      onSwitched: (value) async {
        // Need to change setting first, otherwise the function would not run!
        await updateSettings("automaticallyPayRepetitive", value,
            updateGlobalState: false);
        // Repetitive and subscriptions are handled by the same function
        await markSubscriptionsAsPaid(context);
        await setUpcomingNotifications(context);
      },
      initialValue: appStateSettings["automaticallyPayRepetitive"],
      icon: getTransactionTypeIcon(TransactionSpecialType.repetitive),
    );
  }
}

class MarkAsPaidOnDaySetting extends StatelessWidget {
  const MarkAsPaidOnDaySetting({super.key});

  @override
  Widget build(BuildContext context) {
    return SettingsContainerDropdown(
      title: "paid-date".tr(),
      icon: appStateSettings["outlinedIcons"]
          ? Icons.event_available_outlined
          : Icons.event_available_rounded,
      initial: appStateSettings["markAsPaidOnOriginalDay"].toString(),
      items: ["false", "true"],
      onChanged: (value) async {
        updateSettings(
            "markAsPaidOnOriginalDay", value == "true" ? true : false,
            updateGlobalState: false);
      },
      getLabel: (item) {
        if (item == "false") return "current-date".tr().capitalizeFirst;
        if (item == "true") return "transaction-date".tr().capitalizeFirst;
      },
    );
  }
}

class UpcomingOverdueSettings extends StatelessWidget {
  const UpcomingOverdueSettings({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AutoPayUpcomingSetting(),
        AutoPayRepetitiveSetting(),
        AutoPaySubscriptionsSetting(),
        AutoPaySettingDescription(),
      ],
    );
  }
}

class AutoPaySettingDescription extends StatelessWidget {
  const AutoPaySettingDescription({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(
          top: 13, bottom: 3, start: 25, end: 25),
      child: TextFont(
        text: "auto-pay-description".tr(),
        fontSize: 14,
        textColor: getColor(context, "textLight"),
        textAlign: TextAlign.center,
        maxLines: 5,
      ),
    );
  }
}
