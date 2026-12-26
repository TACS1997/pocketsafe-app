// The home button: where it shows, and that it closes every page without skipping an "unsaved changes" question.
import 'package:budget/pocketsafe/goHome.dart';
import 'package:budget/widgets/navigationFramework.dart' show navigatorKey;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Route page(String name, {bool unsaved = false}) => PageRouteBuilder(
      pageBuilder: (context, _, __) => WillPopScope(
            onWillPop: () async {
              if (!unsaved) return true;
              // like discardChangesPopup: answers later, and closes the question and the page itself
              Future.delayed(Duration(milliseconds: 50), () => showDialog(
                  context: context,
                  useRootNavigator: false,
                  builder: (c) => Column(children: [
                        TextButton(onPressed: () => Navigator.pop(c), child: Text("cancel")),
                        TextButton(onPressed: () { Navigator.pop(c); Navigator.pop(context); }, child: Text("discard")),
                      ])));
              return false;
            },
            child: Scaffold(body: Text("$name ${farFromHome(context)}")),
          ));

  Future<void> start(WidgetTester t, List<Route> pages) async {
    await t.pumpWidget(MaterialApp(home: Navigator(key: navigatorKey, observers: [openRoutes], onGenerateRoute: (_) => page("home"))));
    for (final p in pages) {
      navigatorKey.currentState!.push(p);
      await t.pumpAndSettle();
    }
  }

  testWidgets('shows from the second page on, and closes them all', (t) async {
    await start(t, [page("one"), page("two"), page("three")]);
    expect(find.text("three true"), findsOneWidget);
    expect(find.text("one false", skipOffstage: false), findsOneWidget);
    expect(find.text("two true", skipOffstage: false), findsOneWidget);
    goHome();
    await t.pumpAndSettle();
    expect(find.text("home false"), findsOneWidget);
    expect(navigatorKey.currentState!.canPop(), false);
  });

  testWidgets('a page underneath with unsaved changes still asks', (t) async {
    await start(t, [page("one"), page("edit", unsaved: true), page("three")]);
    goHome();
    await t.pump(Duration(milliseconds: 500));
    await t.pumpAndSettle();
    expect(find.text("edit true"), findsOneWidget);
    await t.tap(find.text("cancel"));
    await t.pumpAndSettle();
    expect(find.text("edit true"), findsOneWidget); // stays there, nothing lost
    goHome();
    await t.pump(Duration(milliseconds: 500));
    await t.pumpAndSettle();
    await t.tap(find.text("discard"));
    await t.pumpAndSettle();
    expect(navigatorKey.currentState!.canPop(), false); // and goes on to Home
  });
}
