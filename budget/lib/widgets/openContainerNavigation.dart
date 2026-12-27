import 'package:budget/functions.dart';
import 'package:flutter/material.dart';

class OpenContainerNavigation extends StatelessWidget {
  OpenContainerNavigation({
    Key? key,
    required this.openPage,
    required this.button,
    this.closedColor,
    this.borderRadius = 250,
    this.customBorderRadius,
    this.onClosed,
    this.onOpen,
  }) : super(key: key);

  final Widget openPage;
  final Widget Function(VoidCallback openContainer) button;
  final Color? closedColor;
  final double borderRadius;
  final BorderRadiusGeometry? customBorderRadius;
  final VoidCallback? onClosed;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    // PocketSafe: always the light transition. The one that grew the button into the page built every page three
    // times to open it and once more to close it, which dropped frames on each of them.
    final Widget child = button(() async {
      if (onOpen != null) onOpen!();
      await pushRoute(context, openPage);
      if (onClosed != null) onClosed!();
    });
    return ClipRRect(
      borderRadius: customBorderRadius ?? BorderRadiusDirectional.circular(0),
      child: Container(
        color: closedColor ?? Colors.transparent,
        child: child,
      ),
    );
  }
}
