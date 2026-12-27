import 'package:budget/colors.dart';
import 'package:budget/functions.dart';
import 'package:budget/pocketsafe/slip.dart';
import 'package:budget/widgets/util/showDatePicker.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class SelectDateRange extends StatefulWidget {
  const SelectDateRange({
    super.key,
    required this.initialStartDate,
    required this.initialEndDate,
    required this.onSelectedStartDate,
    required this.onSelectedEndDate,
    this.padding = const EdgeInsetsDirectional.symmetric(vertical: 10),
  });
  final DateTime? initialStartDate;
  final DateTime? initialEndDate;
  final Function(DateTime?) onSelectedStartDate;
  final Function(DateTime?) onSelectedEndDate;
  final EdgeInsetsDirectional padding;

  @override
  State<SelectDateRange> createState() => _SelectDateRangeState();
}

class _SelectDateRangeState extends State<SelectDateRange> {
  late DateTime? selectedStartDate = widget.initialStartDate;
  late DateTime? selectedEndDate = widget.initialEndDate;

  @override
  Widget build(BuildContext context) {
    String words(DateTime d) => getWordedDateShortMore(d, includeYear: d.year != DateTime.now().year);
    return Padding(
      padding: widget.padding,
      child: Column(children: [
        SlipLine(
          label: "ps-slip-from".tr(),
          value: words(selectedStartDate ?? DateTime.now()),
          onTap: () async {
            final DateTime? picked = await showCustomDatePicker(context, selectedStartDate ?? DateTime.now());
            if (picked != null) save(picked, selectedEndDate);
          },
        ),
        SlipLine(
          label: "ps-slip-until".tr(),
          value: selectedEndDate == null ? "ps-slip-forever".tr() : words(selectedEndDate!),
          empty: selectedEndDate == null,
          onTap: () async {
            final DateTime? picked = await showCustomDatePicker(context, selectedEndDate ?? DateTime.now());
            if (picked != null) save(selectedStartDate, picked);
          },
          end: selectedEndDate == null
              ? null
              : IconButton(
                  tooltip: "clear".tr(),
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.close_rounded, size: 20, color: getColor(context, "textLight")),
                  onPressed: () => save(selectedStartDate, null),
                ),
        ),
      ]),
    );
  }

  /// The earlier one is always the start.
  void save(DateTime? start, DateTime? end) {
    if (start != null && end != null && end.isBefore(start)) (start, end) = (end, start);
    setState(() {
      selectedStartDate = start;
      selectedEndDate = end;
    });
    widget.onSelectedStartDate(start);
    widget.onSelectedEndDate(end);
  }
}
