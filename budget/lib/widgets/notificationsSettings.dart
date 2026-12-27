import 'dart:io';
import 'dart:math';

import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/pocketsafe/slip.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/initializeNotifications.dart';
import 'package:budget/struct/notificationsGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/radioItems.dart';
import 'package:budget/widgets/transactionEntry/transactionLabel.dart';
import 'package:budget/widgets/util/showTimePicker.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

bool notificationsGlobalEnabled = kIsWeb == false;

enum ReminderNotificationType {
  IfAppNotOpened,
  DayFromOpen,
  Everyday,
}

class DailyNotificationsSettings extends StatefulWidget {
  const DailyNotificationsSettings({super.key});

  @override
  State<DailyNotificationsSettings> createState() =>
      _DailyNotificationsSettingsState();
}

class _DailyNotificationsSettingsState
    extends State<DailyNotificationsSettings> {
  bool notificationsEnabled = appStateSettings["notifications"];
  ReminderNotificationType selectedReminderType = ReminderNotificationType
      .values[appStateSettings["notificationsReminderType"]];
  TimeOfDay timeOfDay = TimeOfDay(
      hour: appStateSettings["notificationHour"],
      minute: appStateSettings["notificationMinute"]);

  @override
  Widget build(BuildContext context) {
    Map<ReminderNotificationType, String> reminderNotificationTypeTranslations =
        {
      ReminderNotificationType.IfAppNotOpened:
          "daily-notification-type-if-not-opened".tr().capitalizeFirst,
      ReminderNotificationType.DayFromOpen:
          "daily-notification-type-one-day-from-open".tr().capitalizeFirst,
      ReminderNotificationType.Everyday:
          "daily-notification-type-everyday".tr().toLowerCase().capitalizeFirst,
    };

    Future turn() async {
      final value = !notificationsEnabled;
      await updateSettings("notifications", value, updateGlobalState: false);
      if (value) {
        await initializeNotificationsPlatform();
        await setDailyNotifications(context);
      } else {
        await cancelDailyNotification();
      }
      if (mounted) setState(() => notificationsEnabled = value);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LivroRow(
        title: "notifications-reminder".tr(),
        sub: notificationsEnabled ? reminderNotificationTypeTranslations[selectedReminderType] : null,
        end: LivroSwitch(value: notificationsEnabled, onTap: turn),
        onTap: turn,
      ),
      if (notificationsEnabled) ...[
        SlipLine(
          label: "notifications-reminder-type".tr(),
          labelWidth: 128,
          value: reminderNotificationTypeTranslations[selectedReminderType],
          onTap: () => openBottomSheet(
            context,
            PopupFramework(
              title: "notifications-reminder-type".tr(),
              child: RadioItems(
                items: ReminderNotificationType.values,
                initial: selectedReminderType,
                displayFilter: (ReminderNotificationType value) => reminderNotificationTypeTranslations[value] ?? "",
                onChanged: (ReminderNotificationType option) async {
                  await updateSettings("notificationsReminderType", option.index, updateGlobalState: false);
                  setState(() => selectedReminderType = option);
                  popRoute(context);
                },
              ),
            ),
          ),
        ),
        if (selectedReminderType != ReminderNotificationType.DayFromOpen)
          SlipLine(
            label: "alert-time".tr(),
            labelWidth: 128,
            value: getWordedTime(null, DateTime(2000, 1, 1, timeOfDay.hour, timeOfDay.minute)),
            onTap: () async {
              final newTime = await showCustomTimePicker(context, timeOfDay);
              if (newTime == null) return;
              setState(() => timeOfDay = newTime);
              await updateSettings("notificationHour", newTime.hour, pagesNeedingRefresh: [], updateGlobalState: false);
              await updateSettings("notificationMinute", newTime.minute, pagesNeedingRefresh: [], updateGlobalState: false);
              await initializeNotificationsPlatform();
              await setDailyNotifications(context);
            },
          ),
      ],
    ]);
  }
}

class UpcomingTransactionsNotificationsSettings extends StatefulWidget {
  const UpcomingTransactionsNotificationsSettings({super.key});

  @override
  State<UpcomingTransactionsNotificationsSettings> createState() =>
      _UpcomingTransactionsNotificationsSettingsState();
}

class _UpcomingTransactionsNotificationsSettingsState
    extends State<UpcomingTransactionsNotificationsSettings> {
  bool notificationsEnabled =
      appStateSettings["notificationsUpcomingTransactions"];
  final upcoming = database.watchAllOverdueUpcomingTransactions(false);

  @override
  Widget build(BuildContext context) {
    Future turn() async {
      final value = !notificationsEnabled;
      await updateSettings("notificationsUpcomingTransactions", value, updateGlobalState: false);
      if (value) {
        await initializeNotificationsPlatform();
        await scheduleUpcomingTransactionsNotification(context);
      } else {
        await cancelUpcomingTransactionsNotification();
      }
      if (mounted) setState(() => notificationsEnabled = value);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LivroRow(
        title: "ps-nt-bills".tr(),
        sub: "ps-nt-bills-desc".tr(),
        end: LivroSwitch(value: notificationsEnabled, onTap: turn),
        onTap: turn,
      ),
      if (notificationsEnabled) ...[
        LivroHeading("ps-nt-next".tr()),
        StreamBuilder<List<Transaction>>(
          stream: upcoming,
          builder: (context, snapshot) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (snapshot.data?.isEmpty == true) LivroNote("ps-nt-none".tr()),
            for (final Transaction transaction in snapshot.data ?? [])
              StreamBuilder<TransactionCategory>(
                key: ValueKey(transaction.transactionPk),
                stream: database.getCategory(transaction.categoryFk).$1,
                builder: (context, category) {
                  if (!category.hasData) return SizedBox.shrink();
                  final on = transaction.upcomingTransactionNotification ?? true;
                  return LivroRow(
                    title: getTransactionLabelSync(transaction, category.data!),
                    sub: getWordedDateShortMore(transaction.dateCreated) + ", " + getWordedTime(null, transaction.dateCreated),
                    end: LivroSwitch(
                      value: on,
                      onTap: () async {
                        await database.createOrUpdateTransaction(transaction.copyWith(upcomingTransactionNotification: Value(!on)));
                        await initializeNotificationsPlatform();
                        await scheduleUpcomingTransactionsNotification(context);
                      },
                    ),
                    onTap: () => pushRoute(
                      context,
                      AddTransactionPage(transaction: transaction, routesToPopAfterDelete: RoutesToPopAfterDelete.One),
                    ),
                  );
                },
              ),
          ]),
        ),
      ],
    ]);
  }
}

List<String> _reminderStrings = [
  for (int i = 1; i <= 26; i++) "notification-reminder-" + i.toString()
];

Future<bool> scheduleDailyNotification(
    BuildContext context, TimeOfDay timeOfDay,
    {bool scheduleNowDebug = false}) async {
  // If the app was opened on the day the notification was scheduled it will be
  // cancelled and set to the next day because of _nextInstanceOfSetTime
  // If ReminderNotificationType.Everyday is not true
  await cancelDailyNotification();

  AndroidNotificationDetails androidNotificationDetails =
      AndroidNotificationDetails(
    'transactionReminders',
    'Transaction Reminders',
    importance: Importance.max,
    priority: Priority.high,
    color: Theme.of(context).colorScheme.primary,
  );

  DarwinNotificationDetails darwinNotificationDetails =
      DarwinNotificationDetails(threadIdentifier: 'transactionReminders');

  // schedule 2 weeks worth of notifications
  for (int i = (ReminderNotificationType
                  .values[appStateSettings["notificationsReminderType"]] ==
              ReminderNotificationType.Everyday
          ? 0
          : 1);
      i <= 14;
      i++) {
    String chosenMessage =
        _reminderStrings[Random().nextInt(_reminderStrings.length)].tr();
    tz.TZDateTime dateTime = _nextInstanceOfSetTime(timeOfDay, dayOffset: i);
    if (scheduleNowDebug)
      dateTime = tz.TZDateTime.now(tz.local).add(Duration(seconds: i * 5));
    NotificationDetails notificationDetails = NotificationDetails(
      android: androidNotificationDetails,
      iOS: darwinNotificationDetails,
    );
    await flutterLocalNotificationsPlugin.zonedSchedule(
      i,
      'notification-reminder-title'.tr(),
      chosenMessage,
      dateTime,
      notificationDetails,
      androidAllowWhileIdle: true,
      payload: 'addTransaction',
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.dateAndTime,

      // If exact time was used, need USE_EXACT_ALARM and SCHEDULE_EXACT_ALARM permissions
      // which are only meant for calendar/reminder based applications
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
    print("Notification " +
        chosenMessage +
        " scheduled for " +
        dateTime.toString() +
        " with id " +
        i.toString());
  }

  // final List<PendingNotificationRequest> pendingNotificationRequests =
  //     await flutterLocalNotificationsPlugin.pendingNotificationRequests();

  return true;
}

Future<bool> cancelDailyNotification() async {
  // Need to cancel all, including the one at 0 - even if it does not exist
  for (int i = 0; i <= 14; i++) {
    await flutterLocalNotificationsPlugin.cancel(i);
  }
  print("Cancelled notifications for daily reminder");
  return true;
}

Future<bool> scheduleUpcomingTransactionsNotification(context) async {
  await cancelUpcomingTransactionsNotification();

  AndroidNotificationDetails androidNotificationDetails =
      AndroidNotificationDetails(
    'upcomingTransactions',
    'Upcoming Transactions',
    importance: Importance.max,
    priority: Priority.high,
    color: Theme.of(context).colorScheme.primary,
  );

  DarwinNotificationDetails darwinNotificationDetails =
      DarwinNotificationDetails(threadIdentifier: 'upcomingTransactions');

  List<Transaction> upcomingTransactions =
      await database.getAllUpcomingTransactions(
    startDate: DateTime.now().justDay(dayOffset: -1),
    endDate: DateTime.now().justDay(yearOffset: 1),
  );
  // print(upcomingTransactions);
  int idStart = 100;
  for (Transaction upcomingTransaction in upcomingTransactions) {
    idStart++;
    // Note: if upcomingTransactionNotification is NULL the loop will continue and schedule a notification
    if (upcomingTransaction.upcomingTransactionNotification == false) continue;
    if (upcomingTransaction.dateCreated.justDay() == DateTime.now().justDay() &&
        (upcomingTransaction.dateCreated.hour < DateTime.now().hour ||
            (upcomingTransaction.dateCreated.hour == DateTime.now().hour &&
                upcomingTransaction.dateCreated.minute <=
                    DateTime.now().minute))) {
      continue;
    }
    String chosenMessage = await getTransactionLabel(upcomingTransaction);
    tz.TZDateTime dateTime = tz.TZDateTime(
      tz.local,
      upcomingTransaction.dateCreated.year,
      upcomingTransaction.dateCreated.month,
      upcomingTransaction.dateCreated.day,
      upcomingTransaction.dateCreated.hour,
      upcomingTransaction.dateCreated.minute,
    );
    NotificationDetails notificationDetails = NotificationDetails(
      android: androidNotificationDetails,
      iOS: darwinNotificationDetails,
    );
    if (upcomingTransaction.dateCreated.isAfter(DateTime.now())) {
      await flutterLocalNotificationsPlugin.zonedSchedule(
        idStart,
        'notification-upcoming-transaction-title'.tr(),
        chosenMessage,
        dateTime,
        notificationDetails,
        androidAllowWhileIdle: true,
        payload: 'upcomingTransaction',
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,

        // If exact time was used, need USE_EXACT_ALARM and SCHEDULE_EXACT_ALARM permissions
        // which are only meant for calendar/reminder based applications
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } else {
      print("Cannot set up notification before current time!");
    }

    print("Notification " +
        chosenMessage +
        " scheduled for " +
        dateTime.toString() +
        " with id " +
        upcomingTransaction.transactionPk.toString());
  }

  return true;
}

Future<bool> cancelUpcomingTransactionsNotification() async {
  List<Transaction> upcomingTransactions =
      await database.getAllUpcomingTransactions(
    startDate: DateTime.now().justDay(dayOffset: -1),
    endDate: DateTime.now().justDay(dayOffset: 30),
  );
  int idStart = 100;
  for (Transaction upcomingTransaction in upcomingTransactions) {
    idStart++;
    await flutterLocalNotificationsPlugin.cancel(idStart);
  }
  print("Cancelled notifications for upcoming");
  return true;
}

tz.TZDateTime _nextInstanceOfSetTime(TimeOfDay timeOfDay, {int dayOffset = 0}) {
  final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
  // tz.TZDateTime scheduledDate = tz.TZDateTime(
  //     tz.local, now.year, now.month, now.day, timeOfDay.hour, timeOfDay.minute);
  // if (scheduledDate.isBefore(now)) {
  //   scheduledDate = scheduledDate.add(const Duration(days: 1));
  // }

  // add one to current day (if app wasn't opened, it will notify)
  tz.TZDateTime scheduledDate = tz.TZDateTime(tz.local, now.year, now.month,
      now.day + dayOffset, timeOfDay.hour, timeOfDay.minute);

  return scheduledDate;
}

Future<bool> initializeNotificationsPlatform() async {
  if (kIsWeb || Platform.isLinux) {
    return false;
  }
  bool result = await checkNotificationsPermissionAll();
  if (result) {
    print("Notifications initialized");
    return true;
  } else {
    return false;
  }
}

Future<bool> checkNotificationsPermissionIOS() async {
  bool? result = await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>()
      ?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
  if (result != true) return false;
  return true;
}

Future<bool> checkNotificationsPermissionAndroid() async {
  bool? result = await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.requestNotificationsPermission();
  if (result != true) return false;
  return true;
}

Future<bool> checkNotificationsPermissionAll() async {
  try {
    if (Platform.isAndroid) return await checkNotificationsPermissionAndroid();
    if (Platform.isIOS) return await checkNotificationsPermissionIOS();
  } catch (e) {
    print("Error setting up notifications: " + e.toString());
    return false;
  }
  return false;
}
