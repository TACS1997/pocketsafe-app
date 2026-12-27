import 'package:budget/pocketsafe/people.dart' show psCountsDown, psShowTotal;
import 'package:budget/pocketsafe/splitSync.dart' show SplitLinesList;
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addObjectivePage.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/objectivesListPage.dart';
import 'package:budget/pages/transactionFilters.dart';
import 'package:budget/pocketsafe/goalPages.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/animatedCircularProgress.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/categoryIcon.dart';
import 'package:budget/widgets/dropdownSelect.dart';
import 'package:budget/widgets/extraInfoBoxes.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/selectCategoryImage.dart';
import 'package:budget/widgets/selectedTransactionsAppBar.dart';
import 'package:budget/widgets/fab.dart';
import 'package:budget/widgets/fadeIn.dart';
import 'package:budget/widgets/navigationSidebar.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/transactionEntries.dart';
import 'package:budget/widgets/transactionEntry/transactionEntry.dart';
import 'package:drift/drift.dart' show Value;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:budget/colors.dart';
import 'package:provider/provider.dart';
import 'package:budget/widgets/countNumber.dart';
import 'package:confetti/confetti.dart';

class ObjectivePage extends StatelessWidget {
  const ObjectivePage({
    super.key,
    required this.objectivePk,
  });
  final String objectivePk;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Objective>(
        stream: database.getObjective(objectivePk),
        builder: (context, snapshot) {
          if (snapshot.hasData) {
            Color? accentColor = HexColor(snapshot.data?.colour);
            return CustomColorTheme(
              accentColor: snapshot.data?.colour == null ? null : accentColor,
              child: _ObjectivePageContent(
                objective: snapshot.data!,
              ),
            );
          }
          return SizedBox.shrink();
        });
  }
}

class _ObjectivePageContent extends StatefulWidget {
  const _ObjectivePageContent({
    Key? key,
    required this.objective,
  }) : super(key: key);

  final Objective objective;

  @override
  State<_ObjectivePageContent> createState() => _ObjectivePageContentState();
}

class _ObjectivePageContentState extends State<_ObjectivePageContent> {
  final ConfettiController confettiController = ConfettiController();
  bool hasPlayedConfetti = false;

  @override
  void initState() {
    confettiController.addListener(confettiListener);
    super.initState();
  }

  @override
  void dispose() {
    confettiController.dispose();
    super.dispose();
  }

  confettiListener() {
    if (mounted &&
        confettiController.state == ConfettiControllerState.playing) {
      Future.delayed(Duration(milliseconds: 2000), () {
        if (mounted) confettiController.stop();
      });
    }
  }

  openSelectIconPopup() {
    openBottomSheet(
      context,
      PopupFramework(
        title: "select-icon".tr(),
        child: SelectCategoryImage(
          setSelectedImage: (String? selection) async {
            String? selectedIcon =
                (selection ?? "").replaceFirst("assets/categories/", "");
            Objective newObjective = widget.objective.copyWith(
              iconName: Value(selectedIcon),
              emojiIconName: Value(null),
            );
            await database.createOrUpdateObjective(
              newObjective,
            );
          },
          setSelectedEmoji: (String? selection) async {
            Objective newObjective = widget.objective.copyWith(
              iconName: Value(null),
              emojiIconName: Value(selection),
            );
            await database.createOrUpdateObjective(
              newObjective,
            );
            print(newObjective);
          },
          selectedImage:
              "assets/categories/" + widget.objective.iconName.toString(),
          setSelectedTitle: (String? titleRecommendation) {},
        ),
      ),
      showScrollbar: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget numberTransactionsWidget = StreamBuilder<int?>(
      stream: database
          .getTotalCountOfTransactionsInObjective(widget.objective.objectivePk)
          .$1,
      builder: (context, snapshot) {
        if (snapshot.hasData && snapshot.data != null) {
          return TextFont(
            text: snapshot.data.toString(),
            fontSize: 14,
            textColor: getColor(context, "textLight"),
          );
        } else {
          return SizedBox.shrink();
        }
      },
    );
    Color? pageBackgroundColor =
        Theme.of(context).brightness == Brightness.dark &&
                appStateSettings["forceFullDarkBackground"]
            ? Colors.black
            : appStateSettings["materialYou"]
                ? dynamicPastel(context, Theme.of(context).colorScheme.primary,
                    amount: 0.92)
                : null;
    String pageId = widget.objective.objectivePk;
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
      child: Stack(
        children: [
          PageFramework(
            belowAppBarPaddingWhenCenteredTitleSmall: 0,
            subtitleAlignment: AlignmentDirectional.bottomStart,
            backgroundColor: pageBackgroundColor,
            listID: pageId,
            floatingActionButton: AnimateFABDelayed(
              fab: AddFAB(
                tooltip: "add-transaction".tr(),
                openPage: AddTransactionPage(
                  selectedObjective: widget.objective,
                  routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                  selectedIncome: widget.objective.income,
                ),
              ),
            ),
            expandedHeight: 56,
            actions: [
              CustomPopupMenuButton(
                showButtons: enableDoubleColumn(context),
                keepOutFirst: true,
                forceKeepOutFirst: true,
                items: [
                  DropdownItemMenu(
                    id: "edit-goals",
                    label: widget.objective.type == ObjectiveType.loan
                        ? "edit-loan".tr()
                        : "edit-goal".tr(),
                    icon: appStateSettings["outlinedIcons"]
                        ? Icons.edit_outlined
                        : Icons.edit_rounded,
                    action: () {
                      pushRoute(
                        context,
                        AddObjectivePage(
                          objective: widget.objective,
                          routesToPopAfterDelete: RoutesToPopAfterDelete.All,
                        ),
                      );
                    },
                  ),
                  DropdownItemMenu(
                    id: "select-icon",
                    label: "select-icon".tr(),
                    icon: Icons.emoji_emotions_outlined,
                    action: openSelectIconPopup,
                  ),
                  // Only show for loan goal
                  // if (widget.objective.type == ObjectiveType.loan &&
                  //     getIsDifferenceOnlyLoan(widget.objective) == false)
                  //   DropdownItemMenu(
                  //     id: "delete-goal",
                  //     label: widget.objective.type == ObjectiveType.loan
                  //         ? "delete-loan".tr()
                  //         : "delete-goal".tr(),
                  //     icon: appStateSettings["outlinedIcons"]
                  //         ? Icons.delete_outlined
                  //         : Icons.delete_rounded,
                  //     action: () {
                  //       deleteObjectivePopup(
                  //         context,
                  //         objective: widget.objective,
                  //         routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                  //       );
                  //     },
                  //   ),
                ],
              ),
            ],
            title: widget.objective.name,
            capitalizeTitle: false,
            textColor: getColor(context, "black"),
            dragDownToDismiss: true,
            slivers: [
              SliverToBoxAdapter(
                child: WatchTotalAndAmountOfObjective(
                  objective: widget.objective,
                  builder: (double objectiveAmount, double totalAmount,
                      double percentageTowardsGoal) {
                    if (percentageTowardsGoal >= 1 &&
                        hasPlayedConfetti == false) {
                      confettiController.play();
                      hasPlayedConfetti = true;
                    }
                    // Only play the confetti once, so leave this out
                    // else {
                    //   hasPlayedConfetti = false;
                    // }
                    return GoalPath(
                      objective: widget.objective,
                      amount: objectiveAmount,
                      total: totalAmount,
                      part: percentageTowardsGoal,
                    );
                  },
                ),
              ),
              // PocketSafe: splits that changed this loan (same list on both phones when shared)
              if (widget.objective.type == ObjectiveType.loan)
                SliverToBoxAdapter(child: SplitLinesList(loan: widget.objective)),
              SliverToBoxAdapter(child: LivroHeading("transactions".tr(), end: numberTransactionsWidget)),
              TransactionEntries(
                null,
                null,
                initialLoadLimit: 25,
                listID: pageId,
                dateDividerColor: pageBackgroundColor,
                transactionBackgroundColor: pageBackgroundColor,
                categoryTintColor: Theme.of(context).colorScheme.primary,
                searchFilters: widget.objective.type == ObjectiveType.loan
                    ? SearchFilters().copyWith(
                        objectiveLoanPks: [widget.objective.objectivePk])
                    : SearchFilters()
                        .copyWith(objectivePks: [widget.objective.objectivePk]),
                allowOpenIntoObjectiveLoanPage: false,
                showObjectivePercentage: false,
                noResultsMessage: "no-transactions-found".tr() +
                    (widget.objective.type == ObjectiveType.loan
                        ? "\n" + "add-record-using-plus-button".tr()
                        : ""),
                showNoResults: widget.objective.type == ObjectiveType.loan,
                noResultsExtraWidget:
                    widget.objective.type == ObjectiveType.goal
                        ? ExtraInfoButton(
                            onTap: () {
                              startCreatingInstallment(
                                  context: context,
                                  initialObjective: widget.objective);
                            },
                            icon: appStateSettings["outlinedIcons"]
                                ? Icons.punch_clock_outlined
                                : Icons.punch_clock_rounded,
                            text: "setup-installment-payments".tr(),
                            color: dynamicPastel(
                              context,
                              Theme.of(context).colorScheme.secondaryContainer,
                              amountLight:
                                  appStateSettings["materialYou"] ? 0.25 : 0.4,
                              amountDark:
                                  appStateSettings["materialYou"] ? 0.4 : 0.55,
                            ),
                            buttonIconColor: dynamicPastel(
                                context,
                                HexColor(widget.objective.colour,
                                    defaultColor:
                                        Theme.of(context).colorScheme.primary),
                                amount: 0.5),
                            buttonIconColorIcon: dynamicPastel(
                                context,
                                HexColor(widget.objective.colour,
                                    defaultColor:
                                        Theme.of(context).colorScheme.primary),
                                amount: 0.7,
                                inverse: true),
                          )
                        : null,
                renderType: appStateSettings["appAnimations"] !=
                        AppAnimations.all.index
                    ? TransactionEntriesRenderType.sliversNotSticky
                    : TransactionEntriesRenderType.implicitlyAnimatedSlivers,
              ),
              // Wipe all remaining pixels off - sometimes graphics artifacts are left behind
              SliverToBoxAdapter(
                child: Container(height: 1, color: pageBackgroundColor),
              ),
              SliverToBoxAdapter(child: SizedBox(height: 45))
            ],
            selectedTransactionsAppBar: SelectedTransactionsAppBar(
              pageID: pageId,
            ),
          ),
          IgnorePointer(
            child: Align(
              alignment: AlignmentDirectional.topCenter,
              child: ConfettiWidget(
                shouldLoop: true,
                confettiController: confettiController,
                gravity: 0.2,
                blastDirectionality: BlastDirectionality.explosive,
                maximumSize: Size(15, 15),
                minimumSize: Size(10, 10),
                numberOfParticles: 15,
                canvas: Size.infinite,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String objectiveRemainingAmountText({
  required bool showTotalSpent,
  required double objectiveAmount,
  required double totalAmount,
  required BuildContext context,
}) {
  String result = '';

  if (!showTotalSpent) {
    if (totalAmount > objectiveAmount) {
      result = " " + "over".tr() + " ";
    } else {
      result = " " + "remaining".tr() + " / ";
    }
  } else {
    result = " / ";
  }

  result += convertToMoney(Provider.of<AllWallets>(context), objectiveAmount);

  return result;
}
