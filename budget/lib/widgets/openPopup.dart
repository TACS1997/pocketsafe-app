import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/framework/popupFramework.dart' show LivroClose;
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textInput.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:budget/colors.dart';
import 'package:budget/widgets/textWidgets.dart';

Future<T?> openPopup<T extends Object?>(
  BuildContext? contextPassed, {
  IconData? icon,
  double? iconScale,
  String? title,
  String? subtitle,
  String? description,
  Widget? descriptionWidget,
  Widget? beforeDescriptionWidget,
  String? onSubmitLabel,
  String? onCancelLabel,
  String? onExtraLabel,
  String? onExtraLabel2,
  VoidCallback? onSubmit,
  VoidCallback? onCancel,
  Function(BuildContext context)? onCancelWithBoxContext,
  VoidCallback? onExtra,
  VoidCallback? onExtra2,
  bool barrierDismissible = true,
}) {
  if ((contextPassed ?? navigatorKey.currentContext) == null)
    return Future.error("No context");
  BuildContext context = contextPassed ?? navigatorKey.currentContext!;

  minimizeKeyboard(context);
  return showGeneralDialog(
    context: context,
    useRootNavigator: false,
    barrierDismissible: barrierDismissible,
    barrierColor: Colors.black.withOpacity(0.4),
    barrierLabel: '',
    transitionBuilder: (_, anim, __, child) => SlideTransition(
      position: Tween(begin: Offset(0, 0.12), end: Offset.zero).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
      child: FadeTransition(opacity: anim, child: child),
    ),
    transitionDuration: Duration(milliseconds: 200),
    pageBuilder: (_, __, ___) {
      final scheme = Theme.of(context).colorScheme;
      Widget button(String label, VoidCallback onTap, {bool main = true}) => Button(
            expandedLayout: true,
            color: main ? scheme.primary : scheme.outlineVariant,
            textColor: main ? scheme.onPrimary : inkOn(scheme.outlineVariant),
            label: label,
            onTap: onTap,
          );
      return WillPopScope(
        //Stop back button
        onWillPop: () async => barrierDismissible,
        child: LivroDrawer(
          title: title,
          icon: icon,
          closable: barrierDismissible,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              if (subtitle != null)
                Padding(padding: const EdgeInsets.only(top: 14), child: TextFont(text: subtitle, fontSize: 18, fontWeight: FontWeight.bold, maxLines: 5)),
              if (beforeDescriptionWidget != null) Padding(padding: const EdgeInsets.only(top: 14), child: beforeDescriptionWidget),
              if (description != null) Padding(padding: const EdgeInsets.only(top: 14), child: TextFont(text: description, fontSize: 16, maxLines: 100)),
              if (descriptionWidget != null) Padding(padding: const EdgeInsets.only(top: 14), child: descriptionWidget),
              if (onSubmitLabel != null) Padding(padding: const EdgeInsets.only(top: 18), child: button(onSubmitLabel, onSubmit ?? () {})),
              if (onExtraLabel != null) Padding(padding: const EdgeInsets.only(top: 8), child: button(onExtraLabel, onExtra ?? () {})),
              if (onExtraLabel2 != null) Padding(padding: const EdgeInsets.only(top: 8), child: button(onExtraLabel2, onExtra2 ?? () {}, main: false)),
              if (onCancelLabel != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Builder(
                    builder: (boxContext) => button(onCancelLabel, () {
                      if (onCancel != null) onCancel();
                      if (onCancelWithBoxContext != null) onCancelWithBoxContext(boxContext);
                    }, main: false),
                  ),
                ),
            ]),
          ),
        ),
      );
    },
  );
}

/// A drawer at the bottom: thick rule, title with a cross, and what it asks.
class LivroDrawer extends StatelessWidget {
  const LivroDrawer({super.key, this.title, this.icon, this.closable = true, required this.child});
  final String? title;
  final IconData? icon;
  final bool closable;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final ink = getColor(context, "black"), screen = MediaQuery.of(context);
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: getWidthBottomSheet(context), maxHeight: screen.size.height - screen.padding.top - 20),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.only(bottom: screen.viewInsets.bottom > 0 ? screen.viewInsets.bottom : screen.padding.bottom),
          decoration: BoxDecoration(color: getPopupBackgroundColor(context), border: Border(top: BorderSide(color: ink, width: 3))),
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              if (title != null || icon != null)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 18),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  constraints: const BoxConstraints(minHeight: 60),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: ink))),
                  child: Row(children: [
                    if (icon != null) ...[Icon(icon, size: 25, color: Theme.of(context).colorScheme.primary), SizedBox(width: 12)],
                    Expanded(child: TextFont(text: title ?? "", fontSize: (title ?? "").length > 24 ? 19 : 22, fontWeight: FontWeight.bold, maxLines: 5)),
                    if (closable) LivroClose(),
                  ]),
                ),
              child,
            ]),
          ),
        ),
      ),
    );
  }
}

enum DeletePopupAction {
  Cancel,
  Delete,
  Extra,
}

enum RoutesToPopAfterDelete {
  None,
  One,
  All,
  PreventDelete,
}

Future<DeletePopupAction?> openDeletePopup(
  BuildContext context, {
  String? title,
  String? subtitle,
  String? description,
  String? extraLabel,
}) async {
  dynamic result = await openPopup(
    context,
    title: title,
    subtitle: subtitle,
    description: description,
    icon: appStateSettings["outlinedIcons"]
        ? Icons.delete_outlined
        : Icons.delete_rounded,
    onCancel: () {
      popRoute(context, DeletePopupAction.Cancel);
    },
    onCancelLabel: "cancel".tr(),
    onSubmit: () async {
      popRoute(context, DeletePopupAction.Delete);
    },
    onSubmitLabel: "delete".tr(),
    onExtraLabel2: extraLabel,
    onExtra2: () async {
      popRoute(context, DeletePopupAction.Extra);
    },
  );
  if (result is DeletePopupAction) return result;
  return null;
}

Future<T?> openPopupCustom<T extends Object?>(
  BuildContext context, {
  String? title,
  bool barrierDismissible = true,
  EdgeInsetsDirectional padding =
      const EdgeInsetsDirectional.symmetric(horizontal: 25, vertical: 20),
  BorderRadius? borderRadius,
  required Widget child,
}) {
  return showGeneralDialog(
    context: context,
    useRootNavigator: false,
    barrierDismissible: barrierDismissible,
    barrierColor: Colors.black.withOpacity(0.4),
    barrierLabel: '',
    transitionBuilder: (_, anim, __, child) => SlideTransition(
      position: Tween(begin: Offset(0, 0.12), end: Offset.zero).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
      child: FadeTransition(opacity: anim, child: child),
    ),
    transitionDuration: Duration(milliseconds: 200),
    pageBuilder: (_, __, ___) {
      return WillPopScope(
        //Stop back button
        onWillPop: () async => barrierDismissible,
        child: LivroDrawer(title: title, closable: barrierDismissible, child: Padding(padding: padding, child: child)),
      );
    },
  );
}

Future<T?> openLoadingPopup<T extends Object?>(BuildContext context) {
  return showGeneralDialog(
    context: context,
    useRootNavigator: false,
    barrierDismissible: false,
    barrierColor: Colors.black.withOpacity(0.4),
    barrierLabel: '',
    transitionBuilder: (_, anim, __, child) {
      Tween<double> tween;
      if (anim.status == AnimationStatus.reverse) {
        tween = Tween(begin: 0.9, end: 1);
      } else {
        tween = Tween(begin: 0.95, end: 1);
      }
      return ScaleTransition(
        scale: tween.animate(
            new CurvedAnimation(parent: anim, curve: Curves.easeInOutQuart)),
        child: FadeTransition(
          opacity: anim,
          child: child,
        ),
      );
    },
    transitionDuration: Duration(milliseconds: 200),
    pageBuilder: (_, __, ___) {
      return WillPopScope(
        //Stop back button
        onWillPop: () async => false,
        child: Center(
          child: Container(
            padding:
                EdgeInsetsDirectional.symmetric(horizontal: 20, vertical: 20),
            margin: EdgeInsetsDirectional.only(
              start: 20,
              end: 20,
              top: MediaQuery.paddingOf(context).top,
              bottom: MediaQuery.paddingOf(context).bottom,
            ),
            decoration: BoxDecoration(
              color: appStateSettings["materialYou"]
                  ? dynamicPastel(
                      context, Theme.of(context).colorScheme.secondaryContainer,
                      amount: 0.5)
                  : getColor(context, "lightDarkAccent"),
              borderRadius: BorderRadiusDirectional.circular(0),
            ),
            child: CircularProgressIndicator(),
          ),
        ),
      );
    },
  );
}

Future openLoadingPopupTryCatch(
  Future Function() function, {
  BuildContext? context,
  Function(dynamic error)? onError,
  Function(dynamic result)? onSuccess,
}) async {
  openLoadingPopup(context ?? navigatorKey.currentContext!);
  try {
    dynamic result = await function();
    popRoute(context ?? navigatorKey.currentContext!, result);
    if (onSuccess != null) onSuccess(result);
    return result;
  } catch (e) {
    print("Error caught: " + e.toString());
    popRoute(context ?? navigatorKey.currentContext!, null);
    if (onError != null)
      onError(e);
    else
      openSnackbar(
        SnackbarMessage(
          title: "an-error-occured".tr(),
          icon: appStateSettings["outlinedIcons"]
              ? Icons.warning_outlined
              : Icons.warning_rounded,
          description: e.toString(),
        ),
      );
  }
  return null;
}

void discardChangesPopup(context,
    {previousObject,
    currentObject,
    Function? onDiscard,
    bool forceShow = false}) async {
  print(previousObject);
  print(currentObject);

  if (forceShow == false &&
      previousObject == currentObject &&
      previousObject != null &&
      currentObject != null) {
    popRoute(context);
    return;
  }
  if (forceShow == false && previousObject == null) {
    popRoute(context);
    return;
  }

  previousObject = previousObject?.copyWith(dateTimeModified: Value(null));

  if (forceShow == false &&
      previousObject != null &&
      currentObject != null &&
      previousObject.toString() == currentObject.toString()) {
    print(previousObject.toString());
    print(currentObject.toString());

    popRoute(context);
  } else {
    await openPopup(
      context,
      title: "discard-changes".tr(),
      description: "discard-changes-description".tr(),
      icon: appStateSettings["outlinedIcons"]
          ? Icons.warning_outlined
          : Icons.warning_rounded,
      onSubmitLabel: "discard".tr(),
      onSubmit: () async {
        if (onDiscard != null) await onDiscard();
        popRoute(context);
        popRoute(context);
      },
      onCancelLabel: "cancel".tr(),
      onCancel: () {
        popRoute(context);
      },
    );
  }
}

class CodeBlock extends StatelessWidget {
  const CodeBlock({
    required this.text,
    this.textAlign,
    this.fontSize,
    this.highlight = false,
    super.key,
  });
  final String text;
  final TextAlign? textAlign;
  final double? fontSize;
  final bool highlight;
  @override
  Widget build(BuildContext context) {
    return Tappable(
      borderRadius: 5,
      color: highlight
          ? Theme.of(context).colorScheme.errorContainer
          : Theme.of(context).colorScheme.secondaryContainer,
      onLongPress: () => copyToClipboard(text),
      child: Padding(
        padding: EdgeInsetsDirectional.all(10),
        child: TextFont(
          text: "",
          textAlign: textAlign ?? TextAlign.center,
          fontSize: fontSize ?? 15,
          softWrap: true,
          textColor: highlight
              ? Theme.of(context).colorScheme.onErrorContainer
              : Theme.of(context).colorScheme.onSecondaryContainer,
          richTextSpan: [
            TextSpan(
              text: text,
              style: TextStyle(
                fontSize: fontSize ?? 15,
                fontFamily: "Inconsolata",
                // fontFamilyFallback: <String>["monospace", "Courier"],
                color: getColor(context, "black"),
              ),
            ),
          ],
          maxLines: 100,
        ),
      ),
    );
  }
}
