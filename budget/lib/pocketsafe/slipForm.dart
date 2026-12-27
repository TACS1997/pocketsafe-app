// What the budget, goal, account and category forms share: they are slips, like a new entry (see slip.dart).
import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/pocketsafe/slip.dart';
import 'package:budget/widgets/categoryIcon.dart';
import 'package:budget/widgets/openBottomSheet.dart' show getIsFullScreen;
import 'package:budget/widgets/selectAmount.dart';
import 'package:budget/widgets/selectColor.dart';
import 'package:budget/widgets/textInput.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// The keypad and the "More" line of a form: opening one closes the other.
mixin SlipForm<T extends StatefulWidget> on State<T> {
  bool slipPad = false, slipMore = false;
  int slipPadRound = 0; // a new keypad when the amount changes by other means than its keys

  void showSlipPad() {
    minimizeKeyboard(context);
    setState(() => slipPad = true);
  }

  void hideSlipPad() {
    minimizeKeyboard(context);
    setState(() => slipPad = false);
  }

  Widget slipMoreLine(String about) => SlipLine(
        label: "more".tr(),
        value: about,
        empty: true,
        end: SlipArrow(slipMore),
        onTap: () {
          minimizeKeyboard(context);
          setState(() {
            slipMore = !slipMore;
            slipPad = false;
          });
        },
      );
}

/// ">" that turns down when what's below is open.
class SlipArrow extends StatelessWidget {
  const SlipArrow(this.open, {super.key});
  final bool open;
  @override
  Widget build(BuildContext context) => AnimatedRotation(
        turns: open ? 0.25 : 0,
        duration: Duration(milliseconds: 200),
        child: Icon(Icons.chevron_right_rounded, size: 22, color: getColor(context, "textLight")),
      );
}

/// The big amount over a double rule.
class SlipAmount extends StatelessWidget {
  const SlipAmount(this.text, {super.key, this.label, required this.onTap});
  final String text;
  final String? label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: livroSide,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(height: 14),
              if (label != null) TextFont(text: label!, fontSize: 14, textAlign: TextAlign.end, textColor: getColor(context, "textLight")),
              TextFont(
                text: text,
                fontSize: 48,
                fontWeight: FontWeight.w600,
                letterSpacing: -2,
                textAlign: TextAlign.end,
                maxLines: 1,
                autoSizeText: true,
                textColor: Theme.of(context).colorScheme.primary,
              ),
              SizedBox(height: 6),
              LivroRule(height: 1, ink: true),
              SizedBox(height: 2),
              LivroRule(height: 1, ink: true),
            ]),
          ),
        ),
      );
}

/// The name, typed right on its line.
class SlipName extends StatelessWidget {
  const SlipName({super.key, this.focusNode, this.initialValue, this.controller, required this.onChanged, this.end});
  final FocusNode? focusNode;
  final String? initialValue;
  final TextEditingController? controller;
  final ValueChanged<String> onChanged;
  final Widget? end;
  @override
  Widget build(BuildContext context) => SlipLine(
        label: "name".tr(),
        end: end,
        field: TextInput(
          autoFocus: kIsWeb && getIsFullScreen(context),
          focusNode: focusNode,
          initialValue: initialValue,
          controller: controller,
          onChanged: onChanged,
          labelText: "name-placeholder".tr(),
          padding: EdgeInsetsDirectional.zero,
          backgroundColor: Colors.transparent,
          fontSize: 16,
          topContentPadding: 11,
        ),
      );
}

/// The icon and its colour; a tap picks another.
class SlipIcon extends StatelessWidget {
  const SlipIcon({super.key, required this.image, required this.emoji, required this.colour, required this.onTap, this.size = 34});
  final String? image, emoji;
  final Color? colour;
  final VoidCallback onTap;
  final double size;
  @override
  Widget build(BuildContext context) => Tooltip(
        message: "select-icon".tr(),
        child: CategoryIcon(
          key: ValueKey("$image$emoji$colour"),
          categoryPk: "-1",
          category: TransactionCategory(
            categoryPk: "-1",
            name: "",
            dateCreated: DateTime(2000),
            dateTimeModified: null,
            order: 0,
            income: false,
            iconName: image,
            colour: toHexString(colour),
            emojiIconName: emoji,
          ),
          size: size - 8,
          sizePadding: 14,
          margin: EdgeInsetsDirectional.zero,
          canEditByLongPress: false,
          onTap: onTap,
        ),
      );
}

/// The colour, as small squares on its line.
class SlipColour extends StatelessWidget {
  const SlipColour({super.key, required this.selected, required this.onChanged, this.previewBuilder});
  final Color? selected;
  final Function(Color?) onChanged;
  final Widget Function(Color)? previewBuilder;
  @override
  Widget build(BuildContext context) => SlipLine(
        label: "ps-colour".tr(),
        field: SizedBox(
          height: 48,
          child: SelectColor(horizontalList: true, size: 34, selectedColor: selected, setSelectedColor: onChanged, previewBuilder: previewBuilder),
        ),
      );
}

/// The keypad over the Save button.
class SlipBottom extends StatefulWidget {
  const SlipBottom({super.key, required this.pad, required this.round, required this.amount, this.walletPk, this.currencyKey, this.decimals, required this.onAmount, required this.save});
  final bool pad;
  final int round;
  final double amount;
  final String? walletPk, currencyKey;
  final int? decimals;
  final Function(double, String) onAmount;
  final Widget save;
  @override
  State<SlipBottom> createState() => _SlipBottomState();
}

class _SlipBottomState extends State<SlipBottom> with WidgetsBindingObserver {
  bool keyboard = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    final up = getKeyboardHeight(context) > 0;
    if (up != keyboard) setState(() => keyboard = up);
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        // the phone's keyboard and the keypad never at the same time
        if (widget.pad && !keyboard)
          Container(
            color: Theme.of(context).colorScheme.background,
            constraints: const BoxConstraints(maxWidth: 560),
            child: SelectAmount(
              key: ValueKey(widget.round),
              takeFocus: false,
              showEnteredNumber: false,
              hideNextButton: true,
              selectedWalletPk: widget.walletPk,
              walletPkForCurrency: widget.walletPk,
              currencyKey: widget.currencyKey,
              decimals: widget.decimals,
              amountPassed: widget.amount.toString(),
              setSelectedAmount: widget.onAmount,
            ),
          ),
        widget.save,
      ]);
}
