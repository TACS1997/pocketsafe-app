// PocketSafe: scheduled payments show and count only up to payday.
import 'package:budget/database/initializeDefaultDatabase.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/pocketsafe/insightsLogic.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultCategories.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/settings.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets("scheduled stops at payday, overdue stays", (t) async => t.runAsync(() async {
        driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
        SharedPreferences.setMockInitialValues({});
        sharedPreferences = await SharedPreferences.getInstance();
        appStateSettings = await getDefaultPreferences();
        database = FinanceDatabase(NativeDatabase.memory());
        await database.createOrUpdateWallet(defaultWallet());
        await database.createOrUpdateCategory(defaultCategories().first);
        final now = DateTime.now();
        final payday = now.add(Duration(days: 5));
        appStateSettings["psPayday"] = payday.day;
        final end = beforePayday(payday.day, now);
        for (final (pk, due) in [("late", now.subtract(Duration(days: 3))), ("soon", now.add(Duration(days: 1))), ("after", end.add(Duration(hours: 2)))])
          await database.createOrUpdateTransaction(
              Transaction(
                  transactionPk: pk, name: pk, amount: -10, note: "", categoryFk: defaultCategories().first.categoryPk, walletFk: "0", dateCreated: due,
                  income: false, paid: false, skipPaid: false, type: TransactionSpecialType.upcoming, originalDateDue: due),
              insert: false);
        Future<List<String>> pks(bool? overdue) async => [for (final x in await database.watchAllOverdueUpcomingTransactions(overdue).first) x.transactionPk];
        expect(await pks(null), ["late", "soon"]);
        expect(await pks(false), ["soon"]);
        expect(await pks(true), ["late"]);
        expect(psUntilPayday(now), now);
        expect(psUntilPayday(end.add(Duration(days: 40))), end);
        await database.close();
      }));
}
