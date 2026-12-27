// PocketSafe: every extra can be switched off in Settings → Features (all on by default).
// Setting psFeatures = {key: false} for the ones turned off.
import 'package:budget/colors.dart' show getColor;
import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:drift/drift.dart' show Value;
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

bool psOn(String key) => ((appStateSettings["psFeatures"] ?? {}) as Map)[key] != false;

Future setPsOn(String key, bool on) {
  final m = Map<String, dynamic>.from(appStateSettings["psFeatures"] ?? {});
  on ? m.remove(key) : m[key] = false;
  return updateSettings("psFeatures", m, updateGlobalState: true);
}

/// (key, icon) in the order shown; texts are ps-f-<key> and ps-f-<key>-desc.
const List<(String, IconData)> psFeatureList = [
  ("leftToSpend", Icons.account_balance_wallet_rounded),
  ("goalMonthly", Icons.savings_rounded),
  ("budgetSuggest", Icons.auto_graph_rounded),
  ("budgetCap", Icons.vertical_align_top_rounded),
  ("billCalendar", Icons.calendar_month_rounded),
  ("unplanned", Icons.help_outline_rounded),
  ("categoryFirst", Icons.category_rounded),
  ("rules", Icons.rule_rounded),
  ("roundUps", Icons.toll_rounded),
  ("salarySort", Icons.call_split_rounded),
  ("priceRise", Icons.trending_up_rounded),
  ("duplicates", Icons.content_copy_rounded),
  ("unusual", Icons.warning_amber_rounded),
  ("coverCheck", Icons.account_balance_wallet_rounded),
  ("bankSync", Icons.account_balance_rounded),
  ("debtPlanner", Icons.trending_down_rounded),
  ("irs", Icons.receipt_long_rounded),
  ("receiptQr", Icons.qr_code_scanner_rounded),
  ("mbRefs", Icons.pin_rounded),
  ("settleUp", Icons.handshake_rounded),
  ("repeatingSplits", Icons.repeat_rounded),
  ("household", Icons.family_restroom_rounded),
  ("netWorthChart", Icons.show_chart_rounded),
  ("reports", Icons.summarize_rounded),
  ("moneyFlow", Icons.account_tree_rounded),
  ("heatmap", Icons.grid_on_rounded),
  ("noSpend", Icons.local_fire_department_rounded),
  ("perShop", Icons.storefront_rounded),
  ("ageOfMoney", Icons.hourglass_bottom_rounded),
  ("warranty", Icons.verified_user_rounded),
  ("wishlist", Icons.favorite_border_rounded),
  ("tips", Icons.lightbulb_outline_rounded),
  ("partnerInTotals", Icons.people_outline_rounded),
];

/// The same features by what they're for, on the Features page.
const List<(String, List<String>)> psFeatureGroups = [
  ("money", ["leftToSpend", "budgetCap", "budgetSuggest", "goalMonthly", "wishlist"]),
  ("bills", ["billCalendar", "coverCheck", "priceRise", "debtPlanner"]),
  ("adding", ["categoryFirst", "unplanned", "duplicates", "unusual", "receiptQr", "mbRefs", "warranty"]),
  ("auto", ["bankSync", "rules", "roundUps", "salarySort", "tips"]),
  ("people", ["settleUp", "repeatingSplits", "household", "partnerInTotals"]),
  ("reports", ["reports", "irs", "netWorthChart", "moneyFlow", "heatmap", "noSpend", "perShop", "ageOfMoney"]),
];

/// Listed but not built yet (owner: keep as options for later).
const List<(String, IconData)> psFeaturesLater = [
  ("envelope", Icons.mail_outline_rounded),
];

class FeaturesPage extends StatefulWidget {
  const FeaturesPage({super.key});
  @override
  State<FeaturesPage> createState() => _FeaturesPageState();
}

class _FeaturesPageState extends State<FeaturesPage> {
  // the partner account is the one extra that's off unless chosen
  bool isOn(String key) => key == "partnerInTotals" ? appStateSettings["psPartnerInTotals"] == true : psOn(key);
  Future turn(String key) async {
    final on = !isOn(key);
    await (key == "partnerInTotals" ? applyPartnerInTotals(on) : setPsOn(key, on));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return PageFramework(
      title: "ps-area-features".tr(),
      dragDownToDismiss: true,
      horizontalPaddingConstrained: true,
      listWidgets: [
        for (final (group, keys) in psFeatureGroups) ...[
          LivroHeading("ps-fg-$group".tr(),
              end: TextFont(
                text: "ps-of-count".tr(namedArgs: {"on": "${keys.where(isOn).length}", "all": "${keys.length}"}),
                fontSize: 14,
                textColor: getColor(context, "textLight"),
              )),
          for (final key in keys)
            LivroRow(
              title: "ps-f-$key".tr(),
              sub: "ps-f-$key-desc".tr(),
              onTap: () => turn(key),
              end: Padding(padding: const EdgeInsetsDirectional.only(start: 12), child: LivroSwitch(value: isOn(key), onTap: () => turn(key))),
            ),
        ],
        LivroHeading("ps-f-later".tr()),
        for (final (key, _) in psFeaturesLater)
          LivroRow(title: "ps-f-$key".tr(), sub: "ps-f-$key-desc".tr(), titleColour: getColor(context, "textLight")),
        SizedBox(height: 40),
      ],
    );
  }
}

/// The "Shared" account (other people's lines) in the Home net worth: Cashew counts the accounts pinned to
/// NetWorth, so pin or unpin it (pinning every other account first when "all accounts" was on).
Future applyPartnerInTotals(bool on) async {
  await updateSettings("psPartnerInTotals", on, updateGlobalState: true);
  final String? partner = appStateSettings["psPartnerWallet"];
  if (partner == null) return;
  final all = appStateSettings["netWorthAllWallets"] == true;
  for (final w in await database.getAllWallets()) {
    final d = [...(w.homePageWidgetDisplay ?? <HomePageWidgetDisplay>[])];
    final want = w.walletPk == partner ? on : (all || d.contains(HomePageWidgetDisplay.NetWorth));
    d.remove(HomePageWidgetDisplay.NetWorth);
    if (want) d.add(HomePageWidgetDisplay.NetWorth);
    await database.createOrUpdateWallet(w.copyWith(homePageWidgetDisplay: Value(d)));
  }
  if (all) await updateSettings("netWorthAllWallets", false, updateGlobalState: true);
}
