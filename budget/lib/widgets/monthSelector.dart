import 'package:budget/colors.dart';
import 'package:budget/functions.dart';
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/util/showDatePicker.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

/// PocketSafe: the month before and the month after, one touch away; the calendar goes to any other.
class MonthSelector extends StatefulWidget {
  const MonthSelector({Key? key, required this.setSelectedDateStart}) : super(key: key);

  /// The first day of the month chosen, and how many months it is from this one.
  final Function(DateTime, int) setSelectedDateStart;
  @override
  State<MonthSelector> createState() => MonthSelectorState();
}

class MonthSelectorState extends State<MonthSelector> {
  int pageOffset = 0;

  void setSelectedDateStart(DateTime dateTime, int offset) => setState(() => pageOffset = offset);

  void go(int offset) => widget.setSelectedDateStart(DateTime.now().firstDayOfMonth().justDay(monthOffset: offset), offset);

  @override
  Widget build(BuildContext context) {
    final muted = getColor(context, "textLight"), now = DateTime.now();
    Widget side(int offset) {
      final before = offset < pageOffset;
      final month = now.firstDayOfMonth().justDay(monthOffset: offset);
      final name = DateFormat.LLLL(context.locale.toString()).format(month) + (month.year == now.year ? "" : " ${month.year}");
      final icon = Icon(before ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, size: 20, color: muted);
      return InkWell(
        onTap: () => go(offset),
        child: Row(mainAxisAlignment: before ? MainAxisAlignment.start : MainAxisAlignment.end, children: [
          if (before) icon,
          Flexible(child: TextFont(text: name, fontSize: 15, textColor: muted, maxLines: 1)),
          if (!before) icon,
        ]),
      );
    }

    return Container(
      color: Theme.of(context).colorScheme.background,
      height: 46,
      padding: livroSide,
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "dividerColor")))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: side(pageOffset - 1)),
          if (pageOffset != 0)
            InkWell(
              onTap: () => go(0),
              child: Center(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: TextFont(text: "today".tr(), fontSize: 15, textColor: Theme.of(context).colorScheme.primary))),
            ),
          IconButton(
            tooltip: "ps-pick-month".tr(),
            icon: Icon(Icons.calendar_month_rounded, size: 20, color: muted),
            onPressed: () async {
              final d = await showCustomDatePicker(context, now.firstDayOfMonth().justDay(monthOffset: pageOffset));
              if (d != null) go((d.year - now.year) * 12 + d.month - now.month);
            },
          ),
          Expanded(child: side(pageOffset + 1)),
        ]),
      ),
    );
  }
}
