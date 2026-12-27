// PocketSafe: the blocks of "Edit Home": each one is a small drawing of the part of Home it stands for.
import 'dart:math' as math;
import 'package:budget/colors.dart';
import 'package:budget/pocketsafe/cardColours.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class HomeBlock extends StatelessWidget {
  const HomeBlock({super.key, required this.section, required this.name, required this.on, required this.onSwitch, this.onOptions, this.colour = true, this.grip, this.dim = false});
  final String section, name;
  final bool on, colour, dim;
  final VoidCallback onSwitch;
  final VoidCallback? onOptions;
  final Widget? grip;
  static const _tall = {"budgets": 46.0, "transactionsList": 58.0, "pieChart": 58.0, "spendingGraph": 46.0, "netWorth": 40.0, "heatMap": 46.0, "walletsList": 40.0, "objectives": 34.0, "insights": 34.0};

  @override
  Widget build(BuildContext context) {
    final ink = getColor(context, "black"), quiet = getColor(context, "textLight");
    return AnimatedOpacity(
      duration: Duration(milliseconds: 150),
      opacity: dim ? 0.5 : 1,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 7),
        child: Material(
          color: on ? (colour ? psCardBg(context, key: "home:$section") : getColor(context, "lightDarkAccent")) : Colors.transparent,
          shape: Border.all(color: getColor(context, "dividerColor")),
          child: InkWell(
            onTap: onOptions ?? onSwitch,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 4, 4, 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: TextFont(text: name, fontSize: 16, maxLines: 3, textColor: on ? ink : quiet)),
                  if (onOptions != null) IconButton(tooltip: "settings".tr(), icon: Icon(Icons.tune_rounded, size: 20, color: quiet), onPressed: onOptions),
                  if (colour)
                    StatefulBuilder(
                      builder: (context, setRow) => IconButton(
                        tooltip: "ps-card-colour".tr(),
                        icon: psCardColour("home:$section") == null
                            ? Icon(Icons.format_color_fill_rounded, size: 20, color: quiet)
                            : Container(width: 18, height: 18, decoration: BoxDecoration(color: psCardColour("home:$section"), border: Border.all(color: ink))),
                        onPressed: () async {
                          await pickHomeCardColour(context, section);
                          setRow(() {});
                        },
                      ),
                    ),
                  Semantics(label: name, child: LivroSwitch(value: on, onTap: onSwitch)),
                  if (grip != null) grip! else SizedBox(width: 9),
                ]),
                if (on)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 2, 9, 9),
                    child: ExcludeSemantics(
                      child: SizedBox(height: _tall[section] ?? 26, child: CustomPaint(painter: _Sketch(section, quiet, Theme.of(context).colorScheme.primary))),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Sketch extends CustomPainter {
  _Sketch(this.section, this.quiet, this.accent);
  final String section;
  final Color quiet, accent;

  @override
  void paint(Canvas canvas, Size s) {
    final soft = Paint()..color = quiet.withOpacity(0.35), strong = Paint()..color = accent.withOpacity(0.85);
    void bar(double x, double y, double w, double h, [Paint? p]) => canvas.drawRect(Rect.fromLTWH(x, y, w, h), p ?? soft);

    /// Name on the left, amount on the right.
    void rows(int n) {
      final step = s.height / n;
      for (var i = 0; i < n; i++) {
        bar(0, i * step + step / 2 - 3, s.width * [0.42, 0.3, 0.5, 0.36][i % 4], 6);
        bar(s.width * 0.82, i * step + step / 2 - 3, s.width * 0.18, 6);
      }
    }

    void line() {
      const ys = [0.8, 0.55, 0.65, 0.3, 0.45, 0.1];
      final path = Path()..moveTo(0, s.height * ys.first);
      for (var i = 1; i < ys.length; i++) path.lineTo(s.width * i / (ys.length - 1), s.height * ys[i]);
      canvas.drawPath(path, Paint()
        ..color = strong.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5);
    }

    void halves() {
      bar(0, 2, s.width * 0.2, 5);
      bar(0, 12, s.width * 0.34, 10, strong);
      bar(s.width / 2, 0, 1, s.height);
      bar(s.width * 0.8, 2, s.width * 0.2, 5);
      bar(s.width * 0.66, 12, s.width * 0.34, 10);
    }

    switch (section) {
      case "budgets" || "objectives" || "objectiveLoans":
        final n = section == "budgets" ? 2 : 1, step = s.height / n;
        for (var i = 0; i < n; i++) {
          bar(0, i * step + 1, s.width * 0.3, 5);
          bar(0, i * step + 11, s.width, 7);
          bar(0, i * step + 11, s.width * (i == 0 ? 0.62 : 0.38), 7, strong);
        }
      case "walletsList":
        rows(3);
      case "transactionsList":
        rows(4);
      case "spendingGraph" || "netWorth":
        line();
      case "pieChart":
        final c = Offset(s.height / 2, s.height / 2), r = s.height / 2 - 6;
        Paint ring(Color x) => Paint()
          ..color = x
          ..style = PaintingStyle.stroke
          ..strokeWidth = 11;
        canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, 3.4, false, ring(strong.color));
        canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2 + 3.5, 2.65, false, ring(soft.color));
        for (var i = 0; i < 3; i++) bar(s.height + 20, 10.0 + i * 17, s.width * [0.4, 0.3, 0.22][i], 6);
      case "heatMap":
        final d = (s.height - 8) / 5;
        for (var x = 0; x * (d + 2) + d <= s.width; x++)
          for (var y = 0; y < 5; y++) bar(x * (d + 2), y * (d + 2), d, d, (x * 7 + y * 3) % 5 == 0 ? strong : soft);
      case "wallets":
        for (var i = 0; i < 3; i++) bar(i * (s.width / 3 + 2), 0, s.width / 3 - 4, s.height, i == 0 ? strong : soft);
      case "banner":
        bar(0, 6, s.width * 0.45, 12, strong);
      case "insights":
        bar(0, 3, s.width * 0.25, 5);
        bar(0, 14, s.width * 0.8, 6);
        bar(0, 25, s.width * 0.55, 6);
      default:
        halves();
    }
  }

  @override
  bool shouldRepaint(_Sketch old) => old.section != section || old.accent != accent || old.quiet != quiet;
}
