// Lines already saved with the bank's codes get the readable name, once; anything the user wrote stays.
import 'package:budget/database/initializeDefaultDatabase.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/pocketsafe/catching.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/settings.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test("names made from bank codes are renamed once", () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    sharedPreferences = await SharedPreferences.getInstance();
    appStateSettings = await getDefaultPreferences();
    appStateSettings["psCatchNames"] = {"trf mbway de rui": "Trf Mbway de Rui", "loja": "A minha loja"};
    database = FinanceDatabase(NativeDatabase.memory());
    await database.createOrUpdateWallet(defaultWallet());
    await database.createOrUpdateCategory(insert: true, TransactionCategory(categoryPk: "1", name: "Food", dateCreated: DateTime(2026), order: 0, income: false));
    final category = (await database.getAllCategories()).single.categoryPk;
    Future add(String name, String note) async => await database.createOrUpdateTransaction(
        insert: true,
        Transaction(transactionPk: "-1", name: name, amount: -5, note: note, categoryFk: category, walletFk: "0", dateCreated: DateTime(2026, 11, 3), income: false, paid: true, skipPaid: false));
    await add("Trf Imediata Sepa+ de Ana Exemplo", "TRF IMEDIATA SEPA+ DE ANA  EXEMPLO");
    await add("Trf Mbway de Rui", "my own note"); // the bank's text would be lost
    await add("Cafe Exemplo Loule", "COMPRA CAFE EXEMPLO  LOULE");
    await add("Prenda Continente Porto", "prenda continente porto"); // typed, not the bank's
    await add("Jantar", "TRF MBWAY DE RUI");
    await database.createOrUpdateAssociatedTitle(insert: true, TransactionAssociatedTitle(associatedTitlePk: "-1", categoryFk: category, isExactMatch: false, title: "Trf Imediata Sepa+ de Ana Exemplo", dateCreated: DateTime(2026), order: 0));

    Future<Set<String>> names() async => {for (final t in await database.select(database.transactions).get()) t.name};
    await renameBankTexts();
    expect(await names(), {"Ana Exemplo", "Trf Mbway de Rui", "Cafe Exemplo", "Prenda Continente Porto", "Jantar"});
    expect((await database.getAllAssociatedTitles()).map((a) => a.title), contains("Ana Exemplo"));
    expect(appStateSettings["psCatchNames"], {"trf mbway de rui": "Rui", "loja": "A minha loja"});

    await add("Trf Mbway de Ana", "TRF MBWAY DE ANA");
    await renameBankTexts(); // not again
    expect(await names(), contains("Trf Mbway de Ana"));
  });
}
