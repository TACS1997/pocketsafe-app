import 'package:budget/widgets/button.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addBudgetPage.dart';
import 'package:budget/pages/addCategoryPage.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/categoryEntry.dart';
import 'package:budget/widgets/categoryIcon.dart';
import 'package:budget/widgets/countNumber.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/selectAmount.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:budget/colors.dart';
import 'package:provider/provider.dart';
import 'package:budget/widgets/framework/popupFramework.dart';

import 'package:budget/pages/addButton.dart';
import 'sliverStickyLabelDivider.dart';
import 'tappableTextEntry.dart';

class CategoryLimits extends StatefulWidget {
  const CategoryLimits({
    required this.budget,
    required this.isIncomeBudget,
    required this.budgetPk,
    required this.budgetLimit,
    required this.categoryFks,
    required this.categoryFksExclude,
    required this.showAddCategoryButton,
    required this.isAbsoluteSpendingLimit,
    super.key,
  });
  final Budget budget; // for what was spent in each category this period
  final bool isIncomeBudget;
  final String budgetPk;
  final List<String>? categoryFks;
  final List<String>? categoryFksExclude;
  final double budgetLimit;
  final bool showAddCategoryButton;
  final bool isAbsoluteSpendingLimit;

  @override
  State<CategoryLimits> createState() => _CategoryLimitsState();
}

class _CategoryLimitsState extends State<CategoryLimits> {
  @override
  Widget build(BuildContext context) {
    final all = Provider.of<AllWallets>(context), limit = widget.budgetLimit, absolute = widget.isAbsoluteSpendingLimit;
    return SliverPadding(
      padding: EdgeInsetsDirectional.symmetric(
          horizontal: getHorizontalPaddingConstrained(context)),
      sliver: StreamBuilder<List<TransactionCategory>>(
        stream: database.watchAllCategories(),
        builder: (context, snapshot) => !snapshot.hasData
            ? SliverToBoxAdapter(child: SizedBox.shrink())
            : SliverToBoxAdapter(
                child: WatchBudgetCategories(
                  budget: widget.budget,
                  builder: (context, spent) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    StreamBuilder<double?>(
                      stream: database.watchTotalOfCategoryLimitsInBudgetWithCategories(
                        allWallets: all,
                        budgetPk: widget.budgetPk,
                        categoryPks: widget.categoryFks,
                        categoryPksExclude: widget.categoryFksExclude,
                        isAbsoluteSpendingLimit: absolute,
                      ),
                      builder: (context, given) {
                        final v = given.data ?? 0, whole = absolute ? limit : 100.0, over = v > whole;
                        final colour = over ? getColor(context, "expenseAmount") : null;
                        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          LivroTotal("ps-limits-given".tr(), "ps-of".tr(namedArgs: {"a": limitText(all, v, absolute), "b": limitText(all, whole, absolute)}), colour: colour),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                            child: TextFont(
                              text: "${limitText(all, (whole - v).abs(), absolute)} ${(over ? "over" : "remaining").tr().toLowerCase()}",
                              fontSize: 14,
                              textAlign: TextAlign.end,
                              textColor: colour ?? getColor(context, "textLight"),
                            ),
                          ),
                        ]);
                      },
                    ),
                    for (TransactionCategory category in snapshot.data!)
                      if (database.isInCategoryCheck(category.categoryPk, widget.categoryFks, widget.categoryFksExclude))
                        StreamBuilder<CategoryBudgetLimit?>(
                          key: ValueKey(category.categoryPk),
                          stream: database.getCategoryLimit(widget.budgetPk, category.categoryPk).$1,
                          builder: (context, snapshot) => CategoryLimitEntry(
                            category: category,
                            spent: spent,
                            budgetLimit: limit,
                            categoryLimit: snapshot.data,
                            budgetPk: widget.budgetPk,
                            categoryFks: widget.categoryFks,
                            categoryFksExclude: widget.categoryFksExclude,
                            isAbsoluteSpendingLimit: absolute,
                          ),
                        ),
                    if (widget.showAddCategoryButton)
                      LivroButtons([
                        LivroButton("add-category".tr(), filled: false, onTap: () => pushRoute(context, AddCategoryPage(routesToPopAfterDelete: RoutesToPopAfterDelete.None))),
                      ]),
                    SizedBox(height: 40),
                  ]),
                ),
              ),
      ),
    );
  }
}

String limitText(AllWallets all, double v, bool absolute, {String? currency}) =>
    absolute ? convertToMoney(mask: false, all, v, currencyKey: currency) : convertToPercent(v, numberDecimals: 2, shouldRemoveTrailingZeroes: true);

class CategoryLimitEntry extends StatelessWidget {
  const CategoryLimitEntry({
    required this.category,
    required this.spent,
    required this.budgetLimit,
    required this.categoryLimit,
    required this.budgetPk,
    required this.categoryFks,
    required this.categoryFksExclude,
    required this.isAbsoluteSpendingLimit,
    this.isSubCategory = false,
    super.key,
  });

  final TransactionCategory category;
  final Map<String, double> spent;
  final double budgetLimit;
  final CategoryBudgetLimit? categoryLimit;
  final String budgetPk;
  final List<String>? categoryFks;
  final List<String>? categoryFksExclude;
  final bool isAbsoluteSpendingLimit;
  final bool isSubCategory;

  @override
  Widget build(BuildContext context) {
    final all = Provider.of<AllWallets>(context);
    double categoryLimitAmount = categoryLimit == null
        ? 0
        : isAbsoluteSpendingLimit
            ? categoryBudgetLimitToPrimaryCurrency(all, categoryLimit!)
            : categoryLimit!.amount;
    // the limit in money, whichever way it was written
    final money = isAbsoluteSpendingLimit ? categoryLimitAmount : budgetLimit * categoryLimitAmount / 100;
    final used = spent[category.categoryPk] ?? 0, over = money > 0 && used > money;
    final share = isAbsoluteSpendingLimit ? limitText(all, budgetLimit == 0 ? 0 : categoryLimitAmount / budgetLimit * 100, false) : convertToMoney(mask: false, all, money);
    return StreamBuilder<List<TransactionCategory>>(
      stream: database.watchAllSubCategoriesOfMainCategory(category.categoryPk),
      builder: (context, snapshot) {
        final subCategories = snapshot.data ?? <TransactionCategory>[];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: EdgeInsetsDirectional.only(start: isSubCategory ? 18 : 0),
            child: LivroBarRow(
              title: category.name,
              value: money == 0 ? "ps-limit-set".tr() : limitText(all, categoryLimit!.amount, isAbsoluteSpendingLimit, currency: all.indexedByPk[categoryLimit!.walletFk]?.currency),
              valueColour: money == 0 ? Theme.of(context).colorScheme.primary : null,
              part: money == 0 ? 0 : (used / money).clamp(0, 1).toDouble(),
              colour: over ? getColor(context, "expenseAmount") : null,
              sub: [
                "ps-limit-spent".tr(namedArgs: {"amount": convertToMoney(all, used)}),
                if (over) "ps-limit-over".tr(),
                if (money == 0) "ps-limit-none".tr() else "$share ${(isSubCategory ? "of-category" : "of-budget").tr().toLowerCase()}",
              ].join(", "),
              onTap: () => enterCategoryLimitPopup(context, category, categoryLimit, budgetPk, (_) {}, isAbsoluteSpendingLimit),
              onLongPress: () => pushRoute(context, AddCategoryPage(category: category, routesToPopAfterDelete: RoutesToPopAfterDelete.One)),
            ),
          ),
          if (subCategories.isNotEmpty) ...[
            for (TransactionCategory sub in subCategories)
              StreamBuilder<CategoryBudgetLimit?>(
                key: ValueKey(sub.categoryPk),
                stream: database.getCategoryLimit(budgetPk, sub.categoryPk).$1,
                builder: (context, snapshot) => CategoryLimitEntry(
                  category: sub,
                  spent: spent,
                  budgetLimit: money,
                  categoryLimit: snapshot.data,
                  budgetPk: budgetPk,
                  isSubCategory: true,
                  isAbsoluteSpendingLimit: isAbsoluteSpendingLimit,
                  categoryFks: categoryFks,
                  categoryFksExclude: categoryFksExclude,
                ),
              ),
            StreamBuilder<double?>(
              stream: database.watchTotalOfCategoryLimitsInBudgetWithSubCategories(
                allWallets: all,
                mainCategoryPk: category.categoryPk,
                budgetPk: budgetPk,
                categoryPks: categoryFks,
                categoryPksExclude: categoryFksExclude,
                isAbsoluteSpendingLimit: isAbsoluteSpendingLimit,
              ),
              builder: (context, snapshot) {
                final v = snapshot.data ?? 0, whole = isAbsoluteSpendingLimit ? money : 100.0;
                return Padding(
                  padding: const EdgeInsetsDirectional.only(start: 18),
                  child: LivroRow(
                    title: "ps-limits-given".tr(),
                    value: "ps-of".tr(namedArgs: {"a": limitText(all, v, isAbsoluteSpendingLimit), "b": limitText(all, whole, isAbsoluteSpendingLimit)}),
                    valueColour: getColor(context, v > whole ? "expenseAmount" : "textLight"),
                    titleColour: getColor(context, "textLight"),
                  ),
                );
              },
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 18),
              child: LivroNote(
                "+ ${"add-subcategory".tr()}",
                onTap: () => pushRoute(context, AddCategoryPage(routesToPopAfterDelete: RoutesToPopAfterDelete.None, mainCategoryPkWhenSubCategory: category.categoryPk)),
              ),
            ),
          ],
        ]);
      },
    );
  }
}

class SubCategoriesContainer extends StatelessWidget {
  const SubCategoriesContainer({
    super.key,
    required this.mainCategory,
    this.separatorBanner,
    required this.subCategoryEntries,
    this.extraButtonEnd,
    this.onTap,
  });

  final Widget mainCategory;
  final Widget? separatorBanner;
  final Widget subCategoryEntries;
  final Widget? extraButtonEnd;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    Widget content = Column(
      children: [
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context)
                .colorScheme
                .secondaryContainer
                .withOpacity(getPlatform() == PlatformOS.isIOS ? 0.15 : 0.5),
            borderRadius: BorderRadiusDirectional.vertical(
              top: Radius.circular(0),
            ),
          ),
          padding: EdgeInsetsDirectional.symmetric(
              vertical: getPlatform() == PlatformOS.isIOS ? 2 : 7),
          child: mainCategory,
        ),
        separatorBanner ?? SizedBox.shrink(),
        subCategoryEntries,
        SizedBox(height: 5),
        extraButtonEnd ?? SizedBox.shrink(),
      ],
    );
    if (getPlatform() == PlatformOS.isIOS)
      return Column(
        children: [
          HorizontalBreak(padding: EdgeInsetsDirectional.zero),
          Container(
            child: content,
            color: Theme.of(context)
                .colorScheme
                .secondaryContainer
                .withOpacity(0.3),
          ),
          HorizontalBreak(padding: EdgeInsetsDirectional.zero),
          SizedBox(height: 6),
        ],
      );
    return Padding(
      padding: EdgeInsetsDirectional.symmetric(horizontal: 10, vertical: 3),
      child: ClipRRect(
        borderRadius: BorderRadiusDirectional.circular(0),
        child: Tappable(
          onTap: onTap,
          color: Colors.transparent,
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(
                color: (appStateSettings["materialYou"]
                    ? Theme.of(context).colorScheme.secondary.withOpacity(0.5)
                    : getColor(context, "lightDarkAccentHeavy")),
                width: 2,
              ),
              borderRadius: BorderRadiusDirectional.circular(0),
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}

void enterCategoryLimitPopup(
  context,
  TransactionCategory category,
  CategoryBudgetLimit? categoryLimit,
  String budgetPk,
  Function(double) setSelectedAmount,
  bool isAbsoluteSpendingLimit,
) async {
  double amount = categoryLimit != null ? categoryLimit.amount : 0;
  String selectedWalletPk =
      categoryLimit?.walletFk ?? appStateSettings["selectedWalletPk"];
  await openBottomSheet(
    context,
    PopupFramework(
      title: "enter-limit".tr(),
      subtitle: category.name,
      hasPadding: isAbsoluteSpendingLimit == false,
      icon: CategoryIcon(
        categoryPk: category.categoryPk,
        size: 35,
        borderRadius: 500,
        margin: EdgeInsetsDirectional.zero,
        canEditByLongPress: true,
        onLongPress: () {
          popRoute(context);
        },
        onTap: () {
          popRoute(context);
          pushRoute(
            context,
            AddCategoryPage(
              category: category,
              routesToPopAfterDelete: RoutesToPopAfterDelete.One,
            ),
          );
        },
      ),
      underTitleSpace: false,
      child: isAbsoluteSpendingLimit == false
          ? Column(children: [
              // PocketSafe: give this category whatever percentage is still unassigned
              Builder(
                builder: (context) => Button(
                  label: "ps-the-rest".tr(),
                  onTap: () async {
                    amount = await percentLeftInBudget(budgetPk, category.categoryPk);
                    popRoute(context);
                  },
                ),
              ),
              SizedBox(height: 10),
              SelectAmountValue(
              setSelectedAmount: (selectedAmountPassed, _) async {
                if (selectedAmountPassed > 1000) {
                  selectedAmountPassed = 1000;
                }
                selectedAmountPassed = selectedAmountPassed.abs();
                amount = selectedAmountPassed;
              },
              // Keep all the decimals, so don't use convertToPercent(amount)
              amountPassed: removeTrailingZeroes(amount.toString()),
              next: () async {
                popRoute(context);
              },
              nextLabel: "set-limit".tr(),
              allowZero: true,
              suffix: "%",
            ),
            ])
          : SelectAmount(
              amountPassed: amount.toString(),
              allowZero: true,
              setSelectedAmount: (selectedAmountPassed, _) async {
                selectedAmountPassed = selectedAmountPassed.abs();
                amount = selectedAmountPassed;
              },
              next: () async {
                popRoute(context);
              },
              nextLabel: "set-limit".tr(),
              onlyShowCurrencyIcon: true,
              enableWalletPicker: true,
              hideWalletPickerIfOneCurrency: true,
              padding: EdgeInsetsDirectional.symmetric(horizontal: 18),
              selectedWalletPk: selectedWalletPk,
              walletPkForCurrency: selectedWalletPk,
              setSelectedWalletPk: (walletPkPassed) {
                selectedWalletPk = walletPkPassed;
              },
            ),
    ),
  );
  setSelectedAmount(amount);
  if (amount == 0) {
    try {
      database.deleteCategoryBudgetLimit(
        categoryLimit!.categoryLimitPk,
      );
    } catch (e) {
      print(e.toString());
    }
  } else if (categoryLimit == null) {
    database.createOrUpdateCategoryLimit(
      insert: true,
      CategoryBudgetLimit(
        categoryLimitPk: "-1",
        categoryFk: category.categoryPk,
        budgetFk: budgetPk,
        amount: amount,
        dateTimeModified: null,
        walletFk: selectedWalletPk,
      ),
    );
  } else {
    database.createOrUpdateCategoryLimit(
      CategoryBudgetLimit(
        categoryLimitPk: categoryLimit.categoryLimitPk,
        categoryFk: categoryLimit.categoryFk,
        budgetFk: categoryLimit.budgetFk,
        amount: amount,
        dateTimeModified: null,
        walletFk: selectedWalletPk,
      ),
    );
  }
}


/// 100% minus the percentages already given to the other main categories of this budget (never below 0).
Future<double> percentLeftInBudget(String budgetPk, String categoryPk) async {
  final Set<String> subcategories = (await database.getAllCategories())
      .where((c) => c.mainCategoryPk != null)
      .map((c) => c.categoryPk)
      .toSet();
  final double others = (await database.getAllCategorySpendingLimitsInBudget(budgetPk))
      .where((l) => l.categoryFk != categoryPk && !subcategories.contains(l.categoryFk))
      .fold(0.0, (sum, l) => sum + l.amount);
  return (100 - others).clamp(0, 100).toDouble();
}
