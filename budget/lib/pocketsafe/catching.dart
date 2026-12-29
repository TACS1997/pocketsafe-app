import 'package:budget/pocketsafe/budgetCap.dart' show startBudgetCap;
import 'package:budget/pocketsafe/repeatSplits.dart' show runRepeatSplits;
import 'package:budget/pocketsafe/irs.dart' show psIrsReminder;
import 'package:budget/pocketsafe/autoSettings.dart' show psRoundUpReminder;
import 'package:budget/pocketsafe/shareInvites.dart';
import 'package:budget/pocketsafe/insights.dart';
import 'package:budget/pocketsafe/sharing.dart';
import 'package:budget/pocketsafe/splitLoans.dart';
import 'package:budget/struct/iconObjects.dart';
import 'package:flutter/scheduler.dart';
// PocketSafe purchase catching (not in Cashew): the native listener reads payment notifications; here the
// ones you save on the filled-in Add page become transactions. Nothing is added without the user's tap.
import 'package:budget/main.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/pocketsafe/shopCategories.dart';
import 'package:budget/pocketsafe/bankLink.dart' show startBankChecks;
import 'package:budget/pocketsafe/coverCheck.dart';
import 'package:budget/pocketsafe/lowBalance.dart';
import 'package:budget/pocketsafe/debts.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/util/appLinks.dart';
import 'package:budget/pocketsafe/dailyBackup.dart';
import 'package:budget/pocketsafe/native.dart';
import 'package:budget/pocketsafe/recorded.dart';
import 'package:budget/pocketsafe/arrived.dart';
import 'package:budget/pocketsafe/statementPage.dart' show openStatementCheck;
import 'package:budget/pocketsafe/caughtInfo.dart';
import 'package:budget/pocketsafe/statementCsv.dart' show bankLineName, cleanStatementTitle, readableBankName, statementPlain;
import 'package:budget/pocketsafe/shopNames.dart';
import 'package:budget/pocketsafe/autoFeatures.dart' show psRuleFor;
import 'package:budget/database/tables.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

bool _syncing = false;

/** PocketSafe defaults that also apply to phones that already have saved settings (once each). */
bool _seeding = false;
void applyPocketSafeDefaults() {
  translateDefaultCategoryNames().catchError((e) => print("PocketSafe category names: $e"));
  if (appStateSettings["psDefaults1"] != true) {
    updateSettings("forceSmallHeader", true, updateGlobalState: true);
    updateSettings("psDefaults1", true, updateGlobalState: false);
  }
  if (appStateSettings["psDefaults2"] != true) {
    updateSettings("showFAQAndHelpLink", false, updateGlobalState: false);
    updateSettings("showBillSplitterShortcut", true, updateGlobalState: false);
    updateSettings("psDefaults2", true, updateGlobalState: false);
  }
  if (appStateSettings["psDefaults3"] != true && !_seeding) {
    _seeding = true;
    seedShopCategories().then((done) {
      if (done) updateSettings("psDefaults3", true, updateGlobalState: false);
    }).catchError((e) => print("PocketSafe seeding: $e")).whenComplete(() => _seeding = false);
  }
}

/// Diagnostics build only (--dart-define=PS_FRAMELOG=true): logs every frame to logcat as "PSFRAME".
void logSlowFrames() {
  if (!const bool.fromEnvironment("PS_FRAMELOG")) return;
  SchedulerBinding.instance.addTimingsCallback((timings) {
    for (final t in timings) {
      print("PSFRAME total=${t.totalSpan.inMilliseconds} build=${t.buildDuration.inMilliseconds} raster=${t.rasterDuration.inMilliseconds}");
    }
  });
}

/// Decodes the 277 category icons in the background after start-up, a few per frame, so the icon picker and
/// category grids open without decoding them all at once (that was the lag when icons open).
Future precacheCategoryIcons() async {
  await Future.delayed(Duration(seconds: 6));
  final BuildContext? c = navigatorKey.currentContext;
  if (c == null) return;
  for (final i in iconObjects) {
    if (!c.mounted) return;
    await precacheImage(AssetImage("assets/categories/" + i.icon), c);
    await Future.delayed(Duration(milliseconds: 8));
  }
}

void initPocketSafeCatching() {
  logSlowFrames();
  applyPocketSafeDefaults();
  watchLowBalances();
  watchDebtLoans();
  migrateOldSplits();
  startSharingSync();
  startBudgetCap();
  precacheCategoryIcons();
  Future.delayed(Duration(seconds: 5), dailyBackup);
  Future.delayed(Duration(seconds: 5), () async {
    await refreshRollovers();
    await showMonthlySummary();
    await psIrsReminder();
    await psRoundUpReminder();
    await runRepeatSplits();
    while (!entireAppLoaded) await Future.delayed(Duration(milliseconds: 500));
    startCoverCheck();
    startBankChecks();
  });
  pocketSafeChannel.setMethodCallHandler((call) async {
    if (call.method == "caughtChanged") syncCaught();
    if (call.method == "caughtArrived" && entireAppLoaded && navigatorKey.currentContext != null) return caughtArrived(call.arguments);
  });
  syncCaught();
}

Map<String, dynamic> psLearned(String key) => Map<String, dynamic>.from(appStateSettings[key] ?? {});
Map<String, dynamic> _learned(String key) => Map<String, dynamic>.from(appStateSettings[key] ?? {});
String? _card(Caught c) => caughtCard(c.text) == null ? null : "card:${caughtCard(c.text)}";

/** Params for Cashew's app-link "add transaction" code: the name you gave this shop before (else tidied), the
 * category you used for it, the account you used for this card or app, the time written in the text, and the
 * notification's own text as the note. */
Future<Map<String, String?>> caughtParams(Caught c) async {
  final String title = (c.named ? _learned("psCatchNames")[caughtKey(c.merchant)] : null) ?? bankLineName(c.merchant, pt: _pt);
  final similar = await database.getSimilarAssociatedTitles(title: title, limit: 1, tryToCompleteSearch: true);
  final rule = psRuleFor(title) ?? psRuleFor(c.text); // your "if this then that" rules win over what was learned
  final String? walletPk = caughtWallet(c, title);
  return {
    "title": title,
    "amount": (c.cents / 100).toString(),
    // A direct debit is still to come: scheduled for its day (today when the email didn't say; you can change it).
    if (c.isDebit) "type": "upcoming",
    "date": (c.isDebit ? (c.due ?? DateTime.now()).copyWith(hour: 12) : caughtTime(c.text, c.time)).toIso8601String(),
    "notes": c.text.trim(),
    if (rule?["categoryPk"] != null) ...{"categoryPk": rule!["categoryPk"], if (rule["subcategoryPk"] != null) "subcategoryPk": rule["subcategoryPk"]}
    // Balance Correction ("0") is never suggested: it would become a transfer to another account
    else if (similar.isNotEmpty && similar.first.category.categoryPk != "0") "categoryPk": similar.first.category.categoryPk
    else ...?(await guessedCategory(title, c.merchant, c.cents > 0)),
    if (walletPk != null) "walletPk": walletPk,
  };
}

/** Adds the ones the old Add button left, and opens the Add page for the one you tapped (once the app has loaded). */
Future syncCaught() async {
  if (_syncing) return;
  _syncing = true;
  try {
    for (int i = 0; i < 40 && (!entireAppLoaded || navigatorKey.currentContext == null); i++) {
      await Future.delayed(Duration(milliseconds: 250));
    }
    final BuildContext? context = navigatorKey.currentContext;
    if (context == null) return;
    await forgetSwappedNames();
    await renameBankTexts();
    final List<Caught> all = await nativeCaught();
    for (final Caught c in all.where((c) => c.state == "add")) {
      final result = await processAddTransactionFromParams(context, await caughtParams(c));
      // No category chosen (new shop and the user closed the picker): it stays waiting in Purchase catching.
      await setCaughtState(c.id, result != null ? "done" : "new");
    }
    final int? editId = await takeCaughtEdit();
    await settleCaught(but: editId); // you tapped that one: it opens, whatever is found
    final Caught? edit = all.where((c) => c.id == editId).firstOrNull;
    if (edit != null) syncEdit(edit); // not awaited: the page stays open without holding up the next sync
    // A statement opened or shared from the email, or "Add" on "Your statement arrived" ("" = choose the file)
    final String? statement = await pocketSafeChannel.invokeMethod<String>("takeStatement");
    if (statement != null) openStatementCheck(context, path: statement.isEmpty ? null : statement);
  } finally {
    _syncing = false;
  }
}

/** Opens Cashew's normal Add page filled in with [params]; the transaction saved there, or null if closed without saving. */
Future<Transaction?> addViaPage(BuildContext context, Map<String, String?> params) async {
  final DateTime opened = DateTime.now().subtract(Duration(seconds: 1)); // the database keeps whole seconds
  final before = await transactionPks();
  await processAddTransactionRouteFromParams(context, params);
  return firstAdded(before, opened);
}

Future<Set<String>> transactionPks() async {
  final pk = database.transactions.transactionPk;
  return {for (final r in await (database.selectOnly(database.transactions)..addColumns([pk])).get()) r.read(pk)!};
}

/** The first transaction saved since [opened] that wasn't there [before]: adding lines one after the other, the one
 * saved just before is as recent. */
Future<Transaction?> firstAdded(Set<String> before, DateTime opened) async =>
    (await (database.select(database.transactions)
              ..where((t) => t.dateTimeModified.isBiggerOrEqualValue(opened))
              ..orderBy([(t) => OrderingTerm.asc(t.dateTimeModified)]))
            .get())
        .where((t) => !before.contains(t.transactionPk))
        .firstOrNull;

/** Up to 0.27.0 a line added right after another taught that other one's name; those are forgotten, once. */
Future forgetSwappedNames() async {
  if (appStateSettings["psNamesFixed"] == true) return;
  final names = _learned("psCatchNames");
  if (names.isNotEmpty) {
    final notes = [for (final t in await database.select(database.transactions).get()) if (t.note != "") t.note];
    await updateSettings("psCatchNames", namesWithoutSwaps(names, notes), updateGlobalState: false);
  }
  await updateSettings("psNamesFixed", true, updateGlobalState: false);
}

/** Your category for what a shop's name says it is ("Farmácia…", "Continente"), for one you never used before. */
Future<Map<String, String>?> guessedCategory(String name, String bankText, bool income) async {
  final kind = shopKind(name, income: income) ?? shopKind(cleanStatementTitle(bankText), income: income);
  if (kind == null) return null;
  final all = (await database.getAllCategories(includeSubCategories: true)).where((c) => c.income == income && c.categoryPk != "0");
  final cat = categoryForKind(kind, all, (c) => c.name, (c) => c.iconName);
  return cat == null ? null : {"categoryPk": cat.mainCategoryPk ?? cat.categoryPk, if (cat.mainCategoryPk != null) "subcategoryPk": cat.categoryPk};
}

bool get _pt => navigatorKey.currentContext?.locale.languageCode == "pt";

/** Once: lines still called by the bank's codes get the readable name new ones have. Only when the name is the bank's
 * text, kept in the note; what was learned under the old name (category, name for a shop) moves to the new one. */
Future renameBankTexts() async {
  if (appStateSettings["psNamesReadable"] == true) return;
  Set<String> words(String s) => statementPlain(s).split(RegExp(r"[^a-z0-9]+")).where((w) => w != "").toSet();
  final renamed = <String, String>{};
  for (final t in await database.select(database.transactions).get()) {
    final read = readableBankName(t.name, pt: _pt);
    // a plain shop name only when the note has it in the bank's capitals: not one you typed
    final banks = read != null
        ? words(t.note).containsAll(words(t.name))
        : t.name.trim().contains(" ") && t.note.replaceAll(RegExp(r"\s+"), " ").contains(t.name.trim().toUpperCase());
    final name = read ?? shortShopName(t.name);
    if (name == t.name || !banks) continue;
    renamed[t.name.toLowerCase()] = name;
    await database.createOrUpdateTransaction(t.copyWith(name: name));
  }
  final titles = await database.getAllAssociatedTitles();
  final known = {for (final a in titles) a.title.toLowerCase()};
  for (final a in titles) {
    final name = renamed[a.title.toLowerCase()] ?? readableBankName(a.title, pt: _pt);
    if (name != null && known.add(name.toLowerCase())) await database.createOrUpdateAssociatedTitle(a.copyWith(title: name));
  }
  await updateSettings("psCatchNames",
      {for (final e in _learned("psCatchNames").entries) e.key: renamed["${e.value}".toLowerCase()] ?? readableBankName("${e.value}", pt: _pt) ?? e.value}, updateGlobalState: false);
  await updateSettings("psNamesReadable", true, updateGlobalState: false);
}

/** Opens Cashew's add-transaction page filled in with the caught payment. Saved: done, and the account and shop name
 * you chose are learned for next time. Closed without saving: it stays waiting in Purchase catching. */
Future syncEdit(Caught c) async {
  final BuildContext? context = navigatorKey.currentContext;
  if (context == null) return;
  final params = await caughtParams(c);
  String? line;
  final recorded = await checkRecorded(context,
      cents: c.cents, date: DateTime.parse(params["date"]!), title: params["title"]!, note: c.text, charged: !c.isDebit,
      bankName: c.named ? c.merchant : null, onUsed: (pk) => line = pk);
  if (recorded == Recorded.used) await setCaughtState(c.id, "done", [line!]);
  if (recorded != Recorded.add) return;
  final Transaction? saved = await addViaPage(context, params);
  if (saved == null) return;
  await setCaughtState(c.id, "done", [saved.transactionPk]);
  final wallets = _learned("psCatchWallets")..["app:${c.pkg}"] = saved.walletFk;
  if (_card(c) != null) wallets[_card(c)!] = saved.walletFk;
  await updateSettings("psCatchWallets", wallets, updateGlobalState: false);
  if (c.named && saved.name.trim().isNotEmpty && saved.name != params["title"]) {
    await updateSettings("psCatchNames", _learned("psCatchNames")..[caughtKey(c.merchant)] = saved.name, updateGlobalState: false);
  }
}
