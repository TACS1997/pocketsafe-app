import 'package:budget/functions.dart';
import 'package:budget/struct/dateTimePickerLocalizationsDelegate.dart';
import 'package:budget/widgets/textInput.dart';
import 'package:budget/widgets/timeDigits.dart';
import 'package:flutter/material.dart';

Future<TimeOfDay?> showCustomTimePicker(
    BuildContext context, TimeOfDay initialTime,
    {String? confirmText}) async {
  minimizeKeyboard(context);
  TimeOfDay? newTime = await showTimePicker(
    context: context,
    useRootNavigator: false,
    initialTime: initialTime,
    initialEntryMode: TimePickerEntryMode.dial,
    helpText: "",
    confirmText: confirmText,
    builder: (BuildContext context, Widget? child) {
      final scheme = Theme.of(context).colorScheme;
      return Theme(
        data: Theme.of(context).copyWith(
          timePickerTheme: TimePickerThemeData(
            shape: const RoundedRectangleBorder(),
            hourMinuteShape: const RoundedRectangleBorder(),
            dayPeriodShape: RoundedRectangleBorder(side: BorderSide(color: scheme.onSurface)),
            backgroundColor: scheme.background,
            hourMinuteTextStyle: const TextStyle(fontFamily: "IBMPlexMono", fontSize: 48, height: 1.1, fontWeight: FontWeight.w600),
          ),
        ),
        child: Apply24HourFormatSetting(
          materialLocalizations: MaterialLocalizations.of(context),
          child: child ?? SizedBox.shrink(),
        ),
      );
    },
  );

  return newTime;
}

class Apply24HourFormatSetting extends StatelessWidget {
  const Apply24HourFormatSetting(
      {required this.child, super.key, required this.materialLocalizations});
  final Widget child;
  final MaterialLocalizations materialLocalizations;

  @override
  Widget build(BuildContext context) {
    if (isSetting24HourFormat() == null) return child;
    DateTimePickerLocalizationsDelegate delegate =
        DateTimePickerLocalizationsDelegate(
      materialLocalizations: materialLocalizations,
    );
    return Localizations.override(
      context: context,
      // We have to force the locale to english. If it is "fr" it will always be 24 hours :(
      // See: https://github.com/flutter/flutter/issues/54839 which is slightly incorrect in its implementation
      // We apply the translations to the actual time picker when opened
      // Only issue: AM and PM is not correctly translated... so we fix that with a custom delegate
      locale: Locale("en", "US"),
      delegates: [delegate],
      child: MediaQuery(
        child: child,
        data: MediaQuery.of(context).copyWith(
          alwaysUse24HourFormat: isSetting24HourFormat(),
        ),
      ),
    );
  }
}
