import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/categoryLimits.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class EditBudgetLimitsPage extends StatefulWidget {
  const EditBudgetLimitsPage(
      {required this.budget, this.currentIsAbsoluteSpendingLimit, Key? key})
      : super(key: key);
  final Budget budget;
  final bool? currentIsAbsoluteSpendingLimit;

  @override
  State<EditBudgetLimitsPage> createState() => _EditBudgetLimitsPageState();
}

class _EditBudgetLimitsPageState extends State<EditBudgetLimitsPage> {
  late bool selectedIsAbsoluteSpendingLimit =
      widget.currentIsAbsoluteSpendingLimit ??
          widget.budget.isAbsoluteSpendingLimit;

  @override
  void initState() {
    Future.delayed(Duration(milliseconds: 0), () async {
      await database.fixWanderingCategoryLimitsInBudget(
        allWallets: Provider.of<AllWallets>(context, listen: false),
      );
    });
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    double budgetAmount = budgetAmountToPrimaryCurrency(
        Provider.of<AllWallets>(context, listen: true), widget.budget);

    return PageFramework(
      dragDownToDismiss: true,
      title: widget.budget.income == true
          ? "saving-goals".tr()
          : "spending-goals".tr(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsetsDirectional.symmetric(
                horizontal: getHorizontalPaddingConstrained(context)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              LivroNote(widget.budget.name),
              LivroTags(
                ["amount".tr().capitalizeFirst, "percent".tr().capitalizeFirst],
                top: 0,
                selected: {selectedIsAbsoluteSpendingLimit ? 0 : 1},
                onTap: (i) async {
                  bool result = i == 0;
                  if (result != selectedIsAbsoluteSpendingLimit) {
                    await database
                        .toggleAbsolutePercentSpendingCategoryBudgetLimits(
                      Provider.of<AllWallets>(context, listen: false),
                      widget.budget.budgetPk,
                      budgetAmount,
                      !result,
                    );
                    await database.createOrUpdateBudget(widget.budget
                        .copyWith(isAbsoluteSpendingLimit: result));
                    setState(() {
                      selectedIsAbsoluteSpendingLimit = result;
                    });
                  }
                },
              ),
            ]),
          ),
        ),
        CategoryLimits(
          budget: widget.budget,
          isIncomeBudget: widget.budget.income,
          isAbsoluteSpendingLimit: selectedIsAbsoluteSpendingLimit,
          categoryFks: widget.budget.categoryFks,
          categoryFksExclude: widget.budget.categoryFksExclude,
          budgetPk: widget.budget.budgetPk,
          budgetLimit: budgetAmount,
          showAddCategoryButton: (widget.budget.categoryFks == null ||
              widget.budget.categoryFks?.isEmpty == true),
        ),
      ],
    );
  }
}
