import 'package:budget/pocketsafe/features.dart' show psOn;
import 'package:budget/pocketsafe/analysis.dart' show perMonthNeeded, monthsUntil;
import 'package:budget/pocketsafe/people.dart' show SharedBadge, psIsPersonDebt, psLoanLabel, psShowTotal;
import 'package:budget/pocketsafe/negativeRed.dart';
import 'package:budget/pocketsafe/cardColours.dart';
import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addObjectivePage.dart';
import 'package:budget/pages/editObjectivesPage.dart';
import 'package:budget/pages/objectivePage.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/pocketsafe/goalPages.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/widgets/fab.dart';
import 'package:budget/widgets/fadeIn.dart';
import 'package:budget/struct/randomConstants.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/budgetContainer.dart';
import 'package:budget/widgets/categoryIcon.dart';
import 'package:budget/widgets/editRowEntry.dart';
import 'package:budget/widgets/navigationSidebar.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/openContainerNavigation.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart'
    hide SliverReorderableList, ReorderableDelayedDragStartListener;
import 'package:provider/provider.dart';
import 'addButton.dart';

// This defines what a difference only loan can be
bool getIsDifferenceOnlyLoan(Objective objective) {
  return objective.amount == -1 &&
      objective.type == ObjectiveType.loan &&
      appStateSettings["longTermLoansDifferenceFeature"] == true;
}

// negative to collect / you are owed
// positive to pay back / you owe
double getDifferenceOfLoan(
    Objective objective, double totalAmount, double objectiveAmount) {
  return objective.income
      ? totalAmount - objectiveAmount
      : objectiveAmount - totalAmount;
}

class ObjectivesListPage extends StatefulWidget {
  const ObjectivesListPage({required this.backButton, Key? key})
      : super(key: key);
  final bool backButton;

  @override
  State<ObjectivesListPage> createState() => ObjectivesListPageState();
}

class ObjectivesListPageState extends State<ObjectivesListPage> {
  GlobalKey<PageFrameworkState> pageState = GlobalKey();

  void scrollToTop() {
    pageState.currentState?.scrollToTop();
  }

  @override
  Widget build(BuildContext context) {
    return PageFramework(
      key: pageState,
      dragDownToDismiss: true,
      title: "goals".tr(),
      backButton: widget.backButton,
      floatingActionButton: AnimateFABDelayed(
        fab: AddFAB(
          tooltip: "add-goal".tr(),
          openPage: AddObjectivePage(routesToPopAfterDelete: RoutesToPopAfterDelete.None),
        ),
      ),
      horizontalPaddingConstrained: enableDoubleColumn(context) == false,
      actions: [
        IconButton(
          padding: EdgeInsetsDirectional.all(15),
          tooltip: "edit-goals".tr(),
          onPressed: () {
            pushRoute(
              context,
              EditObjectivesPage(objectiveType: ObjectiveType.goal),
            );
          },
          icon: Icon(
            appStateSettings["outlinedIcons"]
                ? Icons.edit_outlined
                : Icons.edit_rounded,
            color: Theme.of(context).colorScheme.onSecondaryContainer,
          ),
        ),
      ],
      slivers: [
        SliverToBoxAdapter(child: GoalsBody()),
        SliverToBoxAdapter(child: SizedBox(height: 90)),
      ],
    );
  }
}

class ObjectiveContainer extends StatelessWidget {
  const ObjectiveContainer({
    required this.objective,
    required this.index,
    this.forcedTotalAmount,
    this.forcedNumberTransactions,
    this.forceAndroidBubbleDesign = false, //forced on the homepage
    this.demoObjective = false,
    this.isGridView,
    super.key,
  });
  final Objective objective;
  final int index;
  final double? forcedTotalAmount;
  final int? forcedNumberTransactions;
  final bool forceAndroidBubbleDesign;
  final bool demoObjective;
  final bool? isGridView;

  @override
  Widget build(BuildContext context) {
    double borderRadius =
        getPlatform() == PlatformOS.isIOS && forceAndroidBubbleDesign == false
            ? 0
            : 20;
    Color containerColor =
        getPlatform() == PlatformOS.isIOS && forceAndroidBubbleDesign == false
            ? Theme.of(context).colorScheme.background
            : psCardBg(context, key: "objective:${objective.objectivePk}");
    EdgeInsetsDirectional containerPadding = EdgeInsetsDirectional.only(
      start:
          getPlatform() == PlatformOS.isIOS && forceAndroidBubbleDesign == false
              ? 23
              : 30,
      end:
          getPlatform() == PlatformOS.isIOS && forceAndroidBubbleDesign == false
              ? 23
              : 20,
    );
    Widget child = WatchTotalAndAmountOfObjective(
      objective: objective,
      builder: (objectiveAmount, totalAmount, percentageTowardsGoal) {
        if (forcedTotalAmount != null) {
          totalAmount = forcedTotalAmount ?? totalAmount;
          percentageTowardsGoal = (forcedTotalAmount ?? 0) / objectiveAmount;
        }

        return Container(
          decoration: BoxDecoration(
            boxShadow: getPlatform() == PlatformOS.isIOS &&
                    forceAndroidBubbleDesign == false
                ? []
                : boxShadowCheck(boxShadowGeneral(context)),
          ),
          child: OpenContainerNavigation(
            openPage: ObjectivePage(objectivePk: objective.objectivePk),
            borderRadius: borderRadius,
            closedColor: containerColor,
            button: (openContainer()) {
              return Tappable(
                onLongPress: () {
                  pushRoute(
                    context,
                    AddObjectivePage(
                      routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                      objective: objective,
                    ),
                  );
                },
                color: containerColor,
                onTap: () {
                  openContainer();
                },
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    top: 18,
                    bottom: 23,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Padding(
                        padding: containerPadding,
                        child: Column(children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TextFont(
                                      text: objective.name,
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                      marquee: true, // PocketSafe: one line, so cards side by side match
                                    ),
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Padding(
                                            padding: const EdgeInsetsDirectional
                                                .only(end: 3),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsetsDirectional
                                                      .only(bottom: 3),
                                              child:
                                                  Builder(builder: (context) {
                                                String content =
                                                    getWordedDateShortMore(
                                                  objective.dateCreated,
                                                  includeYear: objective
                                                          .dateCreated.year !=
                                                      DateTime.now().year,
                                                );
                                                if (objective.endDate != null) {
                                                  content = getObjectiveStatus(
                                                    context,
                                                    objective,
                                                    totalAmount,
                                                    percentageTowardsGoal,
                                                    objectiveAmount,
                                                  );
                                                }
                                                return TextFont(
                                                  text: content,
                                                  fontSize: 15,
                                                  textColor:
                                                      getColor(context, "black")
                                                          .withOpacity(0.65),
                                                  maxLines: 1,
                                                );
                                              }),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              // PocketSafe: who it's shared with (or, for a loan, the person it's linked to)
                              SharedBadge(
                                  type: objective.type == ObjectiveType.loan ? "loan" : "goal",
                                  pk: objective.objectivePk),
                              SizedBox(width: 5),
                              CategoryIcon(
                                categoryPk: "-1",
                                category: TransactionCategory(
                                  categoryPk: "-1",
                                  name: "",
                                  dateCreated: DateTime.now(),
                                  dateTimeModified: null,
                                  order: 0,
                                  income: false,
                                  iconName: objective.iconName,
                                  colour: objective.colour,
                                  emojiIconName: objective.emojiIconName,
                                ),
                                size: 30,
                                sizePadding: 20,
                                borderRadius: 100,
                                canEditByLongPress: false,
                                margin: EdgeInsetsDirectional.zero,
                              ),
                            ],
                          ),
                          SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Flexible(
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    if (constraints.maxWidth <= 73) {
                                      return SizedBox.shrink();
                                    }
                                    return StreamBuilder<int?>(
                                      stream: database
                                          .getTotalCountOfTransactionsInObjective(
                                              objective.objectivePk)
                                          .$1,
                                      builder: (context, snapshot) {
                                        int numberTransactions =
                                            forcedNumberTransactions ??
                                                snapshot.data ??
                                                0;
                                        return Padding(
                                          padding:
                                              const EdgeInsetsDirectional.only(
                                                  bottom: 2, end: 8),
                                          // PocketSafe: shrink a little instead of cutting "transactio…"
                                          child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: AlignmentDirectional.centerStart,
                                          child: TextFont(
                                            textAlign: TextAlign.start,
                                            text: (objective.type ==
                                                    ObjectiveType.loan
                                                ? psLoanLabel(objective)
                                                : (numberTransactions
                                                        .toString() +
                                                    " " +
                                                    (numberTransactions == 1
                                                        ? "transaction"
                                                            .tr()
                                                            .toLowerCase()
                                                        : "transactions"
                                                            .tr()
                                                            .toLowerCase()))),
                                            fontSize: 15,
                                            textColor:
                                                getColor(context, "black")
                                                    .withOpacity(0.65),
                                          )),
                                        );
                                      },
                                    );
                                  },
                                ),
                              ),
                              Builder(builder: (context) {
                                String amountSpentLabel =
                                    getObjectiveAmountSpentLabel(
                                  context: context,
                                  showTotalSpent: psShowTotal(objective),
                                  objectiveAmount: objectiveAmount,
                                  totalAmount: totalAmount,
                                  objective: objective,
                                );
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    TextFont(
                                      fontWeight: FontWeight.bold,
                                      text: amountSpentLabel,
                                      fontSize: 24,
                                      textColor: psAmountColour(context, totalAmount, objective.type ==
                                              ObjectiveType.loan
                                          ? totalAmount >= objectiveAmount
                                              ? getColor(context, "black")
                                              : objective.income
                                                  ? getColor(
                                                      context, "unPaidUpcoming")
                                                  : getColor(
                                                      context, "unPaidOverdue")
                                          : totalAmount >= objectiveAmount
                                              ? getColor(
                                                  context, "incomeAmount")
                                              : getColor(context, "black")),
                                    ),
                                    Padding(
                                      padding: const EdgeInsetsDirectional.only(
                                          bottom: 2),
                                      child: TextFont(
                                        text: objectiveRemainingAmountText(
                                          showTotalSpent: psShowTotal(objective),
                                          objectiveAmount: objectiveAmount,
                                          totalAmount: totalAmount,
                                          context: context,
                                        ),
                                        fontSize: 15,
                                        textColor: getColor(context, "black")
                                            .withOpacity(0.3),
                                      ),
                                    ),
                                  ],
                                );
                              }),
                            ],
                          ),
                          SizedBox(height: 8),
                        ]),
                      ),
                      Padding(
                        padding: objective.endDate == null
                            ? containerPadding
                            : const EdgeInsetsDirectional.symmetric(
                                horizontal: 15),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (objective.endDate != null)
                              Padding(
                                padding:
                                    const EdgeInsetsDirectional.only(end: 7),
                                child: TextFont(
                                  textAlign: TextAlign.center,
                                  text: getWordedDateShort(
                                    objective.dateCreated,
                                    includeYear: objective.dateCreated.year !=
                                        DateTime.now().year,
                                  ),
                                  fontSize: 12,
                                  textColor: getColor(context, "black")
                                      .withOpacity(0.3),
                                ),
                              ),
                            Expanded(
                              child: BudgetProgress(
                                color: HexColor(
                                  objective.colour,
                                  defaultColor:
                                      Theme.of(context).colorScheme.primary,
                                ),
                                ghostPercent: 0,
                                percent: percentageTowardsGoal * 100,
                                todayPercent: -1,
                                showToday: false,
                                yourPercent: 0,
                                padding: EdgeInsetsDirectional.zero,
                                enableShake: false,
                                backgroundColor: (getPlatform() ==
                                                PlatformOS.isIOS &&
                                            forceAndroidBubbleDesign ==
                                                false) ||
                                        appStateSettings["materialYou"] == false
                                    ? null
                                    : Theme.of(context)
                                        .colorScheme
                                        .secondaryContainer,
                              ),
                            ),
                            if (objective.endDate != null)
                              Padding(
                                padding:
                                    const EdgeInsetsDirectional.only(start: 7),
                                child: TextFont(
                                  textAlign: TextAlign.center,
                                  text: getWordedDateShort(
                                    objective.endDate!,
                                    includeYear: objective.endDate?.year !=
                                        DateTime.now().year,
                                  ),
                                  fontSize: 12,
                                  textColor: getColor(context, "black")
                                      .withOpacity(0.3),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
    if (demoObjective) {
      return IgnorePointer(
        child: Opacity(
          opacity: 0.25,
          child: ClipRRect(
            borderRadius: BorderRadiusDirectional.circular(0),
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(
                Colors.grey,
                BlendMode.saturation,
              ),
              child: child,
            ),
          ),
        ),
      );
    } else {
      return AddTopAndBottomBorderIfIOS(
        enabled: getPlatform() == PlatformOS.isIOS,
        child: child,
      );
    }
  }
}

class ObjectiveContainerDifferenceLoan extends StatelessWidget {
  const ObjectiveContainerDifferenceLoan({
    required this.objective,
    required this.index,
    this.forceAndroidBubbleDesign = false, //forced on the homepage
    this.rowEntry = false,
    super.key,
  });
  final Objective objective;
  final int index;
  final bool forceAndroidBubbleDesign;
  final bool rowEntry;

  @override
  Widget build(BuildContext context) {
    double borderRadius = rowEntry ||
            (getPlatform() == PlatformOS.isIOS &&
                forceAndroidBubbleDesign == false)
        ? 0
        : 20;
    Color containerColor =
        getPlatform() == PlatformOS.isIOS && forceAndroidBubbleDesign == false
            ? Theme.of(context).colorScheme.background
            : psCardBg(context, key: "objective:${objective.objectivePk}");
    Widget child = WatchTotalAndAmountOfObjective(
      objective: objective,
      builder: (objectiveAmount, totalAmount, percentageTowardsGoal) {
        String amountSpentLabel = getObjectiveAmountSpentLabel(
          objective: objective,
          context: context,
          showTotalSpent: appStateSettings["showTotalSpentForObjective"],
          objectiveAmount: objectiveAmount,
          totalAmount: totalAmount,
        );
        return Container(
          decoration: BoxDecoration(
            boxShadow: rowEntry ||
                    (getPlatform() == PlatformOS.isIOS &&
                        forceAndroidBubbleDesign == false)
                ? []
                : boxShadowCheck(boxShadowGeneral(context)),
          ),
          child: OpenContainerNavigation(
            openPage: ObjectivePage(objectivePk: objective.objectivePk),
            borderRadius: borderRadius,
            closedColor: containerColor,
            button: (openContainer()) {
              return Tappable(
                onLongPress: () {
                  pushRoute(
                    context,
                    AddObjectivePage(
                      routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                      objective: objective,
                    ),
                  );
                },
                color: containerColor,
                onTap: () {
                  openContainer();
                },
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    top: rowEntry ? 7 : 10,
                    bottom: rowEntry ? 7 : 10,
                    start: 15,
                    end: 20,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Row(
                          children: [
                            CategoryIcon(
                              categoryPk: "-1",
                              category: TransactionCategory(
                                categoryPk: "-1",
                                name: "",
                                dateCreated: DateTime.now(),
                                dateTimeModified: null,
                                order: 0,
                                income: false,
                                iconName: objective.iconName,
                                colour: objective.colour,
                                emojiIconName: objective.emojiIconName,
                              ),
                              size: 30,
                              sizePadding: 20,
                              borderRadius: 100,
                              canEditByLongPress: false,
                              margin: EdgeInsetsDirectional.zero,
                            ),
                            SizedBox(width: 10),
                            Flexible(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextFont(
                                    text: objective.name,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  SizedBox(height: 1),
                                  StreamBuilder<int?>(
                                    stream: database
                                        .getTotalCountOfTransactionsInObjective(
                                            objective.objectivePk)
                                        .$1,
                                    builder: (context, snapshot) {
                                      int numberTransactions =
                                          snapshot.data ?? 0;
                                      return TextFont(
                                        textAlign: TextAlign.start,
                                        text: numberTransactions.toString() +
                                            " " +
                                            (numberTransactions == 1
                                                ? "transaction"
                                                    .tr()
                                                    .toLowerCase()
                                                : "transactions"
                                                    .tr()
                                                    .toLowerCase()),
                                        fontSize: 14,
                                        textColor: getColor(context, "black")
                                            .withOpacity(0.65),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          TextFont(
                            fontWeight: FontWeight.bold,
                            text: amountSpentLabel,
                            fontSize: 20,
                            textColor: percentageTowardsGoal == 1
                                ? getColor(context, "black")
                                : getDifferenceOfLoan(
                                          objective,
                                          totalAmount,
                                          objectiveAmount,
                                        ) <
                                        0
                                    ? getColor(
                                        context,
                                        "unPaidUpcoming",
                                      )
                                    : getColor(
                                        context,
                                        "unPaidOverdue",
                                      ),
                          ),
                          SizedBox(height: 1),
                          Padding(
                            padding:
                                const EdgeInsetsDirectional.only(bottom: 2),
                            child: TextFont(
                              textAlign: TextAlign.end,
                              text: percentageTowardsGoal == 1
                                  ? "settled".tr().capitalizeFirst
                                  : (getDifferenceOfLoan(objective, totalAmount,
                                                  objectiveAmount) >
                                              0
                                          ? "to-pay".tr()
                                          : "to-collect".tr())
                                      .capitalizeFirst,
                              fontSize: 14,
                              textColor:
                                  getColor(context, "black").withOpacity(0.65),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
    return child;
  }
}

String getObjectiveStatus(BuildContext context, Objective objective,
    double totalAmount, double percentageTowardsGoal, double objectiveAmount,
    {bool addSpendingSavingIndication = false}) {
  String content;
  if (objective.endDate == null) return "";
  int remainingDays =
      objective.endDate!.difference(DateTime.now().justDay()).inDays + 1;
  double amount = ((totalAmount - objectiveAmount) / remainingDays) * -1;
  if (percentageTowardsGoal >= 1) {
    content = objective.type == ObjectiveType.loan
        ? "loan-accomplished".tr()
        : "goal-reached".tr();
  } else if (remainingDays <= 0) {
    content = objective.type == ObjectiveType.loan
        ? "loan-overdue".tr()
        : "goal-overdue".tr();
  } else {
    content = (addSpendingSavingIndication
            ? (objective.income
                ? (objective.type == ObjectiveType.loan
                        ? "collect".tr()
                        : "save".tr()) +
                    " "
                : (objective.type == ObjectiveType.loan
                        ? "pay".tr()
                        : "spend".tr()) +
                    " ")
            : "") +
        // PocketSafe: far-off dates read better per month
        (psOn("goalMonthly") && remainingDays >= 60
            ? "ps-goal-per-month".tr(namedArgs: {
                "amount": convertToMoney(Provider.of<AllWallets>(context),
                    (perMonthNeeded(objectiveAmount.abs(), totalAmount.abs(), objective.endDate!, DateTime.now()) ?? 0)),
                "n": monthsUntil(objective.endDate!, DateTime.now()).toString(),
              })
            : convertToMoney(Provider.of<AllWallets>(context), amount.abs()) +
        "/" +
        "day".tr() +
        " " +
        "for".tr() +
        " " +
        remainingDays.toString() +
        " " +
        (remainingDays == 1 ? "day".tr() : "days".tr()));
  }
  return content;
}

String getObjectiveAmountSpentLabel({
  required BuildContext context,
  required Objective objective,
  required bool showTotalSpent,
  required double objectiveAmount,
  required double totalAmount,
}) {
  double amountSpent =
      showTotalSpent ? totalAmount : (objectiveAmount - totalAmount);
  if (getIsDifferenceOnlyLoan(objective)) {
    amountSpent =
        getDifferenceOfLoan(objective, totalAmount, objectiveAmount).abs();
  } else if (showTotalSpent == false && totalAmount > objectiveAmount) {
    amountSpent = amountSpent.abs();
  }
  String amountSpentLabel = convertToMoney(
    Provider.of<AllWallets>(context),
    amountSpent,
  );
  return amountSpentLabel;
}

class WatchTotalAndAmountOfObjective extends StatelessWidget {
  const WatchTotalAndAmountOfObjective(
      {required this.objective, required this.builder, super.key});
  final Objective objective;
  final Widget Function(double objectiveAmount, double totalAmount,
      double percentageTowardsGoal) builder;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<double?>(
      stream: database.watchTotalTowardsObjective(
          Provider.of<AllWallets>(context), objective),
      builder: (context, snapshot) {
        if (objective.type == ObjectiveType.loan) {
          return StreamBuilder<double?>(
            stream: database.watchTotalAmountObjectiveLoan(
                Provider.of<AllWallets>(context, listen: true), objective),
            builder: (context, snapshotAmount) {
              double objectiveAmount = (snapshotAmount.data ?? 0);
              if (getIsDifferenceOnlyLoan(objective) == false) {
                double objectiveAmountConverted = objective.amount *
                    amountRatioToPrimaryCurrency(
                      Provider.of<AllWallets>(context),
                      Provider.of<AllWallets>(context)
                          .indexedByPk[objective.walletFk]
                          ?.currency,
                    );
                objectiveAmount = objectiveAmount +
                    (objectiveAmountConverted * (objective.income ? -1 : 1));
              }
              double totalAmount =
                  ((snapshot.data ?? 0) - (snapshotAmount.data ?? 0)) * -1;
              double percentageTowardsGoal =
                  objectiveAmount == 0 ? 0 : totalAmount / objectiveAmount;
              percentageTowardsGoal = absoluteZero(percentageTowardsGoal);
              if (getIsDifferenceOnlyLoan(objective)) {
                int numberDecimals = Provider.of<AllWallets>(context)
                        .indexedByPk[appStateSettings["selectedWalletPk"]]
                        ?.decimals ??
                    2;
                if ((double.tryParse(getDifferenceOfLoan(
                                objective, totalAmount, objectiveAmount)
                            .abs()
                            .toStringAsFixed(numberDecimals)) ==
                        0) &&
                    snapshot.hasData &&
                    snapshotAmount.hasData)
                  percentageTowardsGoal = 1;
                else
                  percentageTowardsGoal = 0;
              }
              return builder(
                  objectiveAmount * (objective.income ? -1 : 1),
                  totalAmount * (objective.income ? -1 : 1),
                  percentageTowardsGoal);
            },
          );
        } else {
          double objectiveAmount = objectiveAmountToPrimaryCurrency(
              Provider.of<AllWallets>(context, listen: true), objective);
          double totalAmount = snapshot.data ?? 0;
          if (objective.income == false) totalAmount = totalAmount * -1;
          double percentageTowardsGoal =
              objectiveAmount == 0 ? 0 : totalAmount / objectiveAmount;
          percentageTowardsGoal = absoluteZero(percentageTowardsGoal);
          return builder(objectiveAmount, totalAmount, percentageTowardsGoal);
        }
      },
    );
  }
}
