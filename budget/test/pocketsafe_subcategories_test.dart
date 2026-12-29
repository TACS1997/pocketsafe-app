// Rules and IRS types with subcategories, what counts as unplanned, and the age of money without transfers. Made-up lines.
import 'package:budget/database/tables.dart';
import 'package:budget/pocketsafe/autoFeatures.dart';
import 'package:budget/pocketsafe/insightsMore.dart';
import 'package:budget/pocketsafe/irs.dart';
import 'package:budget/pocketsafe/psData.dart';
import 'package:budget/struct/settings.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 12, 20);
Transaction line(String pk, {double amount = -10, String category = "food", String? sub, String wallet = "w", TransactionSpecialType? type, String? paired, String? goal, MethodAdded? added}) => Transaction(
    transactionPk: pk, name: pk, amount: amount, note: "", categoryFk: category, subCategoryFk: sub, walletFk: wallet, dateCreated: now, income: amount > 0,
    paid: true, skipPaid: false, type: type, pairedTransactionFk: paired, objectiveFk: goal, methodAdded: added);

Budget budget({List<String>? categories, List<String>? wallets, List<String>? without}) => Budget(
    budgetPk: "b", name: "b", amount: 100, startDate: DateTime(2026), endDate: DateTime(2027), categoryFks: categories, categoryFksExclude: without, walletFks: wallets,
    income: false, archived: false, addedTransactionsOnly: false, periodLength: 1, reoccurrence: BudgetReoccurence.monthly, dateCreated: DateTime(2026),
    pinned: false, order: 0, walletFk: "w", isAbsoluteSpendingLimit: false);

void main() {
  test("a rule sets the subcategory, and clears the old one when it has none", () {
    appStateSettings = {"psFeatures": {}, "psRules": [{"contains": "talho", "categoryPk": "food", "subcategoryPk": "meat"}, {"contains": "bar", "categoryPk": "out"}]};
    Transaction ruled(String name) => psApplyRules(line(name, category: "x", sub: "old", added: MethodAdded.csv));
    expect((ruled("Talho").categoryFk, ruled("Talho").subCategoryFk), ("food", "meat"));
    expect((ruled("Bar").categoryFk, ruled("Bar").subCategoryFk), ("out", null));
  });

  test("a subcategory's IRS type wins over its category's", () {
    appStateSettings = {"psIrsCat": {"food": "gerais", "out": "ivaRestauracao", "gifts": "none"}};
    expect(irsTypeOf(line("a")), "gerais");
    expect(irsTypeOf(line("a", sub: "other")), "gerais");
    expect(irsTypeOf(line("a", sub: "out")), "ivaRestauracao");
    expect(irsTypeOf(line("a", sub: "gifts")), null);
  });

  test("unplanned: outside the budgets' own rules, not scheduled, not for a goal", () {
    appStateSettings = {};
    final d = PsData([
      line("plain"),
      line("sub", sub: "meat"),
      line("other account", wallet: "z"),
      line("rent", category: "home", type: TransactionSpecialType.subscription),
      line("goal", category: "home", goal: "g"),
      line("correction", category: "0"),
      line("income", amount: 50),
    ], [], {});
    List<String> of(List<Budget> b) => [for (final t in unplannedSpending(d, b, now)) t.name];
    expect(of([]), ["plain", "sub", "other account"]);
    expect(of([budget(categories: ["meat"])]), ["plain", "other account"]);
    expect(of([budget(wallets: ["w"])]), ["other account"]);
    expect(of([budget(without: ["meat"])]), ["sub"]);
    expect(of([budget()]), []);
  });

  test("the age of money leaves both sides of a transfer out", () {
    appStateSettings = {};
    final d = PsData([line("pay", amount: 100), line("out", category: "0"), line("in", amount: 10, category: "0", paired: "out")], [], {});
    expect([for (final l in d.outside) l.title], ["pay"]);
  });
}
