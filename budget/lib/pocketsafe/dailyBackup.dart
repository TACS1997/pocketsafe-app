// PocketSafe: a copy of all the data in the phone's Documents/PocketSafe, one a day (the last 14 are kept).
// Made on the first opening or return to the app each day: the data only changes while the app is in use.
import 'dart:async';
import 'dart:io';

import 'package:budget/pocketsafe/native.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/navigationFramework.dart' show snackbarKey;
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:budget/functions.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

bool dailyBackupDue(String? last, DateTime now) {
  final d = DateTime.tryParse(last ?? "");
  return d == null || d.year != now.year || d.month != now.month || d.day != now.day;
}

bool _running = false;

/// Returns whether today's copy exists. [force]: also when there's one already (the switch was just turned on).
Future<bool> dailyBackup({bool force = false}) async {
  if (appStateSettings["psDailyBackup"] != true && !force) return false;
  if (_running) return false;
  if (!force && !dailyBackupDue(appStateSettings["psDailyBackupAt"], DateTime.now())) return true;
  _running = true;
  try {
    await backupSettings();
    final file = File("${(await getTemporaryDirectory()).path}/daily.sql");
    if (await file.exists()) await file.delete(); // VACUUM INTO refuses an existing file
    try {
      // A whole copy even while something else is writing, unlike reading db.sqlite
      await database.customStatement("VACUUM INTO ?", [file.path]);
      final now = DateTime.now();
      await pocketSafeChannel.invokeMethod("saveBackup", {"path": file.path, "name": "pocketsafe-${now.toString().substring(0, 10)}.sql"});
      await updateSettings("psDailyBackupAt", now.toString(), updateGlobalState: false);
      return true;
    } finally {
      if (await file.exists()) await file.delete();
    }
  } catch (e) {
    print("PocketSafe daily backup failed: $e");
    if (snackbarKey.currentState != null) openSnackbar(SnackbarMessage(title: "ps-daily-backup-failed".tr(), icon: Icons.error_rounded));
    return false;
  } finally {
    _running = false;
  }
}

class DailyBackupSwitch extends StatefulWidget {
  const DailyBackupSwitch({super.key});
  @override
  State<DailyBackupSwitch> createState() => _DailyBackupSwitchState();
}

class _DailyBackupSwitchState extends State<DailyBackupSwitch> {
  @override
  Widget build(BuildContext context) {
    if (getPlatform(ignoreEmulation: true) != PlatformOS.isAndroid) return SizedBox.shrink();
    final last = DateTime.tryParse(appStateSettings["psDailyBackupAt"] ?? "");
    return SettingsContainerSwitch(
      title: "ps-daily-backup".tr(),
      description: "ps-daily-backup-desc".tr() +
          (last == null ? "" : "\n" + "ps-daily-backup-last".tr(namedArgs: {"when": DateFormat.yMMMd(context.locale.toString()).add_Hm().format(last)})),
      icon: Icons.event_repeat_rounded,
      initialValue: appStateSettings["psDailyBackup"] == true,
      onSwitched: (v) async {
        if (v && !await dailyBackup(force: true)) return false; // stays off, e.g. on Android 9 or older
        await updateSettings("psDailyBackup", v, updateGlobalState: false);
        if (mounted) setState(() {}); // shows when the copy was made
      },
    );
  }
}
