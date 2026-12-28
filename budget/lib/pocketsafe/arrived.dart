// PocketSafe: a payment that arrives (a caught notification, a bank line) against what the app already has, with the bank
// reconciliation's own rules (checkStatement). In the app: nothing is asked. Scheduled: confirmed. Anything unsure: asked.
//
// With the app closed, Arrivals.kt runs [caughtInBackground] in an engine of its own, without plugins, reading only;
// what it finds is written the next time the app opens ([settleCaught]).
import 'dart:convert';
import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart' show pushRoute;
import 'package:budget/pages/upcomingOverdueTransactionsPage.dart';
import 'package:budget/pocketsafe/autoFeatures.dart' show psRuleFor;
import 'package:budget/pocketsafe/catching.dart' show psLearned;
import 'package:budget/pocketsafe/caughtInfo.dart';
import 'package:budget/pocketsafe/native.dart';
import 'package:budget/pocketsafe/recorded.dart' show payScheduled;
import 'package:budget/pocketsafe/statementCsv.dart' show statementPlain;
import 'package:budget/pocketsafe/statementMatch.dart';
import 'package:budget/pocketsafe/statementPage.dart' show entryOf, knowNames;
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/navigationFramework.dart' show navigatorKey;
import 'package:budget/widgets/openSnackbar.dart';
import 'package:drift/drift.dart' show ComparableExpr;
import 'package:drift/native.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sqlite3/sqlite3.dart' show OpenMode, sqlite3;

/// there = in the app already · due = the scheduled line it pays · ask = new, or not sure
enum Arrival { there, due, ask }

typedef Arrived = ({Arrival state, List<Transaction> lines});

const _scheduled = {TransactionSpecialType.upcoming, TransactionSpecialType.subscription, TransactionSpecialType.repetitive};

/// Whether a bank line surely pays the scheduled one it was matched to: the same shop, or a transfer between your
/// accounts that the bank calls one. The amount is always the same here; the day alone isn't enough to change anything.
bool paysScheduled(StatementRow row, AppEntry<Transaction> e, String text) =>
    !e.paid && e.cents == row.cents && (sameNames(row.shop, e.shop) || (e.item.categoryFk == "0" && RegExp(r"\b(trf|transf)").hasMatch(statementPlain(text))));

/// The account a caught payment is from, as far as it's known: a rule's, the card's, or the app's.
String? caughtWallet(Caught c, String title) {
  final wallets = psLearned("psCatchWallets"), card = caughtCard(c.text);
  return (psRuleFor(title) ?? psRuleFor(c.text))?["walletPk"] ?? wallets["card:$card"] ?? wallets["app:${c.pkg}"];
}

/// [c] against the app's [lines]. [all]: everything caught, to know which lines an earlier notification of the same app
/// already stood for: a second equal coffee is another one.
Arrived arrivalOf(Caught c, List<Transaction> lines, List<Caught> all) {
  final name = c.named ? c.merchant : "";
  final row = StatementRow(c.isDebit ? (c.due ?? c.time) : caughtTime(c.text, c.time), name, name, c.cents);
  if (c.named) knowNames([row]);
  final wallet = caughtWallet(c, row.knownAs == "" ? name : row.knownAs);
  final taken = {for (final o in all) if (o.id != c.id && o.pkg == c.pkg) ...o.lines};
  final day = DateTime(row.date.year, row.date.month, row.date.day);
  final check = checkStatement(
    [row],
    [
      for (final t in lines)
        if ((wallet == null ? t.walletFk != appStateSettings["psPartnerWallet"] : t.walletFk == wallet) &&
            (t.paid || (_scheduled.contains(t.type) && !t.skipPaid)))
          entryOf(t, taken.contains(t.transactionPk) ? {t.transactionPk: "another"} : const {})
    ],
    period: (day.subtract(Duration(days: 7)), day.add(Duration(days: 7))),
  );
  final r = check.rows.single;
  if (r.state != RowState.ok && r.state != RowState.news) return (state: Arrival.ask, lines: const []);
  final found = [for (final e in r.lines) e.item];
  // A direct debit's email only announces it: with the line scheduled there's nothing left to ask, nor to confirm yet.
  if (r.lines.every((e) => e.paid || c.isDebit)) return (state: Arrival.there, lines: found);
  return paysScheduled(row, r.entry!, c.text) ? (state: Arrival.due, lines: found) : (state: Arrival.ask, lines: const []);
}

Future<List<Transaction>> _linesNear(Iterable<Caught> caught) async {
  final days = [for (final c in caught) ...[c.time, c.due ?? c.time]]..sort();
  return (database.select(database.transactions)
        ..where((t) => t.dateCreated.isBetweenValues(days.first.subtract(Duration(days: 11)), days.last.add(Duration(days: 11)))))
      .get();
}

Future _queue = Future.value();

/// Answers by itself every caught payment that needs no question, and confirms what was found with the app closed.
/// One at a time: a notification and the app opening can ask for it together. [but]: the one you just tapped.
Future settleCaught({int? but}) => _queue = _queue.then((_) => _settle(but)).catchError((e) => print("PocketSafe arrivals: $e"));

Future _settle(int? but) async {
  final names = <String>[];
  for (final id in [for (final c in await nativeCaught()) if ((c.state == "new" || c.state == "due") && c.id != but) c.id]) {
    final all = await nativeCaught(); // read again: the one before may have taken a line
    final c = all.where((c) => c.id == id).firstOrNull;
    if (c == null) continue;
    final (:state, :lines) = arrivalOf(c, await _linesNear([c]), all);
    if (state == Arrival.ask) {
      // found while closed, but the line was changed or deleted since
      if (c.state == "due") await setCaughtState(c.id, "new");
      continue;
    }
    if (state == Arrival.due) {
      await payScheduled(lines.single, date: caughtTime(c.text, c.time), note: c.text);
      names.add(lines.single.name);
    }
    await setCaughtState(c.id, state == Arrival.due || c.state == "due" ? "done" : "there", [for (final t in lines) t.transactionPk]);
  }
  sayPaid(names);
}

/// "Confirmed: Gym, Rent": which scheduled payments arrived and were marked as paid.
void sayPaid(List<String> names) {
  if (names.isEmpty) return;
  openSnackbar(SnackbarMessage(
    title: "ps-arrived-paid".tr(),
    description: names.map((n) => n.trim() == "" ? "ps-recorded-untitled".tr() : n).join(", "),
    icon: Icons.event_available_rounded,
    timeout: Duration(seconds: 8),
    onTap: () {
      final context = navigatorKey.currentContext;
      if (context != null) pushRoute(context, UpcomingOverdueTransactions(overdueTransactions: null));
    },
  ));
}

/// What the notification that just came is, asked by Arrivals.kt while the app is alive: the name of its state after.
Future<Map<String, String>> caughtArrived(int id) async {
  final before = (await nativeCaught()).where((c) => c.id == id).firstOrNull;
  if (before == null) return {};
  final found = arrivalOf(before, await _linesNear([before]), await nativeCaught());
  await settleCaught();
  return {"state": found.state.name, "name": found.lines.firstOrNull?.name ?? ""};
}

/// The same with the app closed. Everything comes from Arrivals.kt: no plugin runs here, and nothing is written.
@pragma('vm:entry-point')
Future<void> caughtInBackground() async {
  WidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel("pocketsafe/arrivals");
  final given = Map<String, dynamic>.from(jsonDecode(await channel.invokeMethod<String>("take") ?? "{}"));
  var answer = <String, dynamic>{"state": Arrival.ask.name};
  try {
    final all = [for (final c in given["caught"]) Caught(Map<String, dynamic>.from(c))];
    final c = all.firstWhere((c) => c.id == given["id"]);
    appStateSettings = Map<String, dynamic>.from(jsonDecode(given["settings"]));
    if (File(given["db"]).existsSync()) {
      final raw = sqlite3.open(given["db"], mode: OpenMode.readOnly);
      // after an update that changed the database, the app itself has to open it first
      if (raw.select("PRAGMA user_version").single.values.single == schemaVersionGlobal) {
        database = FinanceDatabase(NativeDatabase.opened(raw));
        final found = arrivalOf(c, await _linesNear([c]), all);
        answer = {
          "state": found.state.name,
          "name": found.lines.firstOrNull?.name ?? "",
          "lines": [for (final t in found.lines) t.transactionPk],
        };
        await database.close();
      }
      raw.dispose();
    }
  } catch (e) {
    print("PocketSafe arrivals: $e"); // asked, as before
  }
  await channel.invokeMethod("answer", jsonEncode(answer));
}
