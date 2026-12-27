import 'package:budget/colors.dart';
import 'package:budget/functions.dart';
import 'package:budget/pocketsafe/slip.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/transactionEntry/incomeAmountArrow.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class IncomeExpenseTabSelector extends StatefulWidget {
  final Function(bool isIncome) onTabChanged;
  final bool initialTabIsIncome;
  final Color? color;
  final Color? unselectedColor;
  final bool syncWithInitial;
  final String? incomeLabel;
  final String? expenseLabel;
  final Color? unselectedLabelColor;
  final bool showIcons;
  final TabController? tabController;
  final Widget? expenseCustomIcon;
  final Widget? incomeCustomIcon;
  final Widget Function(bool selectedIncome)? belowWidgetBuilder;
  final bool hasBorderRadius;
  final Color? incomeIconColor;
  final Color? expenseIconColor;

  IncomeExpenseTabSelector({
    required this.onTabChanged,
    required this.initialTabIsIncome,
    this.color,
    this.unselectedColor,
    this.syncWithInitial = false,
    this.incomeLabel,
    this.expenseLabel,
    this.unselectedLabelColor,
    this.showIcons = true,
    this.tabController,
    this.expenseCustomIcon,
    this.incomeCustomIcon,
    this.belowWidgetBuilder,
    this.hasBorderRadius = true,
    this.incomeIconColor,
    this.expenseIconColor,
  });

  @override
  _IncomeExpenseTabSelectorState createState() =>
      _IncomeExpenseTabSelectorState();
}

class _IncomeExpenseTabSelectorState extends State<IncomeExpenseTabSelector>
    with SingleTickerProviderStateMixin {
  late TabController _incomeTabController;
  bool selectedIncome = false;

  @override
  void initState() {
    super.initState();
    selectedIncome = widget.initialTabIsIncome;
    _incomeTabController = widget.tabController ??
        TabController(
          length: 2,
          vsync: this,
          initialIndex: selectedIncome ? 1 : 0,
        );
    if (widget.tabController != null)
      _incomeTabController.addListener(onControllerTabSwitch);
  }

  @override
  void didUpdateWidget(covariant IncomeExpenseTabSelector oldWidget) {
    if (widget.syncWithInitial) {
      _incomeTabController.animateTo(widget.initialTabIsIncome ? 1 : 0);
      setState(() {
        selectedIncome = widget.initialTabIsIncome;
      });
    }
    super.didUpdateWidget(oldWidget);
  }

  void onControllerTabSwitch() {
    setState(() {
      selectedIncome = _incomeTabController.index != 0;
    });
  }

  @override
  void dispose() {
    if (widget.tabController == null) _incomeTabController.dispose();
    if (widget.tabController != null)
      _incomeTabController.removeListener(onControllerTabSwitch);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // PocketSafe: two squares, like the kinds of a new entry
    Widget tabSelector = SlipKinds(
      kinds: [widget.expenseLabel ?? "expense".tr(), widget.incomeLabel ?? "income".tr()],
      selected: selectedIncome ? 1 : 0,
      margin: EdgeInsets.zero,
      onTap: (i) {
        _incomeTabController.animateTo(i);
        widget.onTabChanged(i == 1);
        setState(() => selectedIncome = i == 1);
      },
    );
    if (widget.belowWidgetBuilder == null)
      return tabSelector;
    else
      return Column(
        children: [tabSelector, widget.belowWidgetBuilder!(selectedIncome)],
      );
  }
}

class ExpenseIncomeSelectorLabel extends StatelessWidget {
  const ExpenseIncomeSelectorLabel({
    required this.selectedIncome,
    required this.showIcons,
    required this.isIncome,
    this.label,
    this.customIcon,
    this.tabController,
    this.customColor,
    super.key,
  });
  final bool selectedIncome;
  final bool showIcons;
  final String? label;
  final bool isIncome;
  final Widget? customIcon;
  final TabController? tabController;
  final Color? customColor;

  @override
  Widget build(BuildContext context) {
    Widget content = Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.only(top: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (showIcons)
              AnimatedOpacity(
                duration: Duration(milliseconds: 300),
                opacity: (isIncome && selectedIncome) ||
                        (isIncome == false && selectedIncome == false)
                    ? 1
                    : 0.5,
                child: IncomeOutcomeArrow(
                  width: 19,
                  isIncome: isIncome,
                  color: customColor ??
                      (isIncome
                          ? getColor(context, "incomeAmount")
                          : getColor(context, "expenseAmount")),
                ),
              ),
            if (customIcon != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 5),
                child: customIcon!,
              ),
            Flexible(
              child: AnimatedSizeSwitcher(
                child: TextFont(
                  key: ValueKey(label.toString()),
                  text: label ?? (isIncome ? "income".tr() : "expense".tr()),
                  maxLines: 2,
                  fontSize: 14.5,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return tabController == null
        ? AnimatedOpacity(
            duration: Duration(milliseconds: 300),
            opacity: (isIncome && selectedIncome) ||
                    (isIncome == false && selectedIncome == false)
                ? 1
                : 0.5,
            child: content,
          )
        : AnimatedBuilder(
            animation: tabController!.animation!,
            builder: (BuildContext context, Widget? child) {
              double animationProgress = isIncome
                  ? 0.5 + tabController!.animation!.value * 0.5
                  : 0.5 + (1 - tabController!.animation!.value) * 0.5;
              return AnimatedOpacity(
                duration: Duration(milliseconds: 300),
                opacity: clampDouble(animationProgress, 0, 1),
                child: content,
              );
            },
          );
  }
}

class IncomeExpenseButtonSelector extends StatefulWidget {
  const IncomeExpenseButtonSelector(
      {required this.setSelectedIncome, super.key});
  final Function(bool?) setSelectedIncome;

  @override
  State<IncomeExpenseButtonSelector> createState() =>
      _IncomeExpenseButtonSelectorState();
}

class _IncomeExpenseButtonSelectorState
    extends State<IncomeExpenseButtonSelector> {
  bool? selectedIncome;

  @override
  Widget build(BuildContext context) {
    double borderRadius = getPlatform() == PlatformOS.isIOS ? 10 : 15;
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 18, end: 18, bottom: 13),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadiusDirectional.circular(0),
              child: Tappable(
                onTap: () {
                  if (selectedIncome == false) {
                    setState(() {
                      selectedIncome = null;
                    });
                  } else {
                    setState(() {
                      selectedIncome = false;
                    });
                  }
                  widget.setSelectedIncome(selectedIncome);
                },
                color: Colors.transparent,
                child: OutlinedContainer(
                  filled: selectedIncome == false,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.all(8.0),
                    child: ExpenseIncomeSelectorLabel(
                      selectedIncome: false,
                      showIcons: true,
                      isIncome: false,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(width: 13),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadiusDirectional.circular(0),
              child: Tappable(
                onTap: () {
                  if (selectedIncome == true) {
                    setState(() {
                      selectedIncome = null;
                    });
                  } else {
                    setState(() {
                      selectedIncome = true;
                    });
                  }
                  widget.setSelectedIncome(selectedIncome);
                },
                color: Colors.transparent,
                child: OutlinedContainer(
                  filled: selectedIncome == true,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.all(8.0),
                    child: ExpenseIncomeSelectorLabel(
                      selectedIncome: true,
                      showIcons: true,
                      isIncome: true,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
