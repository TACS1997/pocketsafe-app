import 'package:budget/pocketsafe/tips.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/main.dart' show pageNavigationFrameworkKey;
import 'package:budget/widgets/navigationFramework.dart' show navigatorKey;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

/// What is open on top of the bottom-bar pages, in order (popups included).
class OpenRoutes extends NavigatorObserver {
  final List<Route> routes = [];

  @override
  void didPush(Route route, Route? previousRoute) {
    if (previousRoute == null) routes.clear(); // the app was rebuilt from scratch
    routes.add(route);
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    routes.remove(route);
    if (routes.length == 1) maybeShowTip();
  }

  @override
  void didRemove(Route route, Route? previousRoute) => routes.remove(route);
}

final OpenRoutes openRoutes = OpenRoutes();

/// Whether this page is more than one step from Home (a page opened from another tab is two steps away).
bool farFromHome(BuildContext context) {
  final int depth = openRoutes.routes.where((r) => r is ModalRoute && r.opaque).toList().indexOf(ModalRoute.of(context) ?? _none);
  return depth > 1 || (depth == 1 && (pageNavigationFrameworkKey.currentState?.currentPage ?? 0) != 0);
}

final Route _none = PageRouteBuilder(pageBuilder: (_, __, ___) => SizedBox.shrink());

/// Closes every open page the way the back button does, so a page with unsaved changes still asks first
/// (cancelling there stays on it), then shows Home.
Future goHome() async {
  while (navigatorKey.currentState?.canPop() == true) {
    final Route page = openRoutes.routes.last;
    await navigatorKey.currentState!.maybePop();
    // edit pages work out what changed before they close or ask
    for (int i = 0; i < 40 && page.isActive && openRoutes.routes.last == page; i++) await Future.delayed(Duration(milliseconds: 25));
    if (page.isActive && openRoutes.routes.last != page) {
      await openRoutes.routes.last.popped;
      await Future.delayed(Duration.zero);
    }
    if (page.isActive) return;
  }
  pageNavigationFrameworkKey.currentState?.changePage(0);
}

class HomeButton extends StatelessWidget {
  const HomeButton({this.color, super.key});
  final Color? color;
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: "home".tr(),
        onPressed: goHome,
        icon: Icon(appStateSettings["outlinedIcons"] == true ? Icons.home_outlined : Icons.home_rounded, color: color),
      );
}
