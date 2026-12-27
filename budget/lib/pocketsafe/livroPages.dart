// The parts the account book's pages are made of: ruled headings, ruled rows, tiles with a figure.
import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/budgetPage.dart';
import 'package:budget/pocketsafe/budgetCap.dart';
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:drift/drift.dart' show BooleanExpressionOperators, ComparableExpr;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// "Pessoas ........ 2" over a ruled line.
class LivroHeading extends StatelessWidget {
  const LivroHeading(this.text, {super.key, this.end, this.top = 22});
  final String text;
  final Widget? end;
  final double top;
  @override
  Widget build(BuildContext context) => Container(
        margin: EdgeInsetsDirectional.fromSTEB(16, top, 16, 0),
        padding: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "black")))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: TextFont(text: text, fontSize: 17, fontWeight: FontWeight.bold, maxLines: 2)),
          if (end != null) end!,
        ]),
      );
}

/// A ruled row: the name, a note under it, a value or a sign at the end.
class LivroRow extends StatelessWidget {
  const LivroRow({super.key, required this.title, this.sub, this.value, this.valueColour, this.titleColour, this.end, this.onTap, this.onLongPress});
  final String title;
  final String? sub, value;
  final Color? valueColour, titleColour;
  final Widget? end;
  final VoidCallback? onTap, onLongPress;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          margin: livroSide,
          padding: const EdgeInsets.symmetric(vertical: 9),
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "dividerColor")))),
          child: Row(children: [
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                TextFont(text: title, fontSize: 16, maxLines: 4, textColor: titleColour),
                if (sub != null) TextFont(text: sub!, fontSize: 13, maxLines: 6, textColor: getColor(context, "textLight")),
              ]),
            ),
            if (value != null) ...[SizedBox(width: 12), TextFont(text: value!, fontSize: 15, textColor: valueColour)],
            if (end != null) ...[SizedBox(width: 12), end!],
          ]),
        ),
      );
}

/// A square bar, [part] of it filled.
class LivroBar extends StatelessWidget {
  const LivroBar({super.key, required this.part, this.colour, this.height = 8});
  final double part, height;
  final Color? colour;
  @override
  Widget build(BuildContext context) => Container(
        height: height,
        color: getColor(context, "dividerColor"),
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: part.isFinite ? part.clamp(0.0, 1.0).toDouble() : 0,
          heightFactor: 1,
          child: ColoredBox(color: colour ?? Theme.of(context).colorScheme.primary),
        ),
      );
}

/// A square with a name and one figure.
class LivroTile extends StatelessWidget {
  const LivroTile({super.key, required this.label, required this.value, this.colour, required this.onTap});
  final String label, value;
  final Color? colour;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: getColor(context, "lightDarkAccent"),
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 78),
            padding: const EdgeInsets.all(13),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              TextFont(text: label, fontSize: 15, maxLines: 1),
              SizedBox(height: 6),
              FittedBox(fit: BoxFit.scaleDown, child: TextFont(text: value, fontSize: 19, textColor: colour)),
            ]),
          ),
        ),
      );
}

/// What a budget spent (always positive when spending), and what it may spend, over the period of [on].
class WatchBudgetSpent extends StatelessWidget {
  const WatchBudgetSpent({super.key, required this.budget, required this.builder});
  final Budget budget;
  final Widget Function(BuildContext, double spent, double amount) builder;
  @override
  Widget build(BuildContext context) => _WatchBudget(budget, (context, rows) {
        final all = Provider.of<AllWallets>(context), spent = rows.fold(0.0, (double t, c) => t + c.total) * determineBudgetPolarity(budget);
        return builder(context, spent, cappedBudget(budget, budgetAmountToPrimaryCurrency(all, budget), spent, getBudgetDate(budget, DateTime.now()), context: context));
      });
}

/// What each category (and subcategory) of a budget spent in its current period.
class WatchBudgetCategories extends StatelessWidget {
  const WatchBudgetCategories({super.key, required this.budget, required this.builder});
  final Budget budget;
  final Widget Function(BuildContext, Map<String, double> spent) builder;
  @override
  Widget build(BuildContext context) =>
      _WatchBudget(budget, subs: true, (context, rows) => builder(context, {for (final c in rows) c.category.categoryPk: c.total * determineBudgetPolarity(budget)}));
}

class _WatchBudget extends StatelessWidget {
  const _WatchBudget(this.budget, this.builder, {this.subs = false});
  final Budget budget;
  final bool subs;
  final Widget Function(BuildContext, List<CategoryWithTotal>) builder;
  @override
  Widget build(BuildContext context) {
    final range = getBudgetDate(budget, DateTime.now());
    return StreamBuilder<List<CategoryWithTotal>>(
      stream: database.watchTotalSpentInEachCategoryInTimeRangeFromCategories(
        allWallets: Provider.of<AllWallets>(context),
        start: range.start,
        end: range.end,
        categoryFks: budget.categoryFks,
        categoryFksExclude: budget.categoryFksExclude,
        budgetTransactionFilters: budget.budgetTransactionFilters,
        memberTransactionFilters: budget.memberTransactionFilters,
        onlyShowTransactionsBelongingToBudgetPk: budget.sharedKey != null || budget.addedTransactionsOnly == true ? budget.budgetPk : null,
        budget: budget,
        includeAllSubCategories: subs,
        countUnassignedTransactions: subs,
      ),
      builder: (context, s) => builder(context, s.data ?? []),
    );
  }
}

/// The line under a total, drawn twice.
class LivroDouble extends StatelessWidget {
  const LivroDouble({super.key, this.margin = livroSide});
  final EdgeInsetsGeometry margin;
  @override
  Widget build(BuildContext context) => Padding(padding: margin, child: Column(children: [LivroRule(ink: true), SizedBox(height: 2), LivroRule(ink: true)]));
}

/// A small explanation in the quiet colour.
class LivroNote extends StatelessWidget {
  const LivroNote(this.text, {super.key, this.onTap});
  final String text;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: livroSide.add(const EdgeInsets.symmetric(vertical: 12)),
          child: SizedBox(width: double.infinity, child: TextFont(text: text, fontSize: 14, maxLines: 20, textColor: getColor(context, "textLight"))),
        ),
      );
}

/// The conclusion in a sentence: the parts between *asterisks* stand out, in [colours] one after the other.
class LivroSay extends StatelessWidget {
  const LivroSay(this.text, {super.key, this.colours = const [], this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 12)});
  final String text;
  final List<Color?> colours;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) {
    final parts = text.split("*");
    return Padding(
      padding: padding,
      child: Text.rich(
        TextSpan(
          style: TextStyle(fontFamily: appStateSettings["font"], fontFamilyFallback: ["Inter"], fontSize: 20, height: 1.35, color: getColor(context, "black")),
          children: [
            for (var i = 0; i < parts.length; i++)
              TextSpan(text: parts[i], style: i.isEven ? null : TextStyle(fontWeight: FontWeight.w600, color: colours.elementAtOrNull(i ~/ 2))),
          ],
        ),
      ),
    );
  }
}

/// Two figures side by side over the double line. Each is (label, value, colour).
class LivroTwo extends StatelessWidget {
  const LivroTwo(this.left, this.right, {super.key, this.onLeft, this.onRight});
  final (String, String, Color?) left, right;
  final VoidCallback? onLeft, onRight;
  @override
  Widget build(BuildContext context) {
    Widget side((String, String, Color?) v, bool end, VoidCallback? onTap) => Expanded(
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(end ? 12 : 0, 12, end ? 0 : 12, 10),
              child: Column(crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
                TextFont(text: v.$1, fontSize: 14, maxLines: 2, textAlign: end ? TextAlign.end : TextAlign.start, textColor: getColor(context, "textLight")),
                SizedBox(height: 2),
                FittedBox(fit: BoxFit.scaleDown, child: TextFont(text: v.$2, fontSize: 23, fontWeight: FontWeight.bold, textColor: v.$3)),
              ]),
            ),
          ),
        );
    return Column(children: [
      Padding(
        padding: livroSide,
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [side(left, false, onLeft), Container(width: 1, color: getColor(context, "black")), side(right, true, onRight)]),
        ),
      ),
      LivroDouble(),
    ]);
  }
}

/// The one figure a page is about, and what it is under it.
class LivroBig extends StatelessWidget {
  const LivroBig(this.value, {super.key, this.sub, this.colour, this.onTap, this.onLongPress});
  final String value;
  final String? sub;
  final Color? colour;
  final VoidCallback? onTap, onLongPress;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, child: TextFont(text: value, fontSize: 42, letterSpacing: -1.5, fontWeight: FontWeight.bold, textColor: colour ?? Theme.of(context).colorScheme.primary)),
            if (sub != null) TextFont(text: sub!, fontSize: 15, maxLines: 4, textColor: getColor(context, "textLight")),
          ]),
        ),
      );
}

/// "Total ........ 45,00 €" over the double line.
class LivroTotal extends StatelessWidget {
  const LivroTotal(this.label, this.value, {super.key, this.colour, this.onTap, this.onLongPress});
  final String label, value;
  final Color? colour;
  final VoidCallback? onTap, onLongPress;
  @override
  Widget build(BuildContext context) => Column(children: [
        InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Container(
            margin: livroSide,
            constraints: const BoxConstraints(minHeight: 58),
            child: Row(children: [
              TextFont(text: label, fontSize: 17, fontWeight: FontWeight.bold),
              SizedBox(width: 12),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextFont(text: value, fontSize: 26, fontWeight: FontWeight.bold, textColor: colour ?? Theme.of(context).colorScheme.primary),
                ),
              ),
            ]),
          ),
        ),
        LivroDouble(),
      ]);
}

/// Squares to pick from, the chosen ones in ink.
class LivroTags extends StatelessWidget {
  const LivroTags(this.names, {super.key, required this.selected, required this.onTap, this.onLongPress, this.top = 14, this.bottom = 4});
  final void Function(int)? onLongPress;
  final List<String> names;
  final Set<int> selected;
  final void Function(int) onTap;
  final double top, bottom;
  @override
  Widget build(BuildContext context) {
    final ink = getColor(context, "black"), paper = Theme.of(context).colorScheme.background;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, top, 16, bottom),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (var i = 0; i < names.length; i++)
            Semantics(
              button: true,
              selected: selected.contains(i),
              child: Material(
                color: selected.contains(i) ? ink : Colors.transparent,
                shape: Border.all(color: ink),
                child: InkWell(
                  onTap: () => onTap(i),
                  onLongPress: onLongPress == null ? null : () => onLongPress!(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: TextFont(text: names[i], fontSize: 15, maxLines: 1, fontWeight: selected.contains(i) ? FontWeight.bold : FontWeight.normal, textColor: selected.contains(i) ? paper : ink),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// A name and its figure over a bar.
class LivroBarRow extends StatelessWidget {
  const LivroBarRow({super.key, required this.title, required this.value, required this.part, this.sub, this.colour, this.valueColour, this.height = 7, this.onTap, this.onLongPress, this.before, this.end});
  final String title, value;
  final double part, height;
  final String? sub;
  final Color? colour, valueColour;
  final VoidCallback? onTap, onLongPress;
  final Widget? before, end;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          margin: livroSide,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "dividerColor")))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (before != null) ...[before!, SizedBox(width: 10)],
              Expanded(child: TextFont(text: title, fontSize: 16, maxLines: 2)),
              SizedBox(width: 12),
              TextFont(text: value, fontSize: 15, textColor: valueColour),
              if (end != null) end!,
            ]),
            SizedBox(height: 6),
            LivroBar(part: part, height: height, colour: colour),
            if (sub != null) Padding(padding: const EdgeInsets.only(top: 5), child: TextFont(text: sub!, fontSize: 13, maxLines: 3, textColor: getColor(context, "textLight"))),
          ]),
        ),
      );
}

/// A square button, filled or only outlined.
class LivroButton extends StatelessWidget {
  const LivroButton(this.text, {super.key, required this.onTap, this.filled = true});
  final String text;
  final bool filled;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, off = onTap == null, muted = getColor(context, "textLight");
    return Material(
      color: filled && !off ? c.primary : Colors.transparent,
      shape: Border.all(color: off ? muted.withOpacity(0.4) : c.primary),
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
          child: Center(widthFactor: 1, heightFactor: 1, child: TextFont(text: text, fontSize: 15, maxLines: 2, textAlign: TextAlign.center, fontWeight: FontWeight.bold, textColor: off ? muted : filled ? c.onPrimary : c.primary)),
        ),
      ),
    );
  }
}

class LivroButtons extends StatelessWidget {
  const LivroButtons(this.children, {super.key, this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 12)});
  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Padding(padding: padding, child: SizedBox(width: double.infinity, child: Wrap(spacing: 8, runSpacing: 8, children: children)));
}

/// A square with someone's emoji or first letter.
class LivroFace extends StatelessWidget {
  const LivroFace(this.name, {super.key, this.emoji, required this.colour, this.size = 38});
  final String name;
  final String? emoji;
  final Color? colour;
  final double size;
  @override
  Widget build(BuildContext context) {
    final bg = colour ?? Theme.of(context).colorScheme.primary;
    final sign = emoji?.isNotEmpty == true ? emoji! : name.isEmpty ? "?" : name.characters.first.toUpperCase();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        color: bg,
        alignment: Alignment.center,
        child: TextFont(text: sign, fontSize: size * 0.42, fontWeight: FontWeight.bold, textColor: inkOn(bg)),
      ),
    );
  }
}

/// A square that is full when chosen.
class LivroTick extends StatelessWidget {
  const LivroTick(this.on, {super.key, this.size = 22, this.colour, this.offColour, this.icon});
  final bool on;
  final IconData? icon;
  final double size;
  final Color? colour, offColour;
  @override
  Widget build(BuildContext context) {
    final c = colour ?? Theme.of(context).colorScheme.primary;
    return Container(width: size, height: size, decoration: BoxDecoration(color: on ? c : null, border: Border.all(width: 2, color: on ? c : offColour ?? colour ?? getColor(context, "textLight"))), child: icon == null ? null : Icon(icon, size: size - 6, color: on ? getColor(context, "white") : c));
  }
}

/// The square on/off switch.
class LivroSwitch extends StatelessWidget {
  const LivroSwitch({super.key, required this.value, required this.onTap});
  final bool value;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = value ? Theme.of(context).colorScheme.primary : getColor(context, "textLight");
    return Semantics(
      toggled: value,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
          child: Container(
            width: 44,
            height: 24,
            decoration: BoxDecoration(border: Border.all(width: 2, color: c)),
            child: AnimatedAlign(
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 150),
              alignment: value ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
              child: SizedBox(width: 18, height: 20, child: ColoredBox(color: c)),
            ),
          ),
        ),
      ),
    );
  }
}

/// A numbered step; a green one is done.
class LivroStep extends StatelessWidget {
  const LivroStep(this.number, this.title, {super.key, this.sub, this.done = false, this.children = const []});
  final String number, title;
  final String? sub;
  final bool done;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
        margin: livroSide,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "black")))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 34, child: TextFont(text: number, fontSize: 28, fontWeight: FontWeight.bold, textColor: done ? getColor(context, "incomeAmount") : Theme.of(context).colorScheme.primary)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextFont(text: title, fontSize: 16, maxLines: 20, fontWeight: sub == null ? FontWeight.normal : FontWeight.bold),
              if (sub != null) TextFont(text: sub!, fontSize: 14, maxLines: 20, textColor: getColor(context, "textLight")),
              ...children,
            ]),
          ),
        ]),
      );
}

/// "‹  Dezembro 2026  ›". [end] sits after it (a year, a filter).
class LivroMonth extends StatelessWidget {
  const LivroMonth(this.name, {super.key, required this.onBack, required this.onNext, this.onTap});
  final String name;
  final VoidCallback? onBack, onNext, onTap;
  @override
  Widget build(BuildContext context) => Container(
        margin: livroSide,
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "black")))),
        child: Row(children: [
          IconButton(tooltip: MaterialLocalizations.of(context).previousPageTooltip, icon: Icon(Icons.chevron_left_rounded), onPressed: onBack),
          Expanded(child: InkWell(onTap: onTap, child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: TextFont(text: name, fontSize: 17, fontWeight: FontWeight.bold, textAlign: TextAlign.center, maxLines: 1)))),
          IconButton(tooltip: MaterialLocalizations.of(context).nextPageTooltip, icon: Icon(Icons.chevron_right_rounded), onPressed: onNext),
        ]),
      );
}

/// How much of the way to [target] is drawn: all of it when it is near, else only the start, so the line isn't squashed in a corner.
double targetShown(List<(double, double)> points, (double, double) target) {
  final xs = points.map((p) => p.$1), ys = points.map((p) => p.$2), last = points.last;
  double part(double size, double gap) => size <= 0 || gap.abs() <= 0 ? 1 : (size * 0.35 / gap.abs()).clamp(0.0, 1.0).toDouble();
  return math.min(part(xs.reduce(math.max) - xs.reduce(math.min), target.$1 - last.$1), part(ys.reduce(math.max) - ys.reduce(math.min), target.$2 - last.$2));
}

/// A line over time. [points] are (x, y); a dashed line goes from the last of them to [target].
class LivroLine extends StatelessWidget {
  const LivroLine({super.key, required this.points, this.target, this.labels = const [], this.height = 150, this.semantics});
  final List<(double, double)> points;
  final (double, double)? target;
  final List<String> labels;
  final double height;
  final String? semantics;
  @override
  Widget build(BuildContext context) => Semantics(
        label: semantics,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(children: [
            SizedBox(height: height, width: double.infinity, child: CustomPaint(painter: _LinePainter(points, target, Theme.of(context).colorScheme.primary, getColor(context, "textLight")))),
            SizedBox(height: 5),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (final (i, l) in labels.indexed) TextFont(text: i > 0 && i == labels.length - 1 && target != null && points.isNotEmpty && targetShown(points, target!) < 1 ? "→ $l" : l, fontSize: 12, textColor: getColor(context, "textLight"))]),
          ]),
        ),
      );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.points, this.target, this.colour, this.muted);
  final List<(double, double)> points;
  final (double, double)? target;
  final Color colour, muted;
  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final part = target == null ? 1.0 : targetShown(points, target!), last = points.last;
    final target_ = target == null ? null : (last.$1 + (target!.$1 - last.$1) * part, last.$2 + (target!.$2 - last.$2) * part);
    final every = [...points, if (target_ != null) target_];
    var x0 = every.first.$1, x1 = x0, y0 = every.first.$2, y1 = y0;
    for (final (x, y) in every) {
      if (x < x0) x0 = x;
      if (x > x1) x1 = x;
      if (y < y0) y0 = y;
      if (y > y1) y1 = y;
    }
    if (x1 == x0) x1 = x0 + 1;
    if (y1 == y0) y1 = y0 + 1;
    Offset at((double, double) p) => Offset((p.$1 - x0) / (x1 - x0) * size.width, size.height - 2 - (p.$2 - y0) / (y1 - y0) * (size.height - 6));
    final zero = at((x0, 0.0.clamp(y0, y1).toDouble())).dy;
    final line = Path()..moveTo(at(points.first).dx, at(points.first).dy);
    for (final p in points.skip(1)) line.lineTo(at(p).dx, at(p).dy);
    canvas.drawPath(
        Path.from(line)
          ..lineTo(at(points.last).dx, zero)
          ..lineTo(at(points.first).dx, zero)
          ..close(),
        Paint()..color = colour.withOpacity(0.16));
    canvas.drawLine(Offset(0, zero), Offset(size.width, zero), Paint()..color = muted);
    canvas.drawPath(line, Paint()..color = colour..style = PaintingStyle.stroke..strokeWidth = 3);
    canvas.drawRect(Rect.fromCenter(center: at(points.last), width: 9, height: 9), Paint()..color = colour);
    if (target_ == null) return;
    final from = at(points.last), to = at(target_), length = (to - from).distance;
    for (var d = 0.0; d < length; d += 10) canvas.drawLine(Offset.lerp(from, to, d / length)!, Offset.lerp(from, to, ((d + 5) / length).clamp(0, 1).toDouble())!, Paint()..color = muted..strokeWidth = 2);
    if (part == 1) canvas.drawRect(Rect.fromCenter(center: to, width: 9, height: 9), Paint()..color = muted..style = PaintingStyle.stroke..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.points != points || old.target != target || old.colour != colour;
}

/// What moved this month in one category or subcategory, in the main currency, and how many movements.
class WatchCategoryMonth extends StatefulWidget {
  const WatchCategoryMonth({super.key, required this.categoryPk, required this.builder});
  final String categoryPk;
  final Widget Function(BuildContext, double total, int count) builder;
  @override
  State<WatchCategoryMonth> createState() => _WatchCategoryMonthState();
}

class _WatchCategoryMonthState extends State<WatchCategoryMonth> {
  late final Stream<List<Transaction>> month = () {
    final now = DateTime.now();
    return (database.select(database.transactions)
          ..where((t) =>
              (t.categoryFk.equals(widget.categoryPk) | t.subCategoryFk.equals(widget.categoryPk)) &
              t.paid.equals(true) &
              t.dateCreated.isBetweenValues(DateTime(now.year, now.month), DateTime(now.year, now.month + 1).subtract(Duration(milliseconds: 1)))))
        .watch();
  }();
  @override
  Widget build(BuildContext context) {
    final all = Provider.of<AllWallets>(context);
    return StreamBuilder<List<Transaction>>(
      stream: month,
      builder: (context, s) => widget.builder(
        context,
        (s.data ?? []).fold(0.0, (double x, t) => x + t.amount * amountRatioToPrimaryCurrency(all, all.indexedByPk[t.walletFk]?.currency)),
        s.data?.length ?? 0,
      ),
    );
  }
}

/// A ruled row that takes what a ListTile takes, for the lists that already build their own title and signs.
class LivroListTile extends StatelessWidget {
  const LivroListTile({super.key, this.leading, this.title, this.subtitle, this.trailing, this.onTap, this.onLongPress});
  final Widget? leading, title, subtitle, trailing;
  final VoidCallback? onTap, onLongPress;

  /// Plain texts get the ledger's letters (and its figures); anything else stays as it was built.
  Widget? _text(BuildContext context, Widget? w, double size, {Color? colour}) => w is Text && w.data != null
      ? TextFont(text: w.data!, fontSize: size, maxLines: w.maxLines ?? 6, textColor: w.style?.color ?? colour, textAlign: w.textAlign ?? TextAlign.start)
      : w;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          margin: livroSide,
          padding: const EdgeInsets.symmetric(vertical: 9),
          constraints: const BoxConstraints(minHeight: 50),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "dividerColor")))),
          child: Row(children: [
            if (leading != null) ...[IconTheme.merge(data: IconThemeData(size: 22, color: getColor(context, "textLight")), child: leading!), SizedBox(width: 13)],
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (title != null) _text(context, title, 16)!,
                if (subtitle case final s? when !(s is Text && s.data == "")) _text(context, subtitle, 13, colour: getColor(context, "textLight"))!,
              ]),
            ),
            if (trailing != null) ...[SizedBox(width: 12), _text(context, trailing, 15)!],
          ]),
        ),
      );
}

/// "Pagar mais por mês ▬▬■▬▬ 50 €": a square on a rule. A tap on the figure lets it be typed.
class LivroSlider extends StatelessWidget {
  const LivroSlider({super.key, required this.label, required this.text, required this.value, required this.max, required this.step, required this.onChanged, this.onEnd, this.onTap});
  final String label, text;
  final double value, max, step;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onEnd;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Row(children: [
              Expanded(child: TextFont(text: label, fontSize: 16, maxLines: 2)),
              TextFont(text: text, fontSize: 19, textColor: Theme.of(context).colorScheme.primary),
            ]),
          ),
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(trackHeight: 6, trackShape: RectangularSliderTrackShape(), thumbShape: _SquareThumb(), tickMarkShape: SliderTickMarkShape.noTickMark),
          child: Slider(semanticFormatterCallback: (_) => text, value: value.clamp(0, max).toDouble(), max: max, divisions: (max / step).round().clamp(1, 1000).toInt(), onChanged: onChanged, onChangeEnd: onEnd),
        ),
      ]);
}

class _SquareThumb extends SliderComponentShape {
  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size.square(22);
  @override
  void paint(PaintingContext context, Offset center,
          {required Animation<double> activationAnimation,
          required Animation<double> enableAnimation,
          required bool isDiscrete,
          required TextPainter labelPainter,
          required RenderBox parentBox,
          required SliderThemeData sliderTheme,
          required TextDirection textDirection,
          required double value,
          required double textScaleFactor,
          required Size sizeWithOverflow}) =>
      context.canvas.drawRect(Rect.fromCenter(center: center, width: 22, height: 22), Paint()..color = sliderTheme.thumbColor ?? Colors.white);
}

/// One piece of news: a small label, a sentence, and what goes with it, closed by a rule.
class LivroNews extends StatelessWidget {
  const LivroNews(this.label, this.text, {super.key, this.colours = const [], this.children = const []});
  final String label;
  final String? text;
  final List<Color?> colours;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 0), child: TextFont(text: label, fontSize: 14, maxLines: 2, textColor: getColor(context, "textLight"))),
        if (text != null) LivroSay(text!, colours: colours, padding: const EdgeInsets.fromLTRB(16, 4, 16, 4)),
        ...children,
        SizedBox(height: 14),
        Padding(padding: livroSide, child: LivroRule()),
      ]);
}
