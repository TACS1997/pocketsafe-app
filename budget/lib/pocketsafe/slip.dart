// The parts of the "new entry" slip: three squares to pick the kind, and ruled lines "label  value ›".
import 'package:budget/colors.dart';
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:flutter/material.dart';

/// Equal squares side by side, the chosen one in ink.
class SlipKinds extends StatelessWidget {
  const SlipKinds({super.key, required this.kinds, required this.selected, required this.onTap, this.margin = livroSide});
  final EdgeInsetsGeometry margin;
  final List<String> kinds;
  final int selected;
  final void Function(int) onTap;
  @override
  Widget build(BuildContext context) {
    final ink = getColor(context, "black");
    return Container(
      margin: margin,
      decoration: BoxDecoration(border: Border.all(color: ink)),
      child: Row(children: [
        for (var i = 0; i < kinds.length; i++)
          Expanded(
            child: Semantics(
              button: true,
              selected: i == selected,
              child: Material(
                color: i == selected ? ink : Colors.transparent,
                child: InkWell(
                  onTap: () => onTap(i),
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: TextFont(text: kinds[i], fontSize: 16, textColor: i == selected ? Theme.of(context).colorScheme.background : ink),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// One line of the slip. [field] takes the place of the value when it's typed right there.
class SlipLine extends StatelessWidget {
  const SlipLine({super.key, required this.label, this.value, this.empty = false, this.field, this.end, this.onTap, this.onLongPress, this.labelWidth = 96});
  final double labelWidth;
  final String label;
  final String? value;
  final bool empty;
  final Widget? field, end;
  final VoidCallback? onTap, onLongPress;
  @override
  Widget build(BuildContext context) {
    final muted = getColor(context, "textLight");
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        margin: livroSide,
        constraints: const BoxConstraints(minHeight: 48),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "dividerColor")))),
        child: Row(children: [
          SizedBox(width: field == null ? labelWidth : labelWidth - 23, child: TextFont(text: label, fontSize: 14, textColor: muted, maxLines: 3)),
          Expanded(child: field ?? TextFont(text: value ?? "", fontSize: 16, maxLines: 2, textColor: empty ? muted : null)),
          if (end != null) end! else if (field == null) Icon(Icons.chevron_right_rounded, size: 22, color: muted),
        ]),
      ),
    );
  }
}
