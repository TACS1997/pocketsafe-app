import 'package:budget/pocketsafe/splitSync.dart';
import 'package:budget/pocketsafe/features.dart' show psOn;
import 'package:budget/pocketsafe/repeatSplits.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/addWalletPage.dart';
import 'package:budget/pocketsafe/catchingPage.dart';
import 'package:budget/pocketsafe/splitModel.dart';
import 'package:budget/pocketsafe/splitLoans.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/selectAmount.dart';
import 'package:budget/pocketsafe/slip.dart';
import 'package:budget/pocketsafe/slipForm.dart';
import 'package:budget/widgets/saveBottomButton.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/pocketsafe/autoSettings.dart' show pickWallet;
import 'package:budget/pocketsafe/people.dart' show PersonAvatar, personByName;
import 'package:budget/widgets/util/appLinks.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;
import 'package:provider/provider.dart';

String _who(String id) => id == me ? "ps-split-me".tr() : id;

Future<String?> askText(BuildContext context, String title, {String initial = ""}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.sentences),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: Text("cancel".tr())),
        FilledButton.tonal(onPressed: () => Navigator.pop(d, c.text.trim()), child: Text("ok".tr())),
      ],
    ),
  );
}

/// [money] false: a plain number (a percentage, rate, months or day): Cashew's numbers-only keypad, no
/// calculator keys and no currency sign; [suffix] (e.g. "%") is shown after the number.
Future<double?> askAmount(BuildContext context, String title, {double initial = 0, bool money = true, String suffix = ""}) async {
  double amount = initial;
  bool done = false;
  void finish() {
    done = true;
    popRoute(context);
  }

  await openBottomSheet(
    context,
    PopupFramework(
      title: title,
      child: money
          ? SelectAmount(
              amountPassed: initial == 0 ? "0" : removeTrailingZeroes(initial.toString()),
              allowZero: true,
              onlyShowCurrencyIcon: true,
              setSelectedAmount: (a, _) => amount = a.abs(),
              next: finish,
              nextLabel: "set-amount".tr(),
            )
          : SelectAmountValue(
              amountPassed: initial == 0 ? "" : removeTrailingZeroes(initial.toString()),
              allowZero: true,
              suffix: suffix,
              setSelectedAmount: (a, _) => amount = a.abs(),
              next: finish,
              nextLabel: "ps-form-set".tr(),
            ),
    ),
  );
  return done ? amount : null;
}

/// New split expense. Prefilled when opened from the add-transaction screen.
class SplitEntryPage extends StatefulWidget {
  const SplitEntryPage({this.title, this.amount, this.categoryPk, this.walletPk, super.key});
  final String? title, categoryPk, walletPk;
  final double? amount;
  @override
  State<SplitEntryPage> createState() => _SplitEntryPageState();
}

class _SplitEntryPageState extends State<SplitEntryPage> {
  List<String> known = [];
  Map<String, List<String>> groups = splitGroups();
  late final TextEditingController title = TextEditingController(text: widget.title ?? "");
  late double amount = (widget.amount ?? 0).abs();
  String paidBy = me;
  List<String> people = [me];
  String mode = "equal";
  final Map<String, TextEditingController> values = {};
  TransactionCategory? category, subcategory;
  late String walletPk = widget.walletPk ?? appStateSettings["selectedWalletPk"];
  bool repeat = false;

  @override
  void initState() {
    super.initState();
    splitPeople().then((n) => setState(() => known = n));
    if (widget.categoryPk != null)
      database.getCategoryInstanceOrNull(widget.categoryPk!).then((c) => setState(() => category = c));
  }

  Map<String, int> shares() => splitAmounts((amount * 100).round(), people, mode,
      {for (final p in people) p: (double.tryParse((values[p]?.text ?? "").replaceAll(",", ".")) ?? 0) * (mode == "exact" ? 100 : 1)});

  Future save() async {
    final s = shares();
    final int total = (amount * 100).round();
    if (title.text.trim().isEmpty || total == 0 || people.length < 2) {
      openSnackbar(SnackbarMessage(title: "ps-split-incomplete".tr(), icon: Icons.warning_rounded));
      return;
    }
    if (s.values.fold<int>(0, (a, b) => a + b) != total) {
      openSnackbar(SnackbarMessage(title: "ps-split-doesnt-add-up".tr(), icon: Icons.warning_rounded));
      return;
    }
    if (paidBy == me && category == null) {
      final picked = await selectCategorySequence(context,
          selectedCategory: null, setSelectedCategory: (_) {}, selectedSubCategory: null, setSelectedSubCategory: (_) {},
          selectedIncomeInitial: false, allowReorder: false, fullSnap: true);
      if (picked.main == null) return;
      category = picked.main;
      subcategory = picked.sub;
    }
    if (paidBy == me) {
      // One real line for the whole amount (matches the bank); each friend's share goes to their loan.
      await processAddTransactionFromParams(context, {
        "title": title.text.trim(),
        "amount": (-total / 100).toString(),
        "walletPk": walletPk,
        "categoryPk": category!.categoryPk,
        if (subcategory != null) "subcategoryPk": subcategory!.categoryPk,
      }, quiet: true);
      for (final p in people)
        if (p != me) await addToSplitLoan(p, s[p] ?? 0, theyOweMe: true, walletPk: walletPk, title: title.text.trim());
    } else {
      // Someone else paid: your share is a debt to them, spending when you pay it.
      await addToSplitLoan(paidBy, s[me] ?? 0, theyOweMe: false, title: title.text.trim());
    }
    if (repeat)
      await addRepeatSplit({
        "title": title.text.trim(),
        "total": total,
        "shares": s,
        "paidBy": paidBy,
        "walletPk": walletPk,
        "categoryPk": category?.categoryPk,
        "subcategoryPk": subcategory?.categoryPk,
      });
    // PocketSafe: new names → People; People with a Gmail → share their loan (asked once)
    final others = [...people, paidBy].where((p) => p != me);
    await offerSaveNames(context, others);
    if (mounted) await offerSyncSplits(context, others);
    if (mounted) Navigator.pop(context, true);
  }

  Future addPerson() async {
    final n = await askText(context, "ps-split-add-person".tr());
    if (n == null || n.isEmpty) return;
    setState(() {
      if (!known.contains(n)) known.add(n);
      if (!people.contains(n)) people.add(n);
    });
  }

  Future saveGroup() async {
    final n = await askText(context, "ps-split-new-group".tr());
    if (n == null || n.isEmpty) return;
    groups[n] = people.where((p) => p != me).toList();
    await saveSplitGroups(groups);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final allPeople = [me, ...known.where((n) => n != me)];
    final s = shares();
    final names = groups.keys.toList(), accent = Theme.of(context).colorScheme.primary;
    const modes = ["equal", "exact", "percent", "shares"];
    return PageFramework(
      title: "ps-split-new-entry".tr(),
      dragDownToDismiss: true,
      resizeToAvoidBottomInset: true,
      actions: [IconButton(tooltip: "ps-split-add-person".tr(), icon: Icon(Icons.person_add_rounded), onPressed: addPerson)],
      staticOverlay: Align(
        alignment: AlignmentDirectional.bottomCenter,
        child: SaveBottomButton(label: "ps-form-save".tr(), onTap: save),
      ),
      listWidgets: [
        SlipAmount(caughtMoney(context, (amount * 100).round(), mask: false), onTap: () async {
          final a = await askAmount(context, "amount".tr(), initial: amount);
          if (a != null) setState(() => amount = a);
        }),
        SlipName(controller: title, onChanged: (_) {}),
        if (paidBy == me)
          SlipLine(
            label: "category".tr().capitalizeFirst,
            value: category == null ? "ps-cards-choose-category".tr() : category!.name + (subcategory == null ? "" : ", " + subcategory!.name),
            empty: category == null,
            onTap: () async {
              final picked = await selectCategorySequence(context,
                  selectedCategory: category, setSelectedCategory: (_) {}, selectedSubCategory: subcategory, setSelectedSubCategory: (_) {},
                  selectedIncomeInitial: false, allowReorder: false, fullSnap: true);
              if (picked.main != null) setState(() {
                category = picked.main;
                subcategory = picked.sub;
              });
            },
          ),
        if (paidBy == me && Provider.of<AllWallets>(context).list.length > 1)
          SlipLine(
            label: "account".tr().capitalizeFirst,
            value: Provider.of<AllWallets>(context).list.where((w) => w.walletPk == walletPk).firstOrNull?.name ?? "",
            onTap: () async {
              final pk = await pickWallet(context);
              if (pk != null) setState(() => walletPk = pk);
            },
          ),
        LivroHeading("ps-split-who-paid".tr()),
        LivroTags(
          [for (final p in allPeople) _who(p)],
          selected: {allPeople.indexOf(paidBy)},
          onTap: (i) => setState(() {
            paidBy = allPeople[i];
            if (!people.contains(paidBy)) people.add(paidBy);
          }),
        ),
        LivroHeading("ps-split-with".tr()),
        LivroTags(
          [for (final p in allPeople) _who(p)],
          selected: {for (final (i, p) in allPeople.indexed) if (people.contains(p)) i},
          onTap: (i) => setState(() => people.contains(allPeople[i]) ? people.remove(allPeople[i]) : people.add(allPeople[i])),
        ),
        if (groups.isNotEmpty) ...[
          LivroNote("ps-split-groups".tr()),
          LivroTags(
            names,
            top: 0,
            selected: {for (final (i, g) in names.indexed) if (groups[g]!.every(people.contains) && people.length == groups[g]!.length + 1) i},
            onTap: (i) => setState(() {
              people = [me, ...groups[names[i]]!];
              for (final n in groups[names[i]]!) if (!known.contains(n)) known.add(n);
            }),
            onLongPress: (i) async {
              groups.remove(names[i]);
              await saveSplitGroups(groups);
              setState(() {});
            },
          ),
        ],
        LivroRow(title: "ps-split-add-person".tr(), titleColour: accent, onTap: addPerson),
        if (people.length > 2) LivroRow(title: "ps-split-save-group".tr(), titleColour: accent, onTap: saveGroup),
        LivroHeading("ps-split-each".tr()),
        LivroTags([for (final m in modes) "ps-split-mode-$m".tr()], selected: {modes.indexOf(mode)}, onTap: (i) => setState(() => mode = modes[i])),
        for (final p in people)
          LivroBarRow(
            key: ValueKey(p),
            before: p == me ? LivroFace(_who(p), colour: Theme.of(context).colorScheme.primary, size: 30) : PersonAvatar(person: personByName(p), label: p, size: 30),
            title: _who(p),
            value: caughtMoney(context, s[p] ?? 0, mask: false),
            part: amount == 0 ? 0 : ((s[p] ?? 0) / (amount * 100)).clamp(0, 1).toDouble(),
            end: mode == "equal"
                ? null
                : Container(
                    width: 84,
                    margin: const EdgeInsetsDirectional.only(start: 12),
                    child: TextField(
                      controller: values.putIfAbsent(p, () => TextEditingController()),
                      keyboardType: TextInputType.numberWithOptions(decimal: true),
                      textAlign: TextAlign.end,
                      decoration: InputDecoration(isDense: true, suffixText: mode == "percent" ? "%" : mode == "shares" ? "×" : "€"),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
          ),
        if (psOn("repeatingSplits"))
          LivroRow(
            title: "ps-split-repeat".tr(),
            sub: "ps-split-repeat-desc".tr(),
            end: LivroSwitch(value: repeat, onTap: () => setState(() => repeat = !repeat)),
            onTap: () => setState(() => repeat = !repeat),
          ),
        SizedBox(height: 100),
      ],
    );
  }
}
