import 'package:budget/colors.dart';
import 'package:budget/functions.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

/// PocketSafe: a day of the diary. Its number, the day of the week, and what it added up to, over a ruled line.
class DateDivider extends StatelessWidget {
  DateDivider({
    Key? key,
    required this.date,
    this.info,
    this.color,
    this.useHorizontalPaddingConstrained = true,
    this.afterDate = "",
    this.maxLines = 2,
    this.showMonth = true,
  }) : super(key: key);

  final DateTime date;
  final String? info;
  final Color? color;
  final bool useHorizontalPaddingConstrained;
  final String afterDate;
  final int? maxLines;
  final bool showMonth;

  @override
  Widget build(BuildContext context) {
    final l = context.locale.toString(), now = DateTime.now();
    final days = date.justDay().difference(now.justDay()).inHours / 24; // hours: a day the clock changes has 23 or 25
    final near = {0: "today", -1: "yesterday", 1: "tomorrow"}[days.round()];
    final text = [
      DateFormat.EEEE(l).format(date),
      if (near != null) near.tr().toLowerCase(),
      if (showMonth && near == null || date.year != now.year) DateFormat(date.year == now.year ? "MMM" : "MMM y", l).format(date).replaceAll(".", ""),
    ].join(", ");
    return Container(
      color: color ?? Theme.of(context).colorScheme.background,
      padding: EdgeInsetsDirectional.symmetric(horizontal: (useHorizontalPaddingConstrained ? getHorizontalPaddingConstrained(context) : 0) + 16),
      child: Container(
        padding: const EdgeInsets.only(top: 14, bottom: 4),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "black")))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          TextFont(text: "${date.day}", fontSize: 24, fontWeight: FontWeight.bold),
          SizedBox(width: 10),
          Expanded(child: TextFont(text: text + afterDate, fontSize: 14, textColor: getColor(context, "textLight"), maxLines: maxLines)),
          if (info != null && info != "") ...[SizedBox(width: 10), TextFont(text: info!, fontSize: 14, textColor: getColor(context, "textLight"))],
        ]),
      ),
    );
  }
}
