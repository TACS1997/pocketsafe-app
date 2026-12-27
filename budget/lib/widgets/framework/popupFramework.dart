import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:flutter/material.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/colors.dart';

class PopupFramework extends StatelessWidget {
  PopupFramework({
    Key? key,
    required this.child,
    this.title,
    this.subtitle,
    this.customSubtitleWidget,
    this.hasPadding = true,
    this.underTitleSpace = true,
    this.aboveTitleSpace = true,
    this.bottomSafeAreaExtraPadding = true,
    this.showCloseButton = false,
    this.icon,
    this.outsideExtraWidget,
  }) : super(key: key);
  final Widget child;
  final String? title;
  final String? subtitle;
  final Widget? customSubtitleWidget;
  final bool hasPadding;
  final bool underTitleSpace;
  final bool aboveTitleSpace;
  final bool bottomSafeAreaExtraPadding;
  final bool showCloseButton;
  final Widget? icon;
  final Widget? outsideExtraWidget;
  @override
  Widget build(BuildContext context) {
    final header = title != null || subtitle != null || customSubtitleWidget != null || icon != null || outsideExtraWidget != null || showCloseButton || getIsFullScreen(context);
    return Container(
      color: getPopupBackgroundColor(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (header)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 18),
              padding: const EdgeInsets.only(top: 8, bottom: 6),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "black")))),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    if (title != null) TextFont(text: title!.capitalizeFirst, fontSize: title!.length > 24 ? 19 : 22, fontWeight: FontWeight.bold, maxLines: 5),
                    if (subtitle != null || customSubtitleWidget != null)
                      customSubtitleWidget ?? TextFont(text: subtitle!, fontSize: 14, maxLines: 5, textColor: getColor(context, "textLight")),
                  ]),
                ),
                if (icon != null) icon!,
                if (outsideExtraWidget != null) outsideExtraWidget!,
                LivroClose(),
              ]),
            ),
          if (title != null || underTitleSpace == true) SizedBox(height: 13),
          Padding(
            padding: hasPadding ? EdgeInsetsDirectional.symmetric(horizontal: 18) : EdgeInsetsDirectional.zero,
            child: child,
          ),
          if (bottomSafeAreaExtraPadding == true)
            SizedBox(height: (MediaQuery.paddingOf(context).bottom - 10).clamp(10, double.infinity).toDouble()),
          SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// The cross of a drawer, at the end of its title.
class LivroClose extends StatelessWidget {
  const LivroClose({super.key});
  @override
  Widget build(BuildContext context) => Transform.translate(
        offset: Offset(12, 0).withDirectionality(context),
        child: IconButton(
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          iconSize: 25,
          icon: Icon(appStateSettings["outlinedIcons"] ? Icons.close_outlined : Icons.close_rounded),
          onPressed: () => popRoute(context),
        ),
      );
}

class OutsideExtraWidgetIconButton extends StatelessWidget {
  const OutsideExtraWidgetIconButton({
    required this.iconData,
    this.customIconWidget,
    required this.onPressed,
    super.key,
  });
  final IconData? iconData;
  final Widget? customIconWidget;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      iconSize: 25,
      padding: EdgeInsetsDirectional.all(
          10),
      icon: customIconWidget ?? Icon(iconData),
      onPressed: onPressed,
    );
  }
}
