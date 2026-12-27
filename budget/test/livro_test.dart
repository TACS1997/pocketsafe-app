// PocketSafe Livro: Home as an account book, by day and by night, on a throwaway in-memory database with made-up data.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget/colors.dart';
import 'package:budget/database/initializeDefaultDatabase.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/pages/aboutPage.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/budgetPage.dart';
import 'package:budget/pages/creditDebtTransactionsPage.dart';
import 'package:budget/pages/homePage/homePage.dart';
import 'package:budget/pages/settingsPage.dart';
import 'package:budget/pages/transactionsListPage.dart';
import 'package:budget/pocketsafe/budgetPace.dart';
import 'package:budget/widgets/selectAmount.dart';
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultCategories.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/languageMap.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/openPopup.dart' show RoutesToPopAfterDelete;
import 'package:budget/widgets/bottomNavBar.dart';
import 'package:budget/widgets/navigationFramework.dart' show navigatorKey;
import 'package:budget/widgets/watchAllWallets.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Transaction movement(String pk, double amount, DateTime when, {String wallet = "0", String category = "1", bool paid = true, TransactionSpecialType? type}) => Transaction(
      transactionPk: pk, name: pk, amount: amount, note: "", categoryFk: category, walletFk: wallet, dateCreated: when,
      income: amount > 0, paid: paid, skipPaid: false, type: type, originalDateDue: when);

void main() {
  final shots = Platform.environment["PS_SHOTS"];

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    SharedPreferences.setMockInitialValues({});
    sharedPreferences = await SharedPreferences.getInstance();
    await EasyLocalization.ensureInitialized();
    await loadCurrencyJSON();
    await loadLanguageNamesJSON();
    for (final (family, file) in [("IBMPlexSans", "IBMPlexSans"), ("IBMPlexMono", "IBMPlexMono"), ("Inter", "Inter")]) {
      final loader = FontLoader(family);
      for (final w in ["Regular", family == "Inter" ? "Bold" : "SemiBold"]) loader.addFont(File("assets/fonts/$file-$w.ttf").readAsBytes().then((b) => ByteData.view(b.buffer)));
      await loader.load();
    }
  });

  test("each movement shows its own account's balance after it", () {
    final d = DateTime(2026, 1, 9);
    expect(balancesAfter({"0": 100, "1": 50}, [movement("a", -10, d), movement("b", 20, d, wallet: "1"), movement("c", 30, d)]), [100, 50, 110]);
  });

  test("the look is set once, on settings that came from PocketSafe, and then left to the person", () {
    final s = <String, dynamic>{"showWalletSwitcher": true, "showInsights": true, "showPieChart": false, "psCapOff": ["x"], "homePageOrder": ["wallets", "budgets", "walletsList", "transactionsList"]};
    livroLook(s);
    expect([s["showWalletSwitcher"], s["showWalletList"], s["psCapOff"]], [false, true, ["x"]]);
    expect([s["showInsights"], s["showPieChart"]], [true, false]); // what the person had on Home stays
    expect(s["homePageOrder"], ["walletsList", "budgets", "transactionsList", "wallets"]);
    expect([s["psBeforeLivro"]["showWalletSwitcher"], s["psBeforeLivro"]["homePageOrder"].first], [true, "wallets"]); // the way back
    s["font"] = "DMSans"; // another letter chosen afterwards stays
    s["showWalletSwitcher"] = true;
    livroLook(s);
    expect([s["showWalletSwitcher"], s["font"]], [true, "DMSans"]);
  });

  test("a budget's pace counts today, and what is left is shared by the days still to come", () {
    final month = DateTimeRange(start: DateTime(2026, 6, 1), end: DateTime(2026, 6, 30));
    expect(budgetPace(100, 300, month, DateTime(2026, 6, 15, 23)), (below: 50.0, perDay: 200 / 16)); // half gone, 16 days with today
    expect(budgetPace(310, 300, month, DateTime(2026, 6, 30)), (below: -10.0, perDay: -10.0)); // the last day
    expect(budgetPace(0, 310, DateTimeRange(start: DateTime(2026, 3, 1), end: DateTime(2026, 3, 31)), DateTime(2026, 3, 31, 23)).below, 310); // across the clock change
  });

  test("figures get the figures' typeface, words don't", () {
    appStateSettings = {"font": "IBMPlexSans"};
    for (final t in ["1.234,56 €", "−12,40 €", "+5,00 €", "€12.40", "09", "€ 3,00"]) expect(livroFont(t), "IBMPlexMono", reason: t);
    for (final t in ["Café 2", "26 dez, sábado", "3 transações", "", "€"]) expect(livroFont(t), "IBMPlexSans", reason: t);
  });

  test("another colour in Settings replaces the book's own", () {
    final s = <String, dynamic>{"forceFullDarkBackground": false};
    livroLook(s);
    appStateSettings = s;
    expect(getColorScheme(Brightness.dark).primary, Color(0xFFFFC53D));
    s["accentColor"] = "0xff1b447a";
    expect(livroPalette, false);
    expect(getColorScheme(Brightness.dark).primary, isNot(Color(0xFFFFC53D)));
  });

  for (final (name, brightness, lang) in [("night", Brightness.dark, Locale("pt")), ("day", Brightness.light, Locale("en"))])
    testWidgets("home, $name", (t) async {
      appStateSettings = await getDefaultPreferences();
      appStateSettings["futureTransactionDaysHomePage"] = 60;
      appStateSettings["numberCountUpAnimation"] = false;
      livroLook(appStateSettings);
      database = FinanceDatabase(NativeDatabase.memory());
      await database.createOrUpdateWallet(defaultWallet().copyWith(name: "Conta à ordem"));
      await database.createOrUpdateWallet(defaultWallet().copyWith(walletPk: "1", name: "Poupança", order: 1));
      for (final c in defaultCategories()) await database.createOrUpdateCategory(c);
      final now = DateTime.now(), first = DateTime(now.year, now.month);
      for (final m in [
        movement("Poupança inicial", 3200, first.subtract(Duration(days: 40)), wallet: "1"),
        movement("Salário", 1450, first.subtract(Duration(days: 2))),
        movement("Supermercado", -86.4, first),
        movement("Café", -1.2, first.add(Duration(minutes: 1)), category: "2"),
        movement("Passe", -40, first.add(Duration(minutes: 2)), category: "3"),
        movement("Ginásio com um nome muito comprido que não cabe", -29.9, now.add(Duration(days: 3)), paid: false, type: TransactionSpecialType.subscription),
      ]) await database.createOrUpdateTransaction(m, insert: false);
      await database.createOrUpdateBudget(Budget(
          budgetPk: "b", name: "Orçamento", amount: 700, startDate: first, endDate: now, addedTransactionsOnly: false, periodLength: 1, dateCreated: first, pinned: true,
          order: 0, walletFk: "0", reoccurrence: BudgetReoccurence.monthly, isAbsoluteSpendingLimit: false, income: false, archived: false));
      rootBundle.clear();
      t.view.physicalSize = Size(1080, 2340);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(RepaintBoundary(
        key: ValueKey("shot"),
        child: InitializeLocalizations(
          child: Builder(
            builder: (context) => MaterialApp(
              navigatorKey: navigatorKey,
              debugShowCheckedModeBanner: false,
              localizationsDelegates: context.localizationDelegates,
              supportedLocales: context.supportedLocales,
              locale: lang,
              theme: brightness == Brightness.light ? getLightTheme() : getDarkTheme(),
              builder: (_, child) => WatchSelectedWalletPk(child: WatchAllWallets(child: child!)),
              home: Scaffold(body: HomePage(), bottomNavigationBar: BottomNavBar(currentNavigationStackedIndex: 0, onChanged: (_) {})),
            ),
          ),
        ),
      ));
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future.delayed(Duration(milliseconds: 200)));
        await t.pump(Duration(milliseconds: 300));
      }
      expect(t.takeException(), null);
      expect(find.text("Conta à ordem"), findsWidgets);
      expect(find.textContaining("4,522.40"), findsOneWidget); // 3200 + 1450 − 86.40 − 1.20 − 40
      expect(find.textContaining("1,322.40"), findsWidgets); // the account, and after its last movement
      Future shoot(WidgetTester t, String page) async {
        if (shots == null) return;
        await t.runAsync(() async {
          final image = await (t.renderObject(find.byKey(ValueKey("shot"))) as RenderRepaintBoundary).toImage(pixelRatio: 1);
          await File("$shots/$page-$name.png").writeAsBytes((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
      }
      await shoot(t, "livro");
      if (lang.languageCode == "en") {
        await t.tap(find.text("Income"));
        for (var i = 0; i < 4; i++) {
          await t.runAsync(() => Future.delayed(Duration(milliseconds: 150)));
          await t.pump(Duration(milliseconds: 300));
        }
        expect(find.text("Salário"), findsOneWidget);
        expect(find.text("Supermercado"), findsNothing);
        expect(find.textContaining("1,450.00"), findsNWidgets(2)); // the amount, and the balance right after it
      }
      for (final m in [
        movement("Jantar da Ana", -25, first.add(Duration(minutes: 3)), type: TransactionSpecialType.credit),
        movement("Bilhetes do Rui", 18, first.add(Duration(minutes: 4)), type: TransactionSpecialType.debt),
        movement("Almoço pago", -9, first.add(Duration(minutes: 5)), type: TransactionSpecialType.credit, paid: false),
      ]) await database.createOrUpdateTransaction(m, insert: false);
      await database.createOrUpdateObjective(Objective(
          objectivePk: "loan", type: ObjectiveType.loan, name: "Carro", amount: 5000, order: 0, dateCreated: first, endDate: DateTime(now.year + 2), income: false, pinned: false, archived: false, walletFk: "0"));
      await database.createOrUpdateTransaction(movement("Prestação", -1500, first.subtract(Duration(days: 3))).copyWith(objectiveLoanFk: Value("loan")), insert: false);
      final budget = await database.getBudgetInstance("b");
      for (final (page, height, widget) in <(String, double, Widget)>[
        ("transactions", 2340, TransactionsListPage()),
        ("loans", 2340, CreditDebtTransactions(isCredit: null)),
        ("budget", 3600, BudgetPage(budgetPk: budget.budgetPk)),
        ("new", 2340, AddTransactionPage(routesToPopAfterDelete: RoutesToPopAfterDelete.None)),
        ("more", 3600, MoreActionsPage()),
        ("settings", 3600, SettingsPageFramework()),
        ("about", 3600, AboutPage()),
        ("credits", 3600, CreditsPage()),
      ]) {
        t.view.physicalSize = Size(1080, height);
        navigatorKey.currentState!.push(MaterialPageRoute(builder: (_) => widget));
        for (var i = 0; i < 6; i++) {
          await t.runAsync(() => Future.delayed(Duration(milliseconds: 120)));
          await t.pump(Duration(milliseconds: 300));
        }
        expect(t.takeException(), null, reason: page);
        if (page == "budget") for (var i = 0; i < 6; i++) await t.pump(Duration(milliseconds: 600)); // the chart grows
        await shoot(t, page);
        if (page == "new") {
          for (final k in ["1", "2", getDecimalSeparator(), "5"]) await t.tap(find.descendant(of: find.byType(NumberPadAmount), matching: find.text(k)));
          await t.pump(Duration(milliseconds: 300));
          expect(find.textContaining("12.5"), findsOneWidget);
          await t.tap(find.text("more".tr()));
          for (var i = 0; i < 4; i++) await t.pump(Duration(milliseconds: 300));
          expect(find.byType(NumberPadAmount), findsNothing);
          expect(find.byType(TransactionNotesTextInput), findsOneWidget);
          expect(t.takeException(), null, reason: page);
          await shoot(t, "new-more");
        }
        navigatorKey.currentState!.pop();
        for (var i = 0; i < 3; i++) await t.pump(Duration(milliseconds: 300));
      }
      await t.pumpWidget(SizedBox());
      await t.pump(Duration(seconds: 5));
    });
}
