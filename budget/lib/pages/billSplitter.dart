import 'package:budget/pocketsafe/people.dart' show PeopleChips, PersonAvatar, personByName;
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/pocketsafe/slip.dart';
import 'package:budget/pocketsafe/slipForm.dart';
import 'package:budget/pocketsafe/splitPage.dart' show askAmount;
import 'package:budget/pocketsafe/splitSync.dart';
import 'package:budget/pocketsafe/splitLoans.dart' show addToSplitLoan;
import 'dart:convert';

import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addBudgetPage.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/noResults.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/radioItems.dart';
import 'package:budget/widgets/saveBottomButton.dart';
import 'package:budget/widgets/selectAmount.dart';
import 'package:budget/widgets/textInput.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:budget/colors.dart';
import 'package:provider/provider.dart';
import 'package:budget/struct/databaseGlobal.dart';


class BillSplitterItem {
  BillSplitterItem(
    this.name,
    this.cost,
    this.userAmounts, {
    this.evenSplit = true,
  });
  String name;
  double cost;
  bool evenSplit;
  List<SplitPerson> userAmounts;

  // Convert a BillSplitterItem object to a JSON Map
  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = Map<String, dynamic>();
    data['name'] = this.name;
    data['cost'] = this.cost;
    data['evenSplit'] = this.evenSplit;
    data['userAmounts'] =
        this.userAmounts.map((person) => person.toJson()).toList();
    return data;
  }

  // Create a BillSplitterItem object from a JSON Map
  factory BillSplitterItem.fromJson(Map<String, dynamic> json) {
    return BillSplitterItem(
      json['name'] as String,
      json['cost'] as double,
      (json['userAmounts'] as List<dynamic>)
          .map((personJson) => SplitPerson.fromJson(personJson))
          .toList(),
      evenSplit: json['evenSplit'] as bool,
    );
  }
}

/// What [name] pays of [item], times the bill's multiplier.
double billShare(BillSplitterItem item, String name, double multiplier) {
  final p = item.userAmounts.where((u) => u.name == name).firstOrNull;
  if (p == null) return 0;
  return item.cost * multiplier * (item.evenSplit ? 1 / item.userAmounts.length : (p.percent ?? 0) / 100);
}

/// Everyone on the bill, also someone removed from the names after being put on a line.
List<String> billNames(List<BillSplitterItem> items, [List<SplitPerson> people = const []]) =>
    {...people.map((p) => p.name), for (final i in items) ...i.userAmounts.map((u) => u.name)}.toList();

class SplitPerson {
  SplitPerson(
    this.name, {
    this.percent,
  });
  double? percent;
  String name;

  // Convert a SplitPerson object to a JSON Map
  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = Map<String, dynamic>();
    data['name'] = this.name;
    data['percent'] = this.percent;
    return data;
  }

  // Create a SplitPerson object from a JSON Map
  factory SplitPerson.fromJson(Map<String, dynamic> json) {
    return SplitPerson(
      json['name'] as String,
      percent: json['percent'] as double?,
    );
  }
}

class BillSplitter extends StatefulWidget {
  const BillSplitter({super.key});

  @override
  State<BillSplitter> createState() => _BillSplitterState();
}

class _BillSplitterState extends State<BillSplitter> {
  List<SplitPerson> splitPersons = [];
  List<BillSplitterItem> billSplitterItems = [];
  double multiplierAmount = 0;

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration.zero, () async {
      splitPersons = await getBillSplitterPersonList();
      billSplitterItems = await getBillSplitterItemList();
      multiplierAmount = await getMultiplierAmount();
      setState(() {});
    });
  }

  addBillSplitterItem(BillSplitterItem billSplitterItem) {
    billSplitterAddItem(billSplitterItem);
    setState(() {
      billSplitterItems.add(billSplitterItem);
    });
  }

  updateBillSplitterItem(BillSplitterItem billSplitterItem, int? index) {
    if (index == null) return;
    billSplitterUpdateItem(billSplitterItem, index);
    setState(() {
      billSplitterItems[index] = billSplitterItem;
    });
  }

  Future<DeletePopupAction?> deleteBillSplitterItem(
      BillSplitterItem billSplitterItem) async {
    DeletePopupAction? action = await openDeletePopup(
      context,
      title: "delete-bill-item-question".tr(),
      subtitle: billSplitterItem.name,
    );
    if (action == DeletePopupAction.Delete) {
      billSplitterDeleteItem(billSplitterItem);
      setState(() {
        int index = billSplitterItems.indexOf(billSplitterItem);
        if (index != -1) {
          billSplitterItems.removeAt(index);
        }
      });
    }
    return action;
  }

  bool addPerson(SplitPerson person) {
    SplitPerson? searchPerson = getPerson(splitPersons, person.name);
    if (searchPerson == null) {
      billSplitterAddPerson(person);
      setState(() {
        splitPersons.add(person);
      });
      return true;
    } else {
      openSnackbar(
        SnackbarMessage(
          title: "duplicate-name-warning".tr(),
          icon: appStateSettings["outlinedIcons"]
              ? Icons.warning_outlined
              : Icons.warning_rounded,
          description: "duplicate-name-warning-description".tr(),
        ),
      );
      return false;
    }
  }

  Future<DeletePopupAction?> deletePerson(SplitPerson person) async {
    DeletePopupAction? action = await openDeletePopup(
      context,
      title: "delete-name-question".tr(),
      subtitle: person.name,
    );
    if (action == DeletePopupAction.Delete) {
      billSplitterDeletePerson(person);
      setState(() {
        int index = splitPersons.indexOf(person);
        if (index != -1) {
          splitPersons.removeAt(index);
        }
      });
    }
    return action;
  }

  Future<DeletePopupAction?> resetBill() async {
    DeletePopupAction? action = await openDeletePopup(context,
        title: "reset-bill-question".tr(),
        description: "reset-bill-description".tr());
    if (action == DeletePopupAction.Delete) {
      resetBillSplitterItemList();
      setState(() {
        billSplitterItems = [];
      });
    }
    return action;
  }

  Future setMultiplierAmount(double amount) async {
    setState(() {
      multiplierAmount = amount;
    });
    saveMultiplierAmount(amount);
  }

  @override
  Widget build(BuildContext context) {
    final names = billNames(billSplitterItems, splitPersons);
    final columns = names.length <= 4; // more people don't fit beside the name: their squares go under it
    const double colWidth = 48;
    String money(double v) => convertToMoney(mask: false, Provider.of<AllWallets>(context), v);
    double share(String n) => billSplitterItems.fold(0.0, (a, i) => a + billShare(i, n, multiplierAmount));
    final total = billSplitterItems.fold(0.0, (a, i) => a + i.cost * multiplierAmount);
    final left = total - names.fold(0.0, (a, n) => a + share(n));
    return PageFramework(
      dragDownToDismiss: true,
      title: "bill-splitter".tr(),
      actions: [
        IconButton(
          padding: EdgeInsetsDirectional.all(15),
          tooltip: "info".tr(),
          onPressed: () {
            openPopup(
              context,
              title: "bill-splitter".tr(),
              description: "bill-splitter-info".tr(),
              icon: appStateSettings["outlinedIcons"]
                  ? Icons.info_outlined
                  : Icons.info_outline_rounded,
              onCancel: () {
                popRoute(context);
              },
              onCancelLabel: "ok".tr(),
            );
          },
          icon: Icon(
            appStateSettings["outlinedIcons"]
                ? Icons.info_outlined
                : Icons.info_outline_rounded,
          ),
        ),
      ],
      horizontalPaddingConstrained: true,
      staticOverlay: Align(
        alignment: AlignmentDirectional.bottomCenter,
        child: SaveBottomButton(
          label: "summary".tr(),
          disabled: billSplitterItems.isEmpty,
          onTap: () => pushRoute(
            context,
            SummaryPage(billSplitterItems: billSplitterItems, resetBill: resetBill, multiplierAmount: multiplierAmount),
          ),
        ),
      ),
      listWidgets: [
        LivroBig(money(total), sub: billSplitterItems.isEmpty ? null : left.abs() < 0.005 ? "ps-bill-done".tr() : (left > 0 ? "ps-bill-left" : "ps-bill-over").tr(namedArgs: {"amount": money(left.abs())}),
            colour: left.abs() < 0.005 ? null : getColor(context, left > 0 ? "expenseAmount" : "warningOrange")),
        LivroButtons([
          LivroButton("add-item".tr(), onTap: () => openItem(null)),
          LivroButton("names".tr(),
              filled: false,
              onTap: () async {
                await pushRoute(context, PeoplePage(splitPersons: splitPersons, addPerson: addPerson, deletePerson: deletePerson));
                if (mounted) setState(() {});
              }),
          LivroButton("clear-bill".tr(), filled: false, onTap: billSplitterItems.isEmpty ? null : resetBill),
        ]),
        LivroNote((billSplitterItems.isEmpty ? "ps-bill-empty" : "ps-bill-tap").tr()),
        if (columns && billSplitterItems.isNotEmpty)
          Container(
            margin: livroSide,
            padding: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "black")))),
            child: Row(children: [
              Spacer(),
              for (final n in names)
                SizedBox(
                  width: colWidth,
                  child: Tooltip(message: n, child: Center(child: PersonAvatar(person: personByName(n), label: n, size: 30))),
                ),
            ]),
          ),
        for (int i = 0; i < billSplitterItems.length; i++)
          Builder(builder: (context) {
            final item = billSplitterItems[i];
            final short = item.cost * multiplierAmount - names.fold(0.0, (a, n) => a + billShare(item, n, multiplierAmount));
            Widget tick(String n) {
              final on = item.userAmounts.any((u) => u.name == n);
              return Semantics(
                button: true,
                checked: on,
                label: "${item.name}, $n",
                child: InkWell(
                  onTap: () => togglePerson(i, n),
                  child: SizedBox(width: colWidth, height: 48, child: Center(child: LivroTick(on, size: 30))),
                ),
              );
            }

            return InkWell(
              onTap: () => openItem(i),
              onLongPress: () => deleteBillSplitterItem(item),
              child: Container(
                margin: livroSide,
                constraints: const BoxConstraints(minHeight: 60),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "dividerColor")))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Row(children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          TextFont(text: item.name == "" ? "item-name-placeholder".tr() : item.name, fontSize: 16, maxLines: 2),
                          TextFont(
                            text: money(item.cost * multiplierAmount) + (short.abs() < 0.005 ? "" : ", " + (short > 0 ? "ps-bill-left" : "ps-bill-over").tr(namedArgs: {"amount": money(short.abs())})),
                            fontSize: 14,
                            maxLines: 2,
                            textColor: getColor(context, short.abs() < 0.005 ? "textLight" : "expenseAmount"),
                          ),
                        ]),
                      ),
                    ),
                    if (columns) for (final n in names) tick(n),
                    if (!columns)
                      IconButton(
                        tooltip: "delete".tr(),
                        icon: Icon(Icons.delete_outline_rounded, size: 20),
                        onPressed: () => deleteBillSplitterItem(item),
                      ),
                  ]),
                  if (!columns)
                    Wrap(spacing: 8, children: [
                      for (final n in names)
                        Column(mainAxisSize: MainAxisSize.min, children: [
                          tick(n),
                          SizedBox(width: colWidth, child: TextFont(text: n, fontSize: 12, maxLines: 1, textAlign: TextAlign.center)),
                          SizedBox(height: 8),
                        ]),
                    ]),
                ]),
              ),
            );
          }),
        if (columns && billSplitterItems.isNotEmpty) ...[
          Container(
            margin: livroSide,
            height: 52,
            child: Row(children: [
              Expanded(child: TextFont(text: "ps-bill-each".tr(), fontSize: 16, fontWeight: FontWeight.bold)),
              for (final n in names)
                SizedBox(
                  width: colWidth,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: TextFont(text: money(share(n)), fontSize: 14, fontWeight: FontWeight.bold, textColor: Theme.of(context).colorScheme.primary),
                    ),
                  ),
                ),
            ]),
          ),
          LivroDouble(),
        ],
        if (!columns && billSplitterItems.isNotEmpty) ...[
          LivroHeading("ps-bill-each".tr()),
          for (final n in names) LivroRow(title: n, value: money(share(n)), valueColour: Theme.of(context).colorScheme.primary),
        ],
        SizedBox(height: 100),
      ],
    );
  }

  void openItem(int? i) => pushRoute(
        context,
        AddBillItemPage(
          splitPersons: splitPersons,
          billSplitterItem: i == null ? null : billSplitterItems[i],
          billSplitterItemIndex: i,
          addBillSplitterItem: addBillSplitterItem,
          updateBillSplitterItem: updateBillSplitterItem,
          deleteBillSplitterItem: deleteBillSplitterItem,
          addPerson: addPerson,
          deletePerson: deletePerson,
          multiplierAmount: multiplierAmount,
          setMultiplierAmount: setMultiplierAmount,
        ),
      );

  /// An even line gains or loses the person; one split by percentages needs its page to set the new ones.
  void togglePerson(int i, String name) {
    final item = billSplitterItems[i];
    if (!item.evenSplit) return openItem(i);
    final on = item.userAmounts.any((u) => u.name == name);
    updateBillSplitterItem(
      BillSplitterItem(item.name, item.cost, [
        ...item.userAmounts.where((u) => u.name != name),
        if (!on) SplitPerson(name, percent: getPerson(splitPersons, name)?.percent),
      ]),
      i,
    );
  }
}

Future<bool> billSplitterAddPerson(SplitPerson person) async {
  List<SplitPerson> billSplitterPersonList = await getBillSplitterPersonList();
  billSplitterPersonList.add(person);

  String jsonList = jsonEncode(billSplitterPersonList);

  await sharedPreferences.setString("billSplitterPersonList", jsonList);
  return true;
}

Future<bool> billSplitterDeletePerson(SplitPerson person) async {
  List<SplitPerson> billSplitterPersonList = await getBillSplitterPersonList();
  for (int index = 0; index < billSplitterPersonList.length; index++) {
    if (billSplitterPersonList[index].toJson().toString() ==
        person.toJson().toString()) {
      billSplitterPersonList.removeAt(index);
      break;
    }
  }

  String jsonList = jsonEncode(billSplitterPersonList);

  await sharedPreferences.setString("billSplitterPersonList", jsonList);
  return true;
}

Future<List<SplitPerson>> getBillSplitterPersonList() async {
  String? jsonString = sharedPreferences.getString("billSplitterPersonList");
  List<SplitPerson> billSplitterPersonList = [];
  if (jsonString != null && jsonString.isNotEmpty) {
    List<dynamic> jsonList = json.decode(jsonString);
    billSplitterPersonList =
        jsonList.map((json) => SplitPerson.fromJson(json)).toList();
  }
  if (appStateSettings["longTermLoansDifferenceFeature"] == true &&
      billSplitterPersonList.length <= 0) {
    List<Objective> differenceOnlyObjectives = await database.getAllObjectives(
        objectiveType: ObjectiveType.loan,
        showDifferenceLoans: true,
        isArchived: false);
    billSplitterPersonList =
        differenceOnlyObjectives.map((e) => SplitPerson(e.name)).toList();
    String jsonList = jsonEncode(billSplitterPersonList);
    await sharedPreferences.setString("billSplitterPersonList", jsonList);
  }
  return billSplitterPersonList;
}

Future<bool> billSplitterAddItem(BillSplitterItem item) async {
  List<BillSplitterItem> billSplitterItemList = await getBillSplitterItemList();
  billSplitterItemList.add(item);

  String jsonList = jsonEncode(billSplitterItemList);

  await sharedPreferences.setString("billSplitterItemList", jsonList);
  return true;
}

Future<bool> billSplitterDeleteItem(BillSplitterItem item) async {
  List<BillSplitterItem> billSplitterItemList = await getBillSplitterItemList();
  for (int index = 0; index < billSplitterItemList.length; index++) {
    if (billSplitterItemList[index].toJson().toString() ==
        item.toJson().toString()) {
      billSplitterItemList.removeAt(index);
      break;
    }
  }

  String jsonList = jsonEncode(billSplitterItemList);

  await sharedPreferences.setString("billSplitterItemList", jsonList);
  return true;
}

Future<bool> billSplitterUpdateItem(BillSplitterItem newItem, int index) async {
  List<BillSplitterItem> billSplitterItemList = await getBillSplitterItemList();
  billSplitterItemList[index] = newItem;

  String jsonList = jsonEncode(billSplitterItemList);

  await sharedPreferences.setString("billSplitterItemList", jsonList);
  return true;
}

Future<List<BillSplitterItem>> getBillSplitterItemList() async {
  String? jsonString = sharedPreferences.getString("billSplitterItemList");
  List<BillSplitterItem> billSplitterItemList = [];
  if (jsonString != null && jsonString.isNotEmpty) {
    List<dynamic> jsonList = json.decode(jsonString);
    billSplitterItemList =
        jsonList.map((json) => BillSplitterItem.fromJson(json)).toList();
  }
  return billSplitterItemList;
}

Future<bool> resetBillSplitterItemList() async {
  await sharedPreferences.setString("billSplitterItemList", "[]");
  return true;
}

Future<double> getMultiplierAmount() async {
  double? multiplierAmount =
      sharedPreferences.getDouble("billSplitterMultiplierAmount");
  return multiplierAmount ?? 1;
}

Future saveMultiplierAmount(double amount) async {
  await sharedPreferences.setDouble("billSplitterMultiplierAmount", amount);
  return;
}

class AddBillItemPage extends StatefulWidget {
  const AddBillItemPage({
    required this.splitPersons,
    this.billSplitterItem,
    this.billSplitterItemIndex,
    required this.addBillSplitterItem,
    required this.updateBillSplitterItem,
    this.deleteBillSplitterItem,
    required this.addPerson,
    required this.deletePerson,
    required this.setMultiplierAmount,
    required this.multiplierAmount,
    super.key,
  });
  final List<SplitPerson> splitPersons;
  final BillSplitterItem? billSplitterItem;
  final int? billSplitterItemIndex;
  final Function(BillSplitterItem) addBillSplitterItem;
  final Future<DeletePopupAction?> Function(BillSplitterItem)? deleteBillSplitterItem;
  final bool Function(SplitPerson) addPerson;
  final Function(SplitPerson) deletePerson;
  final Function(BillSplitterItem, int? index) updateBillSplitterItem;
  final Function(double amount) setMultiplierAmount;
  final double multiplierAmount;

  @override
  State<AddBillItemPage> createState() => _AddBillItemPageState();
}

class _AddBillItemPageState extends State<AddBillItemPage> {
  late BillSplitterItem billSplitterItem = widget.billSplitterItem != null
      ? BillSplitterItem(
          widget.billSplitterItem!.name,
          widget.billSplitterItem!.cost,
          widget.billSplitterItem!.userAmounts,
          evenSplit: widget.billSplitterItem!.evenSplit,
        )
      : BillSplitterItem(
          "",
          0,
          [],
        );
  late List<SplitPerson> splitPersons = widget.splitPersons;
  late List<SplitPerson> selectedSplitPersons = [...billSplitterItem.userAmounts];
  // what each person had on this line, else what they had on the last one
  late final Map<String, double?> percents = {
    for (final p in splitPersons) p.name: p.percent,
    if (widget.billSplitterItem?.evenSplit == false) for (final p in billSplitterItem.userAmounts) p.name: p.percent,
  };

  void setPerson(String name, bool on) => setState(() {
        selectedSplitPersons = [
          ...selectedSplitPersons.where((p) => p.name != name),
          if (on) SplitPerson(name, percent: percents[name]),
        ];
      });

  void askPercent(String name) async {
    final a = await askAmount(context, name, initial: percents[name] ?? 0, money: false, suffix: "%");
    if (a == null || !mounted) return;
    percents[name] = a;
    getPerson(splitPersons, name)?.percent = a;
    setPerson(name, a != 0);
  }

  late TextEditingController _titleInputController =
      TextEditingController(text: billSplitterItem.name);
  late double multiplierAmount = widget.multiplierAmount;

  @override
  void initState() {
    super.initState();
    if (widget.billSplitterItem == null) {
      Future.delayed(Duration.zero, () async {
        openBottomSheet(
          context,
          popupWithKeyboard: true,
          PopupFramework(
            title: "set-title".tr(),
            child: SelectText(
              buttonLabel: "enter-amount".tr(),
              setSelectedText: (value) {
                _titleInputController.text = value;
                billSplitterItem.name = value;
              },
              labelText: "set-title".tr(),
              placeholder: "title-placeholder".tr(),
              nextWithInput: (text) async {
                openEnterAmountBottomSheet();
              },
            ),
          ),
        );
      });
    }
  }

  Future openEnterAmountBottomSheet() async {
    await openBottomSheet(
      context,
      fullSnap: true,
      PopupFramework(
        title: "enter-amount".tr(),
        hasPadding: false,
        underTitleSpace: false,
        child: SelectAmount(
          enableWalletPicker: false,
          padding: EdgeInsetsDirectional.symmetric(horizontal: 18),
          onlyShowCurrencyIcon: true,
          selectedWalletPk: appStateSettings["selectedWalletPk"],
          amountPassed: billSplitterItem.cost.toString(),
          setSelectedAmount: (amount, _) {
            setState(() {
              billSplitterItem.cost = amount;
            });
          },
          next: () async {
            popRoute(context);
          },
          nextLabel: "set-amount".tr(),
          allowZero: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        if (widget.billSplitterItem == null ||
            billSplitterItem.toJson().toString() !=
                widget.billSplitterItem!.toJson().toString() ||
            jsonEncode(selectedSplitPersons) !=
                jsonEncode(billSplitterItem.userAmounts)) {
          discardChangesPopup(context, forceShow: true);
          return false;
        }
        return true;
      },
      child: PageFramework(
        title: widget.billSplitterItem == null
            ? "add-item".tr()
            : "edit-item".tr(),
        dragDownToDismiss: true,
        horizontalPaddingConstrained: true,
        resizeToAvoidBottomInset: true,
        listWidgets: [
          SlipAmount(
            convertToMoney(mask: false, Provider.of<AllWallets>(context), billSplitterItem.cost),
            onTap: openEnterAmountBottomSheet,
          ),
          SlipName(controller: _titleInputController, onChanged: (text) => billSplitterItem.name = text),
          SlipLine(
            label: "ps-bill-times".tr(),
            value: "× " + removeTrailingZeroes(multiplierAmount.toString()).replaceAll(".", getDecimalSeparator()),
            empty: multiplierAmount == 1,
            onTap: () => openBottomSheet(
              context,
              fullSnap: true,
              PopupFramework(
                title: "ps-bill-times".tr(),
                subtitle: "bill-splitter-multiplier-description".tr(),
                child: SelectAmount(
                  allowZero: true,
                  allDecimals: true,
                  convertToMoney: false,
                  amountPassed: multiplierAmount.toString(),
                  setSelectedAmount: (amount, __) {
                    widget.setMultiplierAmount(amount == 0 ? 1 : amount);
                    setState(() => multiplierAmount = amount == 0 ? 1 : amount);
                  },
                  next: () => popRoute(context),
                  nextLabel: "set-amount".tr(),
                  currencyKey: null,
                  onlyShowCurrencyIcon: false,
                  enableWalletPicker: false,
                ),
              ),
            ),
          ),
          Builder(builder: (context) {
            void turn() => setState(() => billSplitterItem.evenSplit = !billSplitterItem.evenSplit);
            return LivroRow(title: "ps-bill-even".tr(), end: LivroSwitch(value: billSplitterItem.evenSplit, onTap: turn), onTap: turn);
          }),
          LivroHeading("ps-bill-who".tr()),
          for (final name in {...splitPersons.map((p) => p.name), ...billSplitterItem.userAmounts.map((p) => p.name)})
            Builder(builder: (context) {
              final on = selectedSplitPersons.any((p) => p.name == name);
              final even = billSplitterItem.evenSplit;
              final percent = !on ? 0.0 : even ? 100 / selectedSplitPersons.length : (percents[name] ?? 0);
              return LivroRow(
                title: name,
                value: convertToPercent(percent),
                valueColour: on ? null : getColor(context, "textLight"),
                onTap: () => even ? setPerson(name, !on) : askPercent(name),
                end: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 12),
                  child: InkWell(onTap: () => setPerson(name, !on), child: Padding(padding: const EdgeInsets.all(8), child: LivroTick(on, size: 28))),
                ),
              );
            }),
          LivroButtons([
            LivroButton("ps-bill-person".tr(), filled: false, onTap: () => openAddPersonPopup(context: context, setState: setState, addPerson: widget.addPerson)),
          ]),
          if (widget.billSplitterItem != null)
            LivroRow(
              title: "delete".tr(),
              titleColour: getColor(context, "expenseAmount"),
              onTap: () async {
                if (await widget.deleteBillSplitterItem?.call(widget.billSplitterItem!) == DeletePopupAction.Delete && mounted) popRoute(context);
              },
            ),
          SizedBox(height: 100),
        ],
        staticOverlay: Align(
          alignment: AlignmentDirectional.bottomCenter,
          child: SaveBottomButton(
            label: widget.billSplitterItem == null
                ? "add-item".tr()
                : "update-item".tr(),
            onTap: () {
              billSplitterItem.userAmounts = [...selectedSplitPersons];
              if (widget.billSplitterItem == null) {
                widget.addBillSplitterItem(billSplitterItem);
              } else {
                widget.updateBillSplitterItem(
                    billSplitterItem, widget.billSplitterItemIndex);
              }
              popRoute(context);
            },
          ),
        ),
      ),
    );
  }
}

SplitPerson? getPerson(List<SplitPerson> splitPersons, String personName) {
  for (SplitPerson splitPerson in splitPersons) {
    if (splitPerson.name == personName) {
      return splitPerson;
    }
  }
  return null;
}

void openAddPersonPopup({
  required BuildContext context,
  required void setState(void Function() fn),
  required bool Function(SplitPerson) addPerson,
}) {
  openBottomSheet(
    context,
    popupWithKeyboard: true,
    PopupFramework(
      title: "add-name".tr(),
      hasPadding: false,
      child: Column(children: [
        // PocketSafe: pick from my People
        PeopleChips(onPicked: (p) {
          if (addPerson(SplitPerson(p.name))) {
            setState(() {});
            popRoute(context);
          }
        }),
        Padding(
          padding: livroSide,
          child: SelectText(
        buttonLabel: "add-name".tr(),
        popContext: false,
        setSelectedText: (_) {},
        placeholder: "name-placeholder".tr(),
        icon: appStateSettings["outlinedIcons"]
            ? Icons.people_outlined
            : Icons.people_rounded,
        nextWithInput: (text) async {
          bool result = addPerson(SplitPerson(text));
          if (result == true) {
            setState(() {});
            popRoute(context);
          }
        },
      ),
        ),
      ]),
    ),
  );
}

class PeoplePage extends StatefulWidget {
  const PeoplePage({
    required this.splitPersons,
    required this.addPerson,
    required this.deletePerson,
    super.key,
  });
  final List<SplitPerson> splitPersons;
  final bool Function(SplitPerson) addPerson;
  final Function(SplitPerson) deletePerson;

  @override
  State<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends State<PeoplePage> {
  @override
  Widget build(BuildContext context) {
    return PageFramework(
      title: "names".tr(),
      dragDownToDismiss: true,
      horizontalPaddingConstrained: true,
      listWidgets: [
        widget.splitPersons.length <= 0
            ? NoResults(
                message: "no-names-found".tr(),
              )
            : SizedBox.shrink(),
        for (int i = 0; i < widget.splitPersons.length; i++)
          LivroRow(
            title: widget.splitPersons[i].name,
            end: IconButton(
              tooltip: "delete".tr(),
              icon: Icon(Icons.delete_outline_rounded, size: 20),
              onPressed: () async {
                await widget.deletePerson(widget.splitPersons[i]);
                if (mounted) setState(() {});
              },
            ),
          ),
        LivroButtons([
          LivroButton("ps-bill-person".tr(), onTap: () => openAddPersonPopup(context: context, setState: setState, addPerson: widget.addPerson)),
        ]),
      ],
    );
  }
}

class SplitPersonSummary {
  SplitPersonSummary(
    this.splitPerson,
    this.billSplitterItems,
    this.total,
  );
  SplitPerson splitPerson;
  List<BillSplitterItem> billSplitterItems;
  double total;
}

class SummaryPage extends StatelessWidget {
  const SummaryPage(
      {required this.billSplitterItems,
      required this.resetBill,
      required this.multiplierAmount,
      super.key});

  final List<BillSplitterItem> billSplitterItems;
  final Future<DeletePopupAction?> Function() resetBill;
  final double multiplierAmount;

  @override
  Widget build(BuildContext context) {
    // Get all the users who participated
    // We have to loop through the items, because if a user was deleted
    // and they were enetered as paying for something their total wouldn't be there if we just checked the saved people!
    final splitPersonSummaries = [
      for (final n in billNames(billSplitterItems))
        SplitPersonSummary(SplitPerson(n), billSplitterItems, billSplitterItems.fold(0.0, (a, i) => a + billShare(i, n, multiplierAmount))),
    ];
    final total = splitPersonSummaries.fold(0.0, (a, p) => a + p.total);

    return PageFramework(
      title: "summary".tr(),
      dragDownToDismiss: true,
      staticOverlay: Align(
        alignment: AlignmentDirectional.bottomCenter,
        child: SaveBottomButton(
          label: "ps-bill-make".tr(),
          onTap: () async {
            generateLoanTransactionsFromBillSummary(
              context,
              splitPersonSummaries,
              resetBill,
              multiplierAmount,
            );
          },
          disabled: splitPersonSummaries.isEmpty,
        ),
      ),
      listWidgets: [
        if (splitPersonSummaries.isEmpty) NoResults(message: "missing-data".tr()),
        for (final p in splitPersonSummaries)
          SummaryPersonRowEntry(
            splitPersonName: p.splitPerson.name,
            total: p.total,
            billSplitterItems: p.billSplitterItems,
            multiplierAmount: multiplierAmount,
          ),
        if (splitPersonSummaries.isNotEmpty) ...[
          LivroTotal("total".tr(), convertToMoney(mask: false, Provider.of<AllWallets>(context), total)),
          LivroNote("ps-bill-payer".tr()),
        ],
        SizedBox(height: 100),
      ],
      horizontalPaddingConstrained: true,
    );
  }
}

Future<bool> generateLoanTransactionsFromBillSummary(
    BuildContext context,
    List<SplitPersonSummary> billSummary,
    Future<DeletePopupAction?> Function() resetBill,
    double multiplierAmount) async {
  final String? payee = await openBottomSheet(
    context,
    popupWithKeyboard: true,
    PopupFramework(
      title: "who-are-you-question".tr(),
      subtitle: "who-are-you-description".tr(),
      child: RadioItems(
        items: [
          for (SplitPersonSummary personSummary in billSummary)
            personSummary.splitPerson.name
        ],
        initial: null,
        onChanged: (value) async {
          popRoute(context, value);
        },
      ),
    ),
  );
  if (payee == null) return false; // closed without choosing
  String billName = "";
  DateTime? setDateTime;
  dynamic billNameResult = await openBottomSheet(
    context,
    popupWithKeyboard: true,
    SelectTitle(
      selectedTitle: "",
      setSelectedNote: (_) {},
      setSelectedTitle: (_) {},
      setSelectedCategory: (_) {},
      setSelectedSubCategory: (_) {},
      next: () {},
      // --- Note is disabled ---
      // This stuff don't matter
      disableAskForNote: true,
      noteInputController: TextEditingController(),
      setSelectedNoteController: (String note, {bool setInput = true}) {},
      // ------------------------
      setSelectedDateTime: (DateTime date) {
        setDateTime = date;
      },
      customTitleInputWidgetBuilder: (enterTitleFocus) {
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TitleInput(
                    focusNode: enterTitleFocus,
                    resizePopupWhenChanged: true,
                    padding: EdgeInsetsDirectional.zero,
                    setSelectedCategory: (_) {},
                    setSelectedSubCategory: (_) {},
                    alsoSearchCategories: false,
                    setSelectedTitle: (title) {
                      billName = title;
                    },
                    showCategoryIconForRecommendedTitles: false,
                    unfocusWhenRecommendedTapped: false,
                    onSubmitted: (value) {
                      popRoute(context, true);
                    },
                    autoFocus: true,
                  ),
                ),
              ],
            ),
            SizedBox(
              height: 15,
            ),
            Button(
              label: "set-title".tr(),
              onTap: () {
                popRoute(context, true);
              },
            ),
          ],
        );
      },
    ),
  );
  if (billNameResult == null) return false;
  MainAndSubcategory mainAndSubcategory = await selectCategorySequence(
    context,
    selectedCategory: null,
    setSelectedCategory: (_) {},
    selectedSubCategory: null,
    setSelectedSubCategory: (_) {},
    selectedIncomeInitial: null,
    allowReorder: false,
  );
  if (mainAndSubcategory.main?.categoryPk == null) return false;
  // PocketSafe: new names → People; my People's shares go to their loan as a split line (synced if shared)
  await offerSaveNames(context, billSummary.map((s) => s.splitPerson.name).where((n) => n != payee));
  final Map<String, int> peopleShares = {};
  int i = 0;
  await openLoadingPopupTryCatch(() async {
    for (SplitPersonSummary summary in billSummary) {
      String note = "";
      double amountSpentTotal = 0;
      for (BillSplitterItem billSplitterItem in summary.billSplitterItems) {
        SplitPerson? splitPerson;
        for (SplitPerson splitPersonCheck in billSplitterItem.userAmounts) {
          if (splitPersonCheck.name == summary.splitPerson.name) {
            splitPerson = splitPersonCheck;
            break;
          }
        }
        double amountSpent = 0;
        if (splitPerson == null) continue;
        double percentOfTotal = billSplitterItem.evenSplit
            ? billSplitterItem.userAmounts.length == 0
                ? 0
                : 1 / billSplitterItem.userAmounts.length
            : (splitPerson.percent ?? 0) / 100;
        amountSpent = billSplitterItem.cost * multiplierAmount * percentOfTotal;
        amountSpentTotal = amountSpentTotal + amountSpent;
        if (amountSpent == 0) percentOfTotal = 0;
        if (amountSpent == 0) continue;

        note += billSplitterItem.name +
            ": " +
            convertToMoney(mask: false,
              Provider.of<AllWallets>(context, listen: false),
              amountSpent,
            ) +
            (percentOfTotal < 1
                ? (" / " +
                    convertToMoney(mask: false,
                      Provider.of<AllWallets>(context, listen: false),
                      billSplitterItem.cost * multiplierAmount,
                    ))
                : "");
        note += "\n";
      }
      note = note.trim();
      bool isThePayee = summary.splitPerson.name == payee;
      if (!isThePayee && personByName(summary.splitPerson.name) != null) {
        peopleShares[summary.splitPerson.name] = (amountSpentTotal.abs() * 100).round();
        continue;
      }

      Objective? associatedPersonLoan;
      if (appStateSettings["longTermLoansDifferenceFeature"] == true) {
        associatedPersonLoan = await database
            .getPersonsLongTermDifferenceLoanInstance(summary.splitPerson.name);
      }

      await database.createOrUpdateTransaction(
        insert: true,
        Transaction(
          transactionPk: "-1",
          name: isThePayee || associatedPersonLoan != null
              ? billName.trim()
              : (summary.splitPerson.name.trim() + " - " + billName.trim()),
          amount: amountSpentTotal.abs() * -1,
          note: note,
          categoryFk: mainAndSubcategory.main?.categoryPk ?? "0",
          subCategoryFk: mainAndSubcategory.sub?.categoryPk,
          walletFk: appStateSettings["selectedWalletPk"],
          dateCreated:
              (setDateTime ?? DateTime.now()).add(Duration(seconds: i)),
          income: false,
          paid: true,
          type: isThePayee ? null : TransactionSpecialType.credit,
          skipPaid: false,
          objectiveLoanFk: associatedPersonLoan?.objectivePk,
        ),
      );
      i++;
    }
    if (peopleShares.isNotEmpty) {
      // what you paid for them: one real line (matches the bank); what they owe goes to their loans
      await database.createOrUpdateTransaction(
        insert: true,
        Transaction(
          transactionPk: "-1",
          name: billName.trim(),
          amount: peopleShares.values.fold<int>(0, (a, b) => a + b) / -100,
          note: peopleShares.keys.join(", "),
          categoryFk: mainAndSubcategory.main?.categoryPk ?? "0",
          subCategoryFk: mainAndSubcategory.sub?.categoryPk,
          walletFk: appStateSettings["selectedWalletPk"],
          dateCreated: (setDateTime ?? DateTime.now()).add(Duration(seconds: i)),
          income: false,
          paid: true,
          skipPaid: false,
        ),
      );
      for (final e in peopleShares.entries)
        await addToSplitLoan(e.key, e.value, theyOweMe: true, title: billName.trim());
    }
  });
  await offerSyncSplits(context, peopleShares.keys);

  openSnackbar(
    SnackbarMessage(
      icon: appStateSettings["outlinedIcons"]
          ? Icons.done_outlined
          : Icons.done_rounded,
      title: "success-generate-loans".tr(),
      description: "success-generate-loans-description".tr(),
    ),
  );
  resetBill();
  return true;
}

/// One person: what they had and their total; a tap opens each line.
class SummaryPersonRowEntry extends StatefulWidget {
  const SummaryPersonRowEntry({
    required this.splitPersonName,
    required this.total,
    required this.billSplitterItems,
    required this.multiplierAmount,
    super.key,
  });
  final String splitPersonName;
  final double total;
  final List<BillSplitterItem> billSplitterItems;
  final double multiplierAmount;

  @override
  State<SummaryPersonRowEntry> createState() => _SummaryPersonRowEntryState();
}

class _SummaryPersonRowEntryState extends State<SummaryPersonRowEntry> {
  bool isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final muted = getColor(context, "textLight");
    String money(double v) => convertToMoney(mask: false, Provider.of<AllWallets>(context), v);
    final mine = widget.billSplitterItems.where((i) => i.userAmounts.any((u) => u.name == widget.splitPersonName)).toList();
    return InkWell(
      onTap: () => setState(() => isExpanded = !isExpanded),
      child: Container(
        margin: livroSide,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "dividerColor")))),
        child: Column(children: [
          Row(children: [
            PersonAvatar(person: personByName(widget.splitPersonName), label: widget.splitPersonName),
            SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                TextFont(text: widget.splitPersonName, fontSize: 17, fontWeight: FontWeight.bold, maxLines: 1),
                if (!isExpanded) TextFont(text: mine.map((i) => i.name).where((n) => n != "").join(", "), fontSize: 13, textColor: muted, maxLines: 2),
              ]),
            ),
            SizedBox(width: 10),
            TextFont(text: money(widget.total), fontSize: 18, fontWeight: FontWeight.bold),
            SizedBox(width: 6),
            Icon(isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 22, color: muted),
          ]),
          if (isExpanded)
            for (final item in mine)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 52, top: 8),
                child: Row(children: [
                  Expanded(child: TextFont(text: item.name, fontSize: 15, maxLines: 2)),
                  SizedBox(width: 10),
                  TextFont(
                    text: money(billShare(item, widget.splitPersonName, widget.multiplierAmount)) + " / " + money(item.cost * widget.multiplierAmount),
                    fontSize: 14,
                    textColor: muted,
                  ),
                ]),
              ),
        ]),
      ),
    );
  }
}
