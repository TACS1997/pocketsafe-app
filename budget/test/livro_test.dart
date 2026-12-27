// PocketSafe Livro: Home as an account book, by day and by night, on a throwaway in-memory database with made-up data.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget/colors.dart';
import 'package:budget/database/initializeDefaultDatabase.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/pages/homePage/homePage.dart';
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultCategories.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/languageMap.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/bottomNavBar.dart';
import 'package:budget/widgets/navigationFramework.dart' show navigatorKey;
import 'package:budget/widgets/watchAllWallets.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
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
      if (shots != null)
        await t.runAsync(() async {
          final image = await (t.renderObject(find.byKey(ValueKey("shot"))) as RenderRepaintBoundary).toImage(pixelRatio: 1);
          await File("$shots/livro-$name.png").writeAsBytes((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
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
      await t.pumpWidget(SizedBox());
      await t.pump(Duration(seconds: 5));
    });
}
