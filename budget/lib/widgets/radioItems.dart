import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/colors.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:flutter/material.dart';

class RadioItems<T> extends StatefulWidget {
  final T initial;
  final List<T> items;
  final String Function(T item)? getDescription;
  final String Function(T item)? getEndInfo;
  final Function(T item) onChanged;
  final String Function(T item)? displayFilter;
  final Color? Function(T item)? colorFilter;
  final Function(T item)? onLongPress;
  final bool ifNullSelectNone;
  final bool itemsAreFonts;
  final bool Function(T item)? getSelected;

  const RadioItems({
    Key? key,
    required this.initial,
    required this.items,
    this.getDescription,
    this.getEndInfo,
    required this.onChanged,
    this.onLongPress,
    this.displayFilter,
    this.colorFilter,
    this.getSelected,
    this.ifNullSelectNone = false,
    this.itemsAreFonts = false,
  }) : super(key: key);

  @override
  State<RadioItems<T>> createState() => _RadioItemsState<T>();
}

class _RadioItemsState<T> extends State<RadioItems<T>> {
  T? currentValue;

  @override
  void initState() {
    super.initState();
    currentValue = widget.initial;
  }

  @override
  Widget build(BuildContext context) {
    List<Widget> children = [];
    int index = -1;
    for (T item in widget.items) {
      index += 1;
      bool selected = false;
      if (currentValue == item ||
          (widget.getSelected != null && widget.getSelected!(item)))
        selected = true;
      if (item == null && widget.ifNullSelectNone == true) selected = false;
      bool noDescription =
          widget.getDescription == null || widget.getDescription!(item) == "";
      final colour = widget.colorFilter?.call(item);
      children.add(
        LivroOption(
          mark: LivroTick(selected, colour: colour, icon: null),
          onLongPress: widget.onLongPress != null ? () => widget.onLongPress!(item) : null,
          onTap: () {
            setState(() {
              currentValue = item;
            });
            widget.onChanged(item);
          },
          end: widget.getEndInfo == null ? null : TextFont(fontSize: 15, text: widget.getEndInfo!(item), maxLines: 3, textAlign: TextAlign.end),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.itemsAreFonts == true && (item != "Avenir" || appStateSettings["font"] != "Avenir"))
                Text(
                  widget.displayFilter == null ? item.toString() : widget.displayFilter!(item),
                  style: TextStyle(fontSize: 17, fontFamily: item.toString()),
                )
              else
                TextFont(
                  fontSize: 17,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  text: widget.displayFilter == null ? item.toString() : widget.displayFilter!(item),
                  maxLines: 3,
                ),
              if (!noDescription) TextFont(fontSize: 14, text: widget.getDescription!(item), maxLines: 3, textColor: getColor(context, "textLight")),
            ],
          ),
        ),
      );
    }
    return Column(
      children: children,
    );
  }
}

class CheckItems<T> extends StatefulWidget {
  final List<T>? initial;
  final List<T> items;
  final Function(List<T> currentValues) onChanged;
  final String Function(T item, int itemIndex)? displayFilter;
  final Color? Function(T item)? colorFilter;
  final Function(T item)? onLongPress;
  final Widget Function(
      List<T> currentValues,
      T item,
      bool selected,
      void Function(T item) addItem,
      void Function(T item) removeItem)? buildSuffix;
  final double? minVerticalPadding;
  final bool allSelected;
  final bool syncWithInitial;
  final bool triggerInitialOnChanged;
  final IconData? selectedIcon;
  final IconData? unSelectedIcon;

  const CheckItems({
    Key? key,
    this.initial,
    required this.items,
    required this.onChanged,
    this.onLongPress,
    this.displayFilter,
    this.colorFilter,
    this.buildSuffix,
    this.minVerticalPadding,
    this.allSelected = false,
    this.syncWithInitial = false,
    this.triggerInitialOnChanged = true,
    this.selectedIcon,
    this.unSelectedIcon,
  }) : super(key: key);

  @override
  State<CheckItems<T>> createState() => _CheckItemsState<T>();
}

class _CheckItemsState<T> extends State<CheckItems<T>> {
  List<T> currentValues = [];

  @override
  void initState() {
    super.initState();
    currentValues = widget.initial ?? [];
    Future.delayed(Duration.zero, () {
      if (widget.triggerInitialOnChanged) widget.onChanged(currentValues);
    });
  }

  void didUpdateWidget(oldWidget) {
    if (oldWidget != widget && widget.syncWithInitial) {
      setState(() {
        currentValues = widget.initial ?? [];
      });
    }
  }

  void addEntry(T item) {
    int index = currentValues.indexOf(item);
    if (index == -1) {
      currentValues.add(item);
    }
    widget.onChanged(currentValues);
  }

  void removeEntry(T item) {
    int index = currentValues.indexOf(item);
    if (index != -1) {
      currentValues.removeAt(index);
    }
    widget.onChanged(currentValues);
  }

  @override
  Widget build(BuildContext context) {
    List<Widget> children = [];
    for (int itemIndex = 0; itemIndex < widget.items.length; itemIndex++) {
      T item = widget.items[itemIndex];
      bool selected = false;
      if (currentValues.contains(item) || widget.allSelected) selected = true;
      children.add(
        LivroOption(
          mark: LivroTick(selected, colour: widget.colorFilter?.call(item), icon: selected ? widget.selectedIcon : widget.unSelectedIcon),
          onLongPress: widget.onLongPress != null ? () => widget.onLongPress!(item) : null,
          onTap: () {
            setState(() {
              int index = currentValues.indexOf(item);
              if (index != -1) {
                currentValues.removeAt(index);
              } else {
                currentValues.add(item);
              }
            });
            widget.onChanged(currentValues);
          },
          end: widget.buildSuffix?.call(currentValues, item, selected, addEntry, removeEntry),
          child: TextFont(
            fontSize: 17,
            text: widget.displayFilter == null ? item.toString() : widget.displayFilter!(item, itemIndex),
            maxLines: 3,
          ),
        ),
      );
    }
    return Column(
      children: children,
    );
  }
}

/// One choice of a drawer: a square mark, the words, and a rule below.
class LivroOption extends StatelessWidget {
  const LivroOption({super.key, required this.mark, required this.child, this.end, this.onTap, this.onLongPress});
  final Widget mark, child;
  final Widget? end;
  final VoidCallback? onTap, onLongPress;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "dividerColor")))),
          child: Row(children: [mark, SizedBox(width: 14), Expanded(child: child), if (end != null) ...[SizedBox(width: 8), end!]]),
        ),
      );
}
