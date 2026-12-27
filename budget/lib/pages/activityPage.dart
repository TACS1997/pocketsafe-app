import 'dart:convert';
import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart' hide AppSettings;
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/dateDivider.dart';
import 'package:budget/widgets/fab.dart';
import 'package:budget/widgets/fadeIn.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/noResults.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/selectedTransactionsAppBar.dart';
import 'package:provider/provider.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/transactionEntry/transactionEntry.dart';
import 'package:budget/widgets/transactionEntry/transactionLabel.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:budget/functions.dart';

List<MapEntry<String, Transaction>> recentlyDeletedTransactions = [];

void addTransactionToRecentlyDeleted(Transaction transaction,
    {bool save = true}) {
  while (recentlyDeletedTransactions.length >= 50) {
    recentlyDeletedTransactions.removeAt(0);
  }
  recentlyDeletedTransactions
      .add(MapEntry(transaction.transactionPk, transaction));
  if (save) saveRecentlyDeletedTransactions();
}

Transaction? getTransactionFromRecentlyDeleted(String transactionPk) {
  for (final entry in recentlyDeletedTransactions) {
    if (entry.key == transactionPk) {
      return entry.value;
    }
  }
  return null;
}

Future<void> saveRecentlyDeletedTransactions() async {
  List<Map<String, dynamic>> encodedData = recentlyDeletedTransactions
      .map((entry) => {
            'key': entry.key,
            'value': entry.value.toJson(),
          })
      .toList();
  String jsonString = jsonEncode(encodedData);
  print(jsonString);
  await sharedPreferences.setString("recentlyDeletedTransactions", jsonString);
}

Future<void> loadRecentlyDeletedTransactions() async {
  String? jsonString =
      sharedPreferences.getString("recentlyDeletedTransactions");

  if (jsonString != null) {
    try {
      List<dynamic> decodedData = jsonDecode(jsonString);
      recentlyDeletedTransactions = decodedData
          .map((entry) => MapEntry<String, Transaction>(
                entry['key'] as String,
                Transaction.fromJson(entry['value'] as Map<String, dynamic>),
              ))
          .toList();
    } catch (e) {
      print("Error loading recently deleted transactions: " + e.toString());
    }
  }
}

/// PocketSafe: puts deleted transactions back at once (the "Undo" on the deleted snackbar).
Future psUndoDelete(List<Transaction> transactions) async {
  for (final t in transactions) {
    await database.createOrUpdateTransaction(t);
    final logs = await (database.select(database.deleteLogs)..where((l) => l.entryPk.equals(t.transactionPk))).get();
    for (final l in logs) await database.deleteDeleteLog(l.deleteLogPk);
  }
  openSnackbar(SnackbarMessage(title: "transaction-restored".tr(), icon: Icons.restore_page_rounded));
}

void restoreTransaction(
    BuildContext context, DeleteLog deleteLog, Transaction transaction) async {
  if (await database.getCategoryInstanceOrNull(transaction.categoryFk) ==
      null) {
    openPopup(
      context,
      title: "category-not-available".tr(),
      description: "the-original-category-has-been-deleted".tr(),
      onSubmitLabel: "ok".tr(),
      onSubmit: () async {
        popRoute(context);
      },
      icon: appStateSettings["outlinedIcons"]
          ? Icons.search_off_outlined
          : Icons.search_off_rounded,
    );
  } else {
    String transactionLabel = await getTransactionLabel(transaction);
    openPopup(
      context,
      title: "restore-transaction".tr(),
      subtitle: transactionLabel,
      onCancelLabel: "cancel".tr(),
      onCancel: () => popRoute(context),
      onSubmitLabel: "restore".tr(),
      icon: appStateSettings["outlinedIcons"]
          ? Icons.restore_page_outlined
          : Icons.restore_page_rounded,
      onSubmit: () async {
        try {
          await database.createOrUpdateTransaction(transaction);
          await database.deleteDeleteLog(deleteLog.deleteLogPk);
          openSnackbar(
            SnackbarMessage(
              title: "transaction-restored".tr(),
              description: transactionLabel,
              icon: appStateSettings["outlinedIcons"]
                  ? Icons.restore_page_outlined
                  : Icons.restore_page_rounded,
            ),
          );
        } catch (e) {
          openSnackbar(
            SnackbarMessage(
              title: "error-restoring".tr(),
              description: e.toString(),
              icon: appStateSettings["outlinedIcons"]
                  ? Icons.warning_outlined
                  : Icons.warning_rounded,
            ),
          );
        }

        popRoute(context);
      },
    );
  }
}

class ActivityPage extends StatefulWidget {
  const ActivityPage({this.deletedOnly = false, super.key});
  final bool deletedOnly; // PocketSafe: the "Deleted transactions" page, each one can be restored

  @override
  State<ActivityPage> createState() => ActivityPageState();
}

class ActivityPageState extends State<ActivityPage> {
  GlobalKey<PageFrameworkState> pageState = GlobalKey();
  String pageId = "ActivityLog";
  late bool deletedOnly = widget.deletedOnly;

  void scrollToTop() {
    pageState.currentState?.scrollToTop();
  }

  @override
  Widget build(BuildContext context) {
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
        dragDownToDismiss: true,
        title: "activity-log".tr(),
        listID: pageId,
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
              padding: EdgeInsets.symmetric(horizontal: getHorizontalPaddingConstrained(context)),
              child: LivroTags(["all".tr(), "deleted-transactions".tr()],
                  selected: {deletedOnly ? 1 : 0}, onTap: (i) => setState(() => deletedOnly = i == 1)),
            ),
          ),
          StreamBuilder<List<TransactionActivityLog>>(
            stream: deletedOnly
                ? Stream.value(<TransactionActivityLog>[])
                : database.watchAllTransactionActivityLog(limit: 30),
            builder: (context, snapshot1) {
              return Container(
                child: StreamBuilder<List<TransactionActivityLog>>(
                  stream:
                      database.watchAllTransactionDeleteActivityLog(limit: deletedOnly ? 50 : 30),
                  builder: (context, snapshot2) {
                    // print(snapshot1.data);
                    // print(snapshot2.data);
                    if (snapshot1.hasData == false &&
                        snapshot2.hasData == false) {
                      return SliverToBoxAdapter();
                    }
                    List<TransactionActivityLog> activityLogList = [
                      ...(snapshot1.data ?? []),
                      ...(snapshot2.data ?? [])
                    ]..sort((a, b) => b.dateTime.compareTo(a.dateTime));
                    if (activityLogList.length <= 0) {
                      return SliverToBoxAdapter(
                        child: Center(
                          child:
                              NoResults(message: "no-transactions-found".tr()),
                        ),
                      );
                    }
                    final deleted = activityLogList.where((l) => l.deleteLog != null).toList();
                    final shown = deletedOnly ? deleted : activityLogList;
                    String clock(DateTime d) => getWordedTime(context.locale.toString(), d);
                    return SliverList(
                      delegate: SliverChildBuilderDelegate(
                        childCount: shown.length,
                        (BuildContext context, int index) {
                          final item = shown[index];
                          final transaction = item.transaction;
                          final with_ = item.transactionWithCategory;
                          final muted = getColor(context, "textLight");
                          final wasDeleted = item.deleteLog != null;
                          final when = (wasDeleted ? "ps-act-deleted" : "ps-act-changed").tr(namedArgs: {"time": clock(item.dateTime)});
                          void restore() => restoreTransaction(context, item.deleteLog!, transaction!);
                          return Padding(
                            key: ValueKey((transaction?.transactionPk ?? "") + (item.deleteLog?.deleteLogPk ?? "")),
                            padding: EdgeInsetsDirectional.symmetric(horizontal: wasDeleted || transaction == null ? getHorizontalPaddingConstrained(context) : 0),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              if (index == 0 || shown[index - 1].dateTime.justDay() != item.dateTime.justDay()) DateDivider(date: item.dateTime),
                              if (transaction == null)
                                LivroRow(title: "transaction-no-longer-available".tr(), titleColour: muted, sub: when)
                              else if (wasDeleted)
                                InkWell(
                                  onTap: restore,
                                  child: Container(
                                    margin: livroSide,
                                    constraints: const BoxConstraints(minHeight: 60),
                                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "dividerColor")))),
                                    child: Row(children: [
                                      Expanded(
                                        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                                          Text(
                                            transaction.name.trim() != "" ? transaction.name : (with_?.category.name ?? ""),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                fontFamily: appStateSettings["font"], fontFamilyFallback: ["Inter"], fontSize: 16, color: muted, decoration: TextDecoration.lineThrough, decorationColor: muted),
                                          ),
                                          TextFont(
                                            text: "$when, ${getWordedDateShortMore(transaction.dateCreated)}, ${convertToMoney(Provider.of<AllWallets>(context), transaction.amount, currencyKey: Provider.of<AllWallets>(context).indexedByPk[transaction.walletFk]?.currency)}",
                                            fontSize: 13,
                                            textColor: muted,
                                            maxLines: 2,
                                          ),
                                        ]),
                                      ),
                                      SizedBox(width: 10),
                                      LivroButton("restore".tr(), filled: false, onTap: restore),
                                    ]),
                                  ),
                                )
                              else ...[
                                Padding(
                                  padding: EdgeInsetsDirectional.fromSTEB(getHorizontalPaddingConstrained(context) + 16, 8, 16, 0),
                                  child: TextFont(text: when, fontSize: 13, textColor: muted),
                                ),
                                TransactionEntry(
                                  openPage: AddTransactionPage(transaction: transaction, routesToPopAfterDelete: RoutesToPopAfterDelete.One),
                                  transaction: transaction,
                                  category: with_?.category,
                                  subCategory: with_?.subCategory,
                                  budget: with_?.budget,
                                  objective: with_?.objective,
                                  objectiveLoan: with_?.objectiveLoan,
                                  listID: pageId,
                                ),
                              ],
                            ]),
                          );
                        },
                      ),
                    );
                  },
                ),
              );
            },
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
