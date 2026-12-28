// What a caught payment is (in the app, scheduled, or to be asked), and transfers confirmed on each account. Made-up lines.
import 'dart:convert';

import 'package:budget/database/initializeDefaultDatabase.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/pages/addWalletPage.dart';
import 'package:budget/pocketsafe/arrived.dart';
import 'package:budget/pocketsafe/native.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/languageMap.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/struct/upcomingTransactionsFunctions.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/navigationFramework.dart' show entireAppLoaded, navigatorKey, snackbarKey;
import 'package:budget/widgets/watchAllWallets.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final now = DateTime.now();
var _pk = 0;
Transaction line(String name, double amount, {int days = 0, bool paid = true, TransactionSpecialType? type, String wallet = "0", String category = "1", String? pair, String? pk}) => Transaction(
    transactionPk: pk ?? "t${_pk++}", name: name, amount: amount, note: "", categoryFk: category, walletFk: wallet,
    dateCreated: now.add(Duration(days: days)), income: amount > 0, paid: paid, skipPaid: false, pairedTransactionFk: pair,
    type: type ?? (paid ? null : TransactionSpecialType.repetitive), periodLength: 1, reoccurrence: BudgetReoccurence.monthly, createdAnotherFutureTransaction: false);

Caught caught(int cents, String merchant, {int id = 1, String pkg = "bank", bool named = true, String? kind, String text = "", String state = "new", List<String>? lines}) =>
    Caught({"id": id, "pkg": pkg, "cents": cents, "merchant": merchant, "named": named, "text": text, "kind": kind, "state": state, "lines": lines, "time": now.millisecondsSinceEpoch});

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    SharedPreferences.setMockInitialValues({});
    sharedPreferences = await SharedPreferences.getInstance();
    await EasyLocalization.ensureInitialized();
    await loadCurrencyJSON();
    await loadLanguageNamesJSON();
  });
  setUp(() async => appStateSettings = await getDefaultPreferences());

  group("a caught payment", () {
    Arrival of(Caught c, List<Transaction> lines, [List<Caught> all = const []]) => arrivalOf(c, lines, all).state;

    test("already in the app, under any name, isn't asked", () {
      expect(of(caught(-1240, "REST XYZ"), [line("Lunch", -12.40)]), Arrival.there);
      expect(of(caught(-1240, "novobanco", named: false), [line("Lunch", -12.40, days: -1)]), Arrival.there);
    });
    test("another amount, day, direction or account is asked", () {
      expect(of(caught(-1240, "REST XYZ"), [line("Lunch", -12.50)]), Arrival.ask);
      expect(of(caught(-1240, "REST XYZ"), [line("Lunch", -12.40, days: -6)]), Arrival.ask);
      expect(of(caught(-1240, "REST XYZ"), [line("Refund", 12.40)]), Arrival.ask);
      appStateSettings["psCatchWallets"] = {"app:bank": "0"};
      expect(of(caught(-1240, "REST XYZ"), [line("Lunch", -12.40, wallet: "1")]), Arrival.ask);
    });
    test("two lines it could be: asked, as in the bank check", () {
      expect(of(caught(-1240, "REST XYZ"), [line("Lunch", -12.40), line("Taxi", -12.40)]), Arrival.ask);
    });
    test("a second equal coffee is asked; the same one told by another app isn't", () {
      final coffee = line("Coffee", -1.20);
      Caught first(String pkg) => caught(-120, "CAFE", id: 9, pkg: pkg, state: "done", lines: [coffee.transactionPk]);
      expect(of(caught(-120, "CAFE"), [coffee], [first("bank")]), Arrival.ask);
      expect(of(caught(-120, "CAFE"), [coffee], [first("wallet")]), Arrival.there);
    });
    test("a scheduled one is confirmed only with the same amount and shop", () {
      final gym = line("Gym Atlas", -29.90, paid: false, days: 2);
      expect(of(caught(-2990, "GYM ATLAS LISBOA"), [gym]), Arrival.due);
      expect(of(caught(-3190, "GYM ATLAS LISBOA"), [gym]), Arrival.ask);
      expect(of(caught(-2990, "SHOES"), [gym]), Arrival.ask);
      appStateSettings["psBankNames"] = {"shoes": "Gym Atlas"}; // you said so once
      expect(of(caught(-2990, "SHOES"), [gym]), Arrival.due);
    });
    test("a direct debit's email about a scheduled line says nothing new, and pays nothing", () {
      expect(of(caught(-4520, "EDP", kind: "debit"), [line("EDP", -45.20, paid: false)]), Arrival.there);
    });
    test("a transfer's side is confirmed when the bank calls it a transfer", () {
      final side = line("Savings", -100, paid: false, category: "0");
      expect(of(caught(-10000, "novobanco", named: false, text: "novobanco\nTransferência de 100 EUR enviada"), [side]), Arrival.due);
      expect(of(caught(-10000, "novobanco", named: false, text: "novobanco\nA sua transferência de 100 EUR já está disponível na conta do destino"), [side]), Arrival.due);
      expect(of(caught(10000, "MB WAY", named: false, text: "MB WAY\nRecebeu uma transferência de 100€"), [line("Savings", 100, paid: false, category: "0")]), Arrival.due);
      expect(of(caught(-10000, "SHOES", text: "Compra 100 EUR"), [side]), Arrival.ask);
    });
  });

  Future<void> start(WidgetTester t) async {
    entireAppLoaded = true;
    database = FinanceDatabase(NativeDatabase.memory());
    await database.createOrUpdateWallet(defaultWallet());
    await database.createOrUpdateWallet(defaultWallet().copyWith(walletPk: "1", name: "Savings", order: 1));
    await database.createOrUpdateCategory(TransactionCategory(categoryPk: "1", name: "Bills", dateCreated: DateTime(2026), order: 0, income: false));
    await initializeBalanceCorrectionCategory();
    rootBundle.clear();
    await t.pumpWidget(InitializeLocalizations(
      child: Builder(
        builder: (context) => MaterialApp(
          navigatorKey: navigatorKey,
          localizationsDelegates: context.localizationDelegates,
          supportedLocales: context.supportedLocales,
          locale: context.locale,
          builder: (_, child) => WatchSelectedWalletPk(child: WatchAllWallets(child: Stack(children: [child!, GlobalSnackbar(key: snackbarKey)]))),
          home: Text("home"),
        ),
      ),
    ));
    // the texts load outside the test's clock
    for (var i = 0; i < 40 && navigatorKey.currentContext == null; i++) {
      await t.runAsync(() => Future.delayed(Duration(milliseconds: 50)));
      await t.pump(Duration(milliseconds: 50));
    }
    await t.pumpAndSettle();
  }

  Future<void> end(WidgetTester t) async {
    await t.pump(Duration(milliseconds: 100));
    await t.pump(Duration(seconds: 10)); // the message at the top goes away by itself
    await t.pumpAndSettle();
    await t.pumpWidget(SizedBox());
    await t.pump(Duration(seconds: 10));
  }

  Future<List<Transaction>> rows() => database.select(database.transactions).get();

  testWidgets("a scheduled payment that comes in is paid, repeats, and isn't asked about", (t) async {
    await start(t);
    await t.runAsync(() async {
      await database.createOrUpdateTransaction(line("Gym Atlas", -29.90, paid: false, days: 2, pk: "gym"));
      final store = [caught(-2990, "GYM ATLAS", text: "Gym payment")];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(pocketSafeChannel, (call) async {
        if (call.method == "caught") return jsonEncode([for (final c in store) c.json]);
        if (call.method == "setCaught") store.single.json.addAll({"state": call.arguments["state"], "lines": call.arguments["lines"]});
        return null;
      });
      await settleCaught();
      expect(store.single.state, "done");
      expect(store.single.lines, ["gym"]);
      final all = await rows();
      final paid = all.singleWhere((x) => x.paid), next = all.singleWhere((x) => !x.paid);
      expect((paid.transactionPk, paid.dateCreated.day, paid.note), ("gym", now.day, "Gym payment"));
      final due = now.add(Duration(days: 2)); // the next one counts from the day it was due, not from the day it came
      final then = DateTime(due.year, due.month + 1, due.day);
      expect((next.dateCreated.month, next.dateCreated.day), (then.month, then.day));
      await settleCaught(); // again: nothing changes
      expect((await rows()).length, 2);
    });
    await end(t);
  });

  testWidgets("a repeating transfer is confirmed on each account by itself, never by the day alone", (t) async {
    await start(t);
    await t.runAsync(() async {
      final wallets = await database.getAllWallets();
      final day = now.subtract(Duration(days: 1));
      final to = await createCorrectionTransaction(100, wallets.singleWhere((w) => w.walletPk == "1"), dateTime: day.add(Duration(seconds: 1)), repeat: BudgetReoccurence.monthly);
      final from = await createCorrectionTransaction(-100, wallets.singleWhere((w) => w.walletPk == "0"), dateTime: day, pairedTransactionFk: to, repeat: BudgetReoccurence.monthly);
      Future<Transaction> get(String? pk) => database.getTransactionFromPk(pk!);
      expect([(await get(from)).paid, (await get(to)).paid], [false, false]);

      await markSubscriptionsAsPaid(navigatorKey.currentContext!);
      expect([(await get(from)).paid, (await get(to)).paid], [false, false], reason: "overdue, but no account showed it");

      await markAsPaid(transaction: await get(from));
      expect([(await get(from)).paid, (await get(to)).paid], [true, false]);
      await database.updateCloselyRelatedBalanceTransfer(AllWallets(list: wallets, indexedByPk: {for (final w in wallets) w.walletPk: w}), (await get(from)).copyWith(amount: -120), await get(to));
      expect([(await get(to)).paid, (await get(to)).amount], [false, 120], reason: "editing one side doesn't confirm the other");

      await markAsPaid(transaction: await get(to));
      final all = await rows();
      expect(all.length, 4, reason: "each side made its next one, once");
      final next = all.where((x) => !x.paid).toList();
      expect({for (final x in next) x.walletFk}, {"0", "1"});
      expect((await otherSideOfRepeat(next.first))?.transactionPk, next.last.transactionPk);
      expect((await otherSideOfRepeat(next.last))?.transactionPk, next.first.transactionPk);
    });
    await end(t);
  });
}
