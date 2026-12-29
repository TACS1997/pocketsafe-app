import 'dart:math' as math;
// PocketSafe: IRS deductions (Portugal). Each category can have an IRS type; any expense can be changed by hand.
// Settings: psIrsCat = {category or subcategory pk: type | "none"} (a subcategory without one follows its category), psIrsTx = {transactionPk: type | "none"}, psIrsReminded = year.
// The e-Fatura sectors (2026): general 35% up to €250, health 15% up to €1000, education 30% up to €800,
// rent 15% up to €900, care homes 25% up to €403.75; and the VAT sectors ("exigência de fatura"), a share of the
// VAT back, all of them together up to €250. VAT is estimated from each sector's usual rate.
import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/pocketsafe/analysisPages.dart' show MonthPicker, psHeader, psMoney;
import 'package:budget/pocketsafe/features.dart';
import 'package:budget/pocketsafe/psData.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/notificationsGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// (share of the spending, cap) for the main deductions.
const Map<String, (double, double)> irsRules = {
  "gerais": (0.35, 250),
  "saude": (0.15, 1000),
  "educacao": (0.30, 800),
  "habitacao": (0.15, 900),
  "lares": (0.25, 403.75),
};

/// VAT sectors: (usual VAT rate, share of that VAT you get back). Together capped at [irsVatCap].
const Map<String, (double, double)> irsVatRules = {
  "ivaAuto": (0.23, 0.15),
  "ivaMoto": (0.23, 0.15),
  "ivaRestauracao": (0.13, 0.15),
  "ivaCabeleireiro": (0.23, 0.15),
  "ivaVeterinario": (0.23, 0.15),
  "ivaGinasio": (0.23, 0.30),
  "ivaPasses": (0.06, 1.0),
  "ivaLivros": (0.06, 0.15),
  "ivaEspetaculos": (0.06, 0.15),
  "ivaMuseus": (0.06, 0.15),
};
const double irsVatCap = 250;

final List<String> irsTypes = [...irsRules.keys, ...irsVatRules.keys];

/// Pure: the deduction a year's [spent] gives for [type] on its own (VAT sectors before the shared cap).
double irsDeduction(String type, double spent) {
  final r = irsRules[type];
  if (r != null) return math.min(spent * r.$1, r.$2);
  final v = irsVatRules[type];
  if (v == null) return 0;
  return math.min(spent * v.$1 / (1 + v.$1) * v.$2, irsVatCap);
}

/// Pure: the year's total from the spending per type, with the VAT sectors' shared €250 cap.
double irsEstimate(Map<String, double> spent) {
  double main = 0, vat = 0;
  spent.forEach((t, v) => irsRules.containsKey(t) ? main += irsDeduction(t, v) : vat += irsDeduction(t, v));
  return main + math.min(vat, irsVatCap);
}

Map<String, String> _catTypes() => Map<String, String>.from(appStateSettings["psIrsCat"] ?? {});
Map<String, String> _txTypes() => Map<String, String>.from(appStateSettings["psIrsTx"] ?? {});

String? irsTypeOf(Transaction t) {
  final o = _txTypes()[t.transactionPk] ?? _catTypes()[t.subCategoryFk] ?? _catTypes()[t.categoryFk];
  if (o == null || o == "none") return null;
  return o == "cultura" ? "ivaRestauracao" : o; // "cultura" was the one VAT type before 0.18.1
}

/// [same]: also offers "same as the category" (returns "").
Future<String?> _pickType(BuildContext context, {bool same = false}) async {
  String? picked;
  await openBottomSheet(
    context,
    PopupFramework(
      hasPadding: false,
      title: "ps-irs-type".tr(),
      child: Column(children: [
        if (same)
          SettingsContainer(title: "ps-irs-same".tr(), icon: Icons.subdirectory_arrow_right_rounded, onTap: () {
            picked = "";
            Navigator.pop(context);
          }),
        for (final t in irsTypes) ...[
          if (t == irsVatRules.keys.first) psHeader("ps-irs-vat"),
          SettingsContainer(title: "ps-irs-$t".tr(), icon: Icons.receipt_long_rounded, onTap: () {
            picked = t;
            Navigator.pop(context);
          }),
        ],
        SettingsContainer(title: "ps-irs-none".tr(), icon: Icons.block_rounded, onTap: () {
          picked = "none";
          Navigator.pop(context);
        }),
      ]),
    ),
  );
  return picked;
}

class IrsPage extends StatefulWidget {
  const IrsPage({super.key});
  @override
  State<IrsPage> createState() => _IrsPageState();
}

class _IrsPageState extends State<IrsPage> {
  DateTime year = DateTime(DateTime.now().year);
  PsData? data;
  String? open;

  @override
  void initState() {
    super.initState();
    psData(fresh: true).then((d) => mounted ? setState(() => data = d) : null);
  }

  Widget _category(TransactionCategory c) {
    final types = _catTypes(), type = types[c.categoryPk], sub = c.mainCategoryPk != null;
    return LivroRow(
      title: c.name,
      value: type == null ? (sub ? "ps-irs-same" : "ps-form-choose").tr() : "ps-irs-${type == "cultura" ? "ivaRestauracao" : type}".tr(),
      valueColour: type == null ? getColor(context, "textLight") : Theme.of(context).colorScheme.primary,
      onTap: () async {
        final p = await _pickType(context, same: sub);
        if (p == null) return;
        // "none" is kept only for a subcategory, where it goes against its category
        p == "" || (p == "none" && !sub) ? types.remove(c.categoryPk) : types[c.categoryPk] = p;
        await updateSettings("psIrsCat", types, updateGlobalState: false);
        setState(() {});
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    final byType = <String, List<Transaction>>{};
    if (d != null) {
      for (final t in d.all) {
        if (!t.paid || t.income || t.amount >= 0 || t.dateCreated.year != year.year) continue;
        final type = irsTypeOf(t);
        if (type != null) (byType[type] ??= []).add(t);
      }
    }
    double total(String type) => (byType[type] ?? []).fold(0.0, (a, t) => a - t.amount);
    final estimate = irsEstimate({for (final t in irsTypes) t: total(t)});
    final cats = d?.categories.values.where((c) => !c.income && c.mainCategoryPk == null).toList() ?? [];
    return PageFramework(
      title: "ps-f-irs".tr(),
      dragDownToDismiss: true,
      horizontalPaddingConstrained: true,
      listWidgets: [
        MonthPicker(month: year, year: true, onChanged: (y) => setState(() => year = y)),
        if (d == null) Center(child: CircularProgressIndicator()),
        if (d != null) ...[
          LivroBig(psMoney(context, estimate), sub: "ps-irs-estimate".tr(), colour: getColor(context, "incomeAmount")),
          LivroNote("ps-irs-note".tr()),
          Padding(padding: livroSide, child: LivroRule(ink: true)),
          for (final type in irsTypes) ...[
            if (type == irsVatRules.keys.first) ...[
              psHeader("ps-irs-vat"),
              LivroNote("ps-irs-vat-desc".tr()),
            ],
            if (irsRules[type] == null)
              LivroRow(
                title: "ps-irs-$type".tr(),
                sub: "ps-irs-vat-back".tr(namedArgs: {
                  "amount": psMoney(context, irsDeduction(type, total(type))),
                  "pct": "${(irsVatRules[type]!.$2 * 100).round()}",
                }),
                value: psMoney(context, total(type)),
                onTap: () => setState(() => open = open == type ? null : type),
              )
            else
              LivroBarRow(
                title: "ps-irs-$type".tr(),
                value: psMoney(context, total(type)),
                part: irsDeduction(type, total(type)) / irsRules[type]!.$2,
                colour: irsDeduction(type, total(type)) >= irsRules[type]!.$2 ? getColor(context, "incomeAmount") : null,
                sub: "ps-irs-deduction".tr(namedArgs: {
                  "amount": psMoney(context, irsDeduction(type, total(type))),
                  "cap": psMoney(context, irsRules[type]!.$2),
                }),
                onTap: () => setState(() => open = open == type ? null : type),
              ),
            if (open == type)
              for (final t in byType[type] ?? <Transaction>[])
                LivroRow(
                  title: t.name,
                  sub: DateFormat.yMMMd(context.locale.toString()).format(t.dateCreated),
                  value: psMoney(context, t.amount),
                  titleColour: Theme.of(context).colorScheme.primary,
                  onTap: () async {
                    final p = await _pickType(context);
                    if (p == null) return;
                    await updateSettings("psIrsTx", {..._txTypes(), t.transactionPk: p}, updateGlobalState: false);
                    setState(() {});
                  },
                ),
          ],
          psHeader("ps-irs-cats"),
          LivroNote("ps-irs-cats-desc".tr()),
          for (final c in cats) ...[
            _category(c),
            for (final s in d.categories.values) if (s.mainCategoryPk == c.categoryPk) Padding(padding: const EdgeInsetsDirectional.only(start: 20), child: _category(s)),
          ],
        ],
        SizedBox(height: 40),
      ],
    );
  }
}

/// Once a year, from 10 February: remind to check the invoices in e-Fatura (deadline at the start of March).
Future psIrsReminder() async {
  if (!psOn("irs")) return;
  final now = DateTime.now();
  if (now.month != 2 || now.day < 10 || appStateSettings["psIrsReminded"] == now.year) return;
  await updateSettings("psIrsReminded", now.year, updateGlobalState: false);
  await flutterLocalNotificationsPlugin.show(76001, "ps-irs-remind-title".tr(), "ps-irs-remind-body".tr(),
      NotificationDetails(android: AndroidNotificationDetails("psAlerts", "Alerts", importance: Importance.high)));
}
