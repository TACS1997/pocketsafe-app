import 'package:budget/functions.dart' show CapExtension;
import 'package:budget/pages/transactionFilters.dart';
// PocketSafe Livro: Home as an account book, by day and by night, on a throwaway in-memory database with made-up data.
import 'dart:convert';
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
import 'package:budget/pages/walletDetailsPage.dart';
import 'package:budget/pages/objectivesListPage.dart';
import 'package:budget/pages/objectivePage.dart';
import 'package:budget/pages/subscriptionsPage.dart';
import 'package:budget/pages/upcomingOverdueTransactionsPage.dart';
import 'package:budget/pages/editCategoriesPage.dart';
import 'package:budget/pages/addCategoryPage.dart';
import 'package:budget/pages/addBudgetPage.dart';
import 'package:budget/pages/addObjectivePage.dart';
import 'package:budget/pages/addWalletPage.dart';
import 'package:budget/pages/accountsPage.dart';
import 'package:budget/pages/activityPage.dart';
import 'package:budget/pages/billSplitter.dart' hide PeoplePage;
import 'package:budget/pages/budgetsListPage.dart';
import 'package:budget/pages/pastBudgetsPage.dart';
import 'package:budget/pages/editBudgetPage.dart';
import 'package:budget/pages/editBudgetLimitsPage.dart';
import 'package:budget/pages/editHomePage.dart';
import 'package:budget/pages/editWalletsPage.dart';
import 'package:budget/pages/editAssociatedTitlesPage.dart';
import 'package:budget/pages/editObjectivesPage.dart';
import 'package:budget/pages/exchangeRatesPage.dart';
import 'package:budget/pages/notificationsPage.dart';
import 'package:budget/pages/onBoardingPage.dart';
import 'package:budget/pages/transactionsSearchPage.dart';
import 'package:budget/pocketsafe/analysisPages.dart';
import 'package:budget/pocketsafe/budgetCap.dart' show CapAccountsPage;
import 'package:budget/pocketsafe/psForm.dart';
import 'package:budget/pocketsafe/shareCavy.dart';
import 'package:budget/pocketsafe/txGroups.dart';
import 'package:budget/pages/homePage/homePageNetWorth.dart' show openNetWorthSettings;
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/selectColor.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/pocketsafe/autoSettings.dart';
import 'package:budget/pocketsafe/bankPage.dart';
import 'package:budget/pocketsafe/bankLink.dart' show accountPeriod, accountRows, bankLinks;
import 'package:budget/pocketsafe/native.dart';
import 'package:budget/pocketsafe/spendSummary.dart';
import 'package:budget/pocketsafe/statementPage.dart' show StatementCheckPage;
import 'package:budget/pocketsafe/bankGuide.dart';
import 'package:budget/pocketsafe/catchingPage.dart';
import 'package:budget/pocketsafe/currencyChoice.dart';
import 'package:budget/pocketsafe/features.dart';
import 'package:budget/pocketsafe/irs.dart';
import 'package:budget/pocketsafe/people.dart' as people;
import 'package:budget/pocketsafe/settle.dart';
import 'package:budget/pocketsafe/sharingPage.dart';
import 'package:budget/pocketsafe/splitPage.dart';
import 'package:budget/pocketsafe/repeatSplits.dart';
import 'package:budget/pocketsafe/receiptParse.dart';
import 'package:budget/pocketsafe/receiptScan.dart';
import 'package:budget/pocketsafe/splitSync.dart' show addSplitLine;
import 'package:budget/pocketsafe/wishlist.dart';
import 'package:budget/pocketsafe/insights.dart';
import 'package:budget/pocketsafe/budgetPace.dart';
import 'package:budget/widgets/selectAmount.dart';
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/pocketsafe/livroPages.dart' show targetShown;
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultCategories.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/languageMap.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/openPopup.dart' show RoutesToPopAfterDelete;
import 'package:budget/widgets/bottomNavBar.dart';
import 'package:budget/widgets/navigationFramework.dart' show navigatorKey, snackbarKey;
import 'package:budget/widgets/watchAllWallets.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Transaction movement(String pk, double amount, DateTime when, {String wallet = "0", String category = "1", bool paid = true, TransactionSpecialType? type}) => Transaction(
      transactionPk: pk, name: pk, amount: amount, note: "", categoryFk: category, walletFk: wallet, dateCreated: when,
      income: amount > 0, paid: paid, skipPaid: false, type: type, originalDateDue: when);

/// The phone's side, with a made-up bank, notifications and people.
void mockPhone() {
  final now = DateTime.now(), today = DateTime(now.year, now.month, now.day);
  int dayOf(DateTime d) => DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(1970)).inDays;
  Map row(int back, String title, int cents, int balance) =>
      {"day": dayOf(today.subtract(Duration(days: back))), "description": "COMPRA $title 1234", "title": title, "cents": cents, "balance": balance};
  sharedPreferences.setString("psBank", jsonEncode({
    "app": "made-up", "tried": now.millisecondsSinceEpoch,
    "links": [
      {"session": "s", "bank": "Banco Azul", "country": "PT", "until": now.add(Duration(days: 90)).toIso8601String(), "accounts": [
        {"hash": "h", "uid": "u", "name": "Conta 1", "walletPk": "0", "from": today.subtract(Duration(days: 60)).toIso8601String(), "checked": now.millisecondsSinceEpoch,
          "rows": [row(1, "MERCEARIA CENTRAL", -2280, 93420), row(1, "BOMBA SUL", -4000, 95700), row(2, "Jantar da Ana", -2510, 99700)]},
      ]},
    ],
  }));
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(MethodChannel("pocketsafe/native"), (call) async => switch (call.method) {
        "bankKeyHas" || "catchEnabled" => true,
        "catchHealth" => {"heard": now.millisecondsSinceEpoch, "notifs": true, "xiaomi": true, "autostart": true, "battery": false},
        "caught" => jsonEncode([
            {"id": 1, "pkg": "a", "text": "Compra de 3,20 € em CAFE DA PRACA", "cents": 320, "merchant": "CAFE DA PRACA", "time": now.millisecondsSinceEpoch, "state": "new"},
            {"id": 2, "pkg": "a", "text": "Oferta: 20 € para si", "cents": 2000, "merchant": "", "time": now.millisecondsSinceEpoch, "state": "unknown"},
          ]),
        "apps" => jsonEncode([
            {"pkg": "a", "label": "Banco Azul", "known": true, "on": true, "heard": now.millisecondsSinceEpoch},
            {"pkg": "b", "label": "Banco Verde", "known": false, "on": false},
            {"pkg": "c", "label": "Gmail", "known": true, "on": true, "mail": true},
          ]),
        _ => null,
      });
}

/// Every text on the page in front against what is really painted behind it: "2.31 text". The background is the commonest
/// colour around the text; the ink is the strongest colour in it.
Future<List<String>> hardToRead(WidgetTester t) async {
  const ratio = 2.0;
  final box = t.renderObject(find.byKey(ValueKey("shot"))) as RenderRepaintBoundary, out = <String>[];
  final (pixels, width, height) = (await t.runAsync(() async {
    final image = await box.toImage(pixelRatio: ratio);
    return ((await image.toByteData(format: ui.ImageByteFormat.rawRgba))!, image.width, image.height);
  }))!;
  for (final e in find.byType(RichText).hitTestable().evaluate()) {
    final r = e.renderObject as RenderParagraph, text = r.text.toPlainText().trim();
    if (text.isEmpty) continue;
    final at = MatrixUtils.transformRect(r.getTransformTo(null), Offset.zero & r.size).intersect(Offset.zero & Size(width / ratio, height / ratio));
    if (at.width < 4 || at.height < 6) continue;
    final counts = <int, int>{};
    for (var y = (at.top * ratio).ceil(); y < (at.bottom * ratio).floor(); y++)
      for (var x = (at.left * ratio).ceil(); x < (at.right * ratio).floor(); x++) counts.update(pixels.getUint32((y * width + x) * 4), (n) => n + 1, ifAbsent: () => 1);
    if (counts.isEmpty) continue;
    Color colour(int rgba) => Color((rgba >> 8) | 0xFF000000);
    final behind = colour(counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key), all = counts.values.fold(0, (a, b) => a + b);
    final inks = [for (final c in counts.entries) (contrastOf(colour(c.key), behind), c.value)]..sort((a, b) => b.$1.compareTo(a.$1));
    var seen = 0, best = 1.0;
    for (final (c, n) in inks) {
      best = c;
      if ((seen += n) >= all * 0.005) break; // not a stray pixel of a line nearby
    }
    final style = r.text.style, size = style?.fontSize ?? 14, icon = text.runes.every((c) => c >= 0xE000 && c < 0xF900 || c > 0xF0000);
    if (best < (icon || size >= 24 || size >= 18.6 && (style?.fontWeight?.value ?? 400) >= 700 ? 3 : 4.5))
      out.add("${best.toStringAsFixed(2)} ${icon ? "icon" : text.replaceAll("\n", " ")} ${size.round()} #${behind.toARGB32().toRadixString(16).substring(2)}");
  }
  return out;
}

/// The colours to pick in Settings, a grey, and two of one's own that are hard: nearly white and nearly black.
const _accents = ["0xff66bb6a", "0xff26c6da", "0xff42a5f5", "0xff3f51b5", "0xff7e57c2", "0xffab47bc", "0xffef5350", "0xffffa726", "0xffffee58", "0xff9e9e9e", "0xfffff9c4", "0xff1a1033"];

/// The colours in the settings, on everything already on screen.
Future repaint(WidgetTester t) async {
  void all(Element e) {
    e.markNeedsBuild();
    e.visitChildren(all);
  }

  all(t.element(find.byType(MaterialApp)));
  for (Element? e = t.element(find.byType(MaterialApp)); e != null; e = null) e.visitAncestorElements((a) {
    a.markNeedsBuild();
    return a.widget is! StatefulBuilder;
  });
  await t.pump(Duration(milliseconds: 400));
  await t.pump(Duration(milliseconds: 400));
}

void main() {
  final shots = Platform.environment["PS_SHOTS"], only = Platform.environment["PS_ONLY"]?.split(",");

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

  test("a colour is only changed when it can't be read", () {
    expect(readableOn(Colors.black, [Colors.white]), Colors.black);
    expect(contrastOf(readableOn(Color(0xFF59A849), [Colors.white, Color(0xFFA39FAD)]), Color(0xFFA39FAD)), greaterThan(4.5));
    expect([inkOn(Colors.yellow), inkOn(Colors.indigo)], [Colors.black, Colors.white]);
  });

  test("a far target shows only the start of the way there", () {
    expect(targetShown([(0, 0), (10, 100)], (12, 120)), 1);
    expect(targetShown([(0, 0), (10, 100)], (100, 150)), closeTo(0.0389, 0.001));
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

  // PS_LOW: writes there every text that is hard to read, in the book's colours and in each colour of Settings
  final low = <String>[], lowFile = Platform.environment["PS_LOW"];
  tearDownAll(() => lowFile == null ? null : File(lowFile).writeAsStringSync(low.join("\n")));
  for (final (name, brightness, lang) in [("night", Brightness.dark, Locale("pt")), ("day", Brightness.light, Locale("en"))])
    testWidgets("home, $name", timeout: Timeout(Duration(minutes: 9)), (t) async {
      appStateSettings = await getDefaultPreferences();
      appStateSettings["futureTransactionDaysHomePage"] = 60;
      appStateSettings["numberCountUpAnimation"] = false;
      livroLook(appStateSettings);
      if (Platform.environment["PS_ACCENT"] != null) appStateSettings["accentColor"] = Platform.environment["PS_ACCENT"];
      database = FinanceDatabase(NativeDatabase.memory());
      await database.createOrUpdateWallet(defaultWallet().copyWith(name: "Conta à ordem"));
      await database.createOrUpdateWallet(defaultWallet().copyWith(walletPk: "1", name: "Poupança", order: 1));
      for (final c in defaultCategories()) await database.createOrUpdateCategory(c);
      await database.createOrUpdateCategory(defaultCategories().first.copyWith(categoryPk: "1s", name: "Talho", mainCategoryPk: Value("1")));
      final now = DateTime.now(), first = DateTime(now.year, now.month);
      for (final m in [
        movement("Poupança inicial", 3200, first.subtract(Duration(days: 40)), wallet: "1"),
        movement("Salário", 1450, first.subtract(Duration(days: 2))),
        movement("Supermercado", -86.4, first).copyWith(subCategoryFk: Value("1s")),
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
          child: StatefulBuilder(
            builder: (context, _) => MaterialApp(
              themeAnimationDuration: Duration.zero,
              navigatorKey: navigatorKey,
              debugShowCheckedModeBanner: false,
              localizationsDelegates: context.localizationDelegates,
              supportedLocales: context.supportedLocales,
              locale: lang,
              theme: brightness == Brightness.light ? getLightTheme() : getDarkTheme(),
              builder: (_, child) => StreamProvider<SelectedWalletPk>.value(initialData: SelectedWalletPk(selectedWalletPk: "0"), value: Stream.empty(), child: WatchAllWallets(child: Stack(children: [child!, GlobalSnackbar(key: snackbarKey)]))) /* the app's own stream can only be listened to once, and this runs twice */,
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
        if (Platform.environment["PS_ACCENT"] == null) expect([for (final l in await hardToRead(t)) if (!l.contains(" icon ")) l], isEmpty, reason: "hard to read on $page");
        if (lowFile != null) {
          final before = (appStateSettings["accentColor"], appStateSettings["materialYou"]);
          for (final (accent, you) in [before, for (final c in Platform.environment["PS_FEW"] != null ? _accents.skip(8) : _accents) for (final you in [false, true]) (c, you)]) {
            appStateSettings.addAll({"accentColor": accent, "materialYou": you});
            await repaint(t);
            low.addAll([for (final l in await hardToRead(t)) "$name\t$accent${you ? " you" : ""}\t$page\t$l"]);
          }
          appStateSettings.addAll({"accentColor": before.$1, "materialYou": before.$2});
          await repaint(t);
        }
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
      // a made-up restaurant bill
      const bill = [("Bifes", 24.0, ["Eu", "Rui"]), ("Massa", 9.5, ["Ana"]), ("Vinho", 7.5, ["Eu", "Rui", "Ana"]), ("Sobremesa", 4.0, ["Rui", "Ana"])];
      final billItems = [for (final (n, c, who) in bill) BillSplitterItem(n, c, [for (final w in who) SplitPerson(w)])];
      for (final n in ["Eu", "Rui", "Ana"]) await billSplitterAddPerson(SplitPerson(n));
      for (final i in billItems) await billSplitterAddItem(i);
      await database.createOrUpdateObjective(Objective(
          objectivePk: "loan", type: ObjectiveType.loan, name: "Carro", amount: 5000, order: 0, dateCreated: first, endDate: DateTime(now.year + 2), income: false, pinned: false, archived: false, walletFk: "0"));
      await database.createOrUpdateTransaction(movement("Prestação", -1500, first.subtract(Duration(days: 3))).copyWith(objectiveLoanFk: Value("loan")), insert: false);
      await database.createOrUpdateObjective(Objective(
          objectivePk: "goal", type: ObjectiveType.goal, name: "Férias", amount: 1000, order: 1, dateCreated: first, endDate: DateTime(now.year + 1), income: true, pinned: false, archived: false, walletFk: "0"));
      await database.createOrUpdateTransaction(movement("Poupar para férias", 350, first.subtract(Duration(days: 3))).copyWith(objectiveFk: Value("goal")), insert: false);
      final account = (await database.getAllWallets()).first, goal = await database.getObjectiveInstance("goal"), loan = await database.getObjectiveInstance("loan");
      final budget = await database.getBudgetInstance("b");
      mockPhone();
      int back(int d) => now.subtract(Duration(days: d)).millisecondsSinceEpoch;
      appStateSettings.addAll({
        "psPeople": [
          {"id": "rui", "name": "Rui", "email": "rui@example.com", "emoji": "", "colour": "0xff2e7d6b"},
          {"id": "ana", "name": "Ana", "notes": "Paga ao fim do mês"},
          {"id": "bank", "name": "Banco Azul", "entity": true, "colour": "0xff3454a4"},
        ],
        "psLoanPerson": {"loan": "bank"},
        "psSplitLines": {},
        "psTxGroups": {"g": ["Café", "Passe"]},
        "psSettleMbway": "",
        "psSplitGroups": {"Casa": ["Rui", "Ana"]},
        "psRepeatSplits": [{"id": "r", "title": "Internet de casa", "total": 5000, "shares": {"me": 2500, "Rui": 2500}, "paidBy": "me", "walletPk": "0", "categoryPk": "1", "day": 5, "last": "${now.year}-${now.month}"}],
        "psWishlist": [
          {"id": "w1", "name": "Auscultadores", "price": 89.0, "added": back(8), "days": 7},
          {"id": "w2", "name": "Bicicleta", "price": 320.0, "added": back(18), "days": 30},
          {"id": "w3", "name": "Relógio", "price": 240.0, "added": back(60), "days": 7, "done": "skipped"},
          {"id": "w4", "name": "Candeeiro", "price": 35.0, "added": back(70), "days": 7, "done": "bought"},
        ],
        "psRules": [
          {"contains": "mercearia", "categoryPk": "1", "subcategoryPk": "1s", "walletPk": "0"},
          {"contains": "bomba", "categoryPk": "3"},
        ],
        "psRoundUps": {"toWalletPk": "1", "goals": {"goal": 70.0}},
        "psSalary": {"walletPk": "0", "toWalletPk": "1", "min": 1120, "splits": [{"goalPk": "goal", "pct": 20}]},
        "psIrsCat": {"1": "gerais", "1s": "ivaRestauracao", "2": "ivaRestauracao"},
        "psWarranties": [
          {"id": "g1", "name": "Telemóvel", "bought": back(1050), "months": 36},
          {"id": "g2", "name": "Máquina de lavar", "bought": back(400), "months": 36},
          {"id": "g3", "name": "Torradeira", "bought": back(900), "months": 24},
        ],
      });
      await database.createOrUpdateObjective(Objective(
          objectivePk: "rui", type: ObjectiveType.loan, name: "Rui", amount: 65, order: 2, dateCreated: first, income: true, pinned: false, archived: false, walletFk: "0"));
      await addSplitLine("rui", "Jantar", 4500);
      await addSplitLine("rui", "Bilhetes", 2000);
      final bankAccount = bankLinks().first["accounts"].first;
      for (final (page, height, widget) in <(String, double, Widget)>[
        ("transactions", 2340, TransactionsListPage()),
        ("loans", 2340, CreditDebtTransactions(isCredit: null)),
        ("budget", 3600, BudgetPage(budgetPk: budget.budgetPk)),
        ("new", 2340, AddTransactionPage(routesToPopAfterDelete: RoutesToPopAfterDelete.None)),
        ("more", 3600, MoreActionsPage()),
        ("settings", 3600, SettingsPageFramework()),
        ("about", 3600, AboutPage()),
        ("widgets", 2340, WidgetSettingsPage()),
        ("credits", 3600, CreditsPage()),
        ("account", 4200, WalletDetailsPage(wallet: account)),
        ("spending", 4200, WalletDetailsPage(wallet: null)),
        ("insights", 4200, InsightsPage()),
        ("goals", 2340, ObjectivesListPage(backButton: true)),
        ("goal", 3000, ObjectivePage(objectivePk: goal.objectivePk)),
        ("loan", 3000, ObjectivePage(objectivePk: loan.objectivePk)),
        ("subscriptions", 2340, SubscriptionsPage()),
        ("scheduled", 2340, UpcomingOverdueTransactions(overdueTransactions: null)),
        ("categories", 3000, EditCategoriesPage()),
        ("addcategory", 3600, AddCategoryPage(routesToPopAfterDelete: RoutesToPopAfterDelete.None)),
        ("addbudget", 3600, AddBudgetPage(routesToPopAfterDelete: RoutesToPopAfterDelete.None)),
        ("addgoal", 3600, AddObjectivePage(routesToPopAfterDelete: RoutesToPopAfterDelete.None)),
        ("budgets", 2340, BudgetsListPage(enableBackButton: true)),
        ("history", 2700, PastBudgetsPage(budgetPk: budget.budgetPk)),
        ("editbudgets", 2340, EditBudgetPage()),
        ("limits", 2700, EditBudgetLimitsPage(budget: budget)),
        ("search", 2340, TransactionsSearchPage()),
        ("accounts", 2340, EditWalletsPage()),
        ("titles", 2340, EditAssociatedTitlesPage()),
        ("editgoals", 2340, EditObjectivesPage(objectiveType: ObjectiveType.goal)),
        ("activity", 2340, ActivityPage()),
        ("rates", 2340, ExchangeRates()),
        ("currencies", 2340, CurrencyChoicePage()),
        ("notifications", 2700, NotificationsPage()),
        ("backup", 2340, AccountsPage()),
        ("edithome", 3600, EditHomePage()),
        ("bill", 2340, BillSplitter()),
        ("billitem", 2340, AddBillItemPage(splitPersons: [for (final n in ["Eu", "Rui", "Ana"]) SplitPerson(n)], billSplitterItem: billItems.first, billSplitterItemIndex: 0, addBillSplitterItem: (_) {}, updateBillSplitterItem: (_, __) {}, addPerson: (_) => true, deletePerson: (_) {}, setMultiplierAmount: (_) {}, multiplierAmount: 1)),
        ("billsum", 2340, SummaryPage(billSplitterItems: billItems, resetBill: () async => null, multiplierAmount: 1)),
        ("filters", 2700, Scaffold(body: SingleChildScrollView(child: TransactionFiltersSelection(searchFilters: SearchFilters(), setSearchFilters: (_) {}, clearSearchFilters: () {}, onPickDates: () async {})))),
        ("reports", 3000, ReportsPage()),
        ("sumcategory", 3600, SpendSummaryPage(title: (await database.getAllCategories()).first.name, category: (await database.getAllCategories()).first.name, from: DateTime(now.year, now.month))),
        ("sumshop", 3000, SpendSummaryPage(title: "Café", shop: "Café", from: DateTime(now.year), months: 12)),
        ("flow", 3000, MoneyFlowPage()),
        ("shops", 2340, PerShopPage()),
        ("calendar", 2700, BillCalendarPage()),
        ("debts", 2700, DebtPlannerPage()),
        ("rules", 2340, RulesPage()),
        ("roundups", 2340, RoundUpsPage()),
        ("salary", 2340, SalarySortPage()),
        ("bank", 2340, BankPage()),
        ("bankcheck", 2700, StatementCheckPage(rows: accountRows(bankAccount), addsUp: true, live: true, walletPk: "0", period: accountPeriod(bankAccount))),
        ("statement", 2700, StatementCheckPage(rows: accountRows(bankAccount), addsUp: true, walletPk: "0", period: accountPeriod(bankAccount))),
        ("bankguide", 2700, BankGuidePage(app: CatchApp("pt.novobanco.nbsmarter", "Banco Azul", true, true, false, DateTime.now().millisecondsSinceEpoch))),
        ("banksetup", 3000, BankSetupPage()),
        ("catching", 3000, PurchaseCatchingPage()),
        ("features", 5400, FeaturesPage()),
        ("irs", 3000, IrsPage()),
        ("people", 2340, people.PeoplePage()),
        ("person", 2700, PersonPage(person: people.personById("rui")!)),
        ("editperson", 2340, people.EditPersonPage(person: people.personById("ana"))),
        ("receipt", 2340, ReceiptReviewPage(read: ReceiptRead(items: [ReceiptItem("Leite 6 un.", 5.34), ReceiptItem("Pão", 1.2), ReceiptItem("Flores", 6)..ticked = false], shop: "Mercearia Central"))),
        ("sharing", 2340, SharingPage()),
        ("split", 2700, SplitEntryPage(title: "Jantar", amount: 45)),
        ("repeats", 2340, RepeatSplitsPage()),
        ("wishes", 2340, WishlistPage()),
        ("warranties", 2340, WarrantyPage()),
        ("welcome", 2340, OnBoardingPage()),
        ("group", 2340, TxGroupPage(groupId: "g")),
        ("cavy", 2340, ShareCavyPage()),
        ("bankpick", 2340, BankPickPage()),
        ("capaccounts", 2340, CapAccountsPage()),
        ("areas", 16000, SettingsPageFramework()),
        ("editaccount", 3600, AddWalletPage(wallet: account, routesToPopAfterDelete: RoutesToPopAfterDelete.None)),
        ("editbudget", 3600, AddBudgetPage(budget: budget, routesToPopAfterDelete: RoutesToPopAfterDelete.None)),
        ("editcategory", 3600, AddCategoryPage(category: (await database.getAllCategories()).first, routesToPopAfterDelete: RoutesToPopAfterDelete.None)),
        ("addaccount", 3600, AddWalletPage(routesToPopAfterDelete: RoutesToPopAfterDelete.None)),
      ]) {
        if (only != null && !only.contains(page)) continue;
        t.view.physicalSize = Size(1080, height);
        navigatorKey.currentState!.push(MaterialPageRoute(builder: (_) => widget));
        for (var i = 0; i < 6; i++) {
          await t.runAsync(() => Future.delayed(Duration(milliseconds: 120)));
          await t.pump(Duration(milliseconds: 300));
        }
        expect(t.takeException(), null, reason: page);
        if (page == "areas") for (final a in ["accounts", "look", "transactions", "budgets", "automatic", "alerts", "sharing", "backups"]) {
          await t.tap(find.text("ps-area-$a".tr()).first);
          for (var i = 0; i < 3; i++) await t.pump(Duration(milliseconds: 300));
          expect(t.takeException(), null, reason: a);
        }
        if (page == "budget" || page == "account" || page == "spending") for (var i = 0; i < 6; i++) await t.pump(Duration(milliseconds: 600)); // the chart grows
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
      // drawers, questions and pickers, each from the button that opens it
      for (final (name, widget, tap) in <(String, Widget, List<Finder>)>[
        ("d-kind", NotificationsPage(), [find.text("notifications-reminder-type".tr())]),
        ("d-time", NotificationsPage(), [find.text("alert-time".tr())]),
        ("d-status", Scaffold(body: SingleChildScrollView(child: TransactionFiltersSelection(searchFilters: SearchFilters(), setSearchFilters: (_) {}, clearSearchFilters: () {}))), [find.text("ps-filter-paid".tr())]),
        ("d-dates", TransactionsSearchPage(initialFilters: SearchFilters()), [find.text("ps-se-when".tr())]),
        ("d-categories", TransactionsSearchPage(initialFilters: SearchFilters()), [find.text("category".tr().capitalizeFirst)]),
        ("d-accounts", TransactionsSearchPage(initialFilters: SearchFilters()), [find.text("account".tr())]),
        ("d-filters", TransactionsSearchPage(initialFilters: SearchFilters()), [find.text("ps-se-more".tr())]),
        ("d-amount", SalarySortPage(), [find.text("ps-salary-min".tr())]),
        ("d-wallet", SalarySortPage(), [find.text("ps-salary-from".tr())]),
        ("d-rule", RulesPage(), [find.text("ps-rule-add".tr())]),
        ("d-person", BillSplitter(), [find.text("names".tr()), find.text("ps-bill-person".tr())]),
        ("d-ask", BillSplitter(), [find.text("clear-bill".tr())]),
        ("d-rate", ExchangeRates(), [find.text("Aave")]),
      ]) {
        if (only != null && !only.contains(name)) continue;
        t.view.physicalSize = Size(1080, 2340);
        navigatorKey.currentState!.push(MaterialPageRoute(builder: (_) => widget));
        Future settle() async {
          for (var i = 0; i < 6; i++) {
            await t.runAsync(() => Future.delayed(Duration(milliseconds: 100)));
            await t.pump(Duration(milliseconds: 300));
          }
        }

        await settle();
        for (final f in tap) {
          expect(f, findsWidgets, reason: name);
          await t.tap(f.first, warnIfMissed: false);
          await settle();
        }
        expect(t.takeException(), null, reason: name);
        await shoot(t, name);
        navigatorKey.currentState!.popUntil((r) => r.isFirst);
        for (var i = 0; i < 4; i++) await t.pump(Duration(milliseconds: 300));
      }
      // the ones other pages open with a value of their own
      for (final (name, open) in <(String, void Function(BuildContext))>[
        ("d-balance", (c) => openBottomSheet(c, CorrectBalancePopup(wallet: account))),
        ("d-transfer", (c) => openBottomSheet(c, TransferBalancePopup(wallet: account, allowEditWallet: true, showAllEditDetails: true))),
        ("d-colour", (c) => openBottomSheet(c, PopupFramework(title: "select-color".tr(), child: SelectColor(setSelectedColor: (_) {}, selectableColorsList: selectableAccentColors(c))))),
        ("d-networth", (c) => openNetWorthSettings(c)),
        ("form", (c) => psForm(c, title: "Regra", fields: [
              PsField.header("Se"),
              PsField.text("a", "Nome", required: true),
              PsField.money("b", "Valor", initial: 12.5),
              PsField.number("c", "Percentagem", suffix: "%"),
              PsField.choice("d", "Tipo", options: [("x", "Um"), ("y", "Dois")]),
              PsField.color("e", "Cor", colors: selectableColors(c)),
            ])),
      ]) {
        if (only != null && !only.contains(name)) continue;
        t.view.physicalSize = Size(1080, 2340);
        open(navigatorKey.currentContext!);
        for (var i = 0; i < 6; i++) {
          await t.runAsync(() => Future.delayed(Duration(milliseconds: 100)));
          await t.pump(Duration(milliseconds: 300));
        }
        expect(t.takeException(), null, reason: name);
        await shoot(t, name);
        navigatorKey.currentState!.popUntil((r) => r.isFirst);
        for (var i = 0; i < 4; i++) await t.pump(Duration(milliseconds: 300));
      }
      await t.pumpWidget(SizedBox());
      await t.pump(Duration(seconds: 5));
    });
}
