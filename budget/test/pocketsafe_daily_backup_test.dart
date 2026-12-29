// The daily copy: when one is due, and that the file holds the data and opens as the same database version.
import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/pocketsafe/dailyBackup.dart';
import 'package:budget/pocketsafe/native.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/settings.dart';
import 'package:drift/native.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;

  test("due once per calendar day", () {
    final now = DateTime(2026, 3, 10, 0, 5);
    expect(dailyBackupDue("", now), true);
    expect(dailyBackupDue(null, now), true);
    expect(dailyBackupDue("2026-03-09 23:59:00", now), true);
    expect(dailyBackupDue("2026-03-10 00:01:00", now), false);
  });

  test("saves a whole copy, once a day, and only when on", () async {
    final tmp = await Directory.systemTemp.createTemp("psdaily");
    addTearDown(() => tmp.delete(recursive: true));
    messenger.setMockMethodCallHandler(MethodChannel("plugins.flutter.io/path_provider"), (_) async => tmp.path);
    final names = <String>[];
    var fail = false;
    messenger.setMockMethodCallHandler(pocketSafeChannel, (c) async {
      if (c.method != "saveBackup") return null;
      if (fail) throw PlatformException(code: "save");
      names.add(c.arguments["name"]);
      final copy = sqlite3.open(c.arguments["path"]);
      expect(copy.userVersion, schemaVersionGlobal);
      expect(copy.select("select settings_j_s_o_n from app_settings").single.values.single, contains("psDailyBackup"));
      copy.dispose();
      return null;
    });
    SharedPreferences.setMockInitialValues({"userSettings": '{"psDailyBackup":true}'});
    sharedPreferences = await SharedPreferences.getInstance();
    await EasyLocalization.ensureInitialized();
    appStateSettings = await getDefaultPreferences();
    database = FinanceDatabase(NativeDatabase.memory());
    addTearDown(() => database.close());

    expect(await dailyBackup(), false); // off by default
    expect(names, isEmpty);
    appStateSettings["psDailyBackup"] = true;
    fail = true;
    expect(await dailyBackup(), false);
    expect(appStateSettings["psDailyBackupAt"], ""); // tried again on the next opening
    fail = false;
    expect(await dailyBackup(), true);
    expect(await dailyBackup(), true);
    expect(names, hasLength(1));
    expect(names.single, matches(RegExp(r"^pocketsafe-\d{4}-\d\d-\d\d\.sql$")));
    expect(tmp.listSync(), isEmpty);
  });
}
