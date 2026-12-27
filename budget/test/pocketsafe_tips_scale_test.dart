import 'dart:math';
import 'package:budget/pocketsafe/tips.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/lineGraph.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget/struct/databaseGlobal.dart';

void main() {
  test("the graph's scale follows the line", () {
    final (low, high) = fitScale([1000, 1100, 1050]);
    expect(low, closeTo(992, 0.01));
    expect(high, closeTo(1108, 0.01));
    expect(fitScale([0, 50]).$1, 0); // nothing below zero: zero is the edge
    expect(fitScale([-50, 0]).$2, 0);
    expect(fitScale([-10, 10]).$1, lessThan(-10));
    final (a, b) = fitScale([200, 200]); // a flat line still has a height
    expect(b - a, greaterThan(1));
    expect(fitScale([0, 0]).$2, greaterThan(0));
    expect(fitScale([0, 100], lines: [120]).$2, greaterThan(120)); // a near limit is kept in view
    expect(fitScale([0, 100], lines: [150, 5000]).$2, lessThan(120)); // a far one isn't
    expect(fitScale([]), (0, 1));
  });

  test("tips: spaced, all of them once before repeating, off when switched off", () async {
    SharedPreferences.setMockInitialValues({});
    sharedPreferences = await SharedPreferences.getInstance();
    appStateSettings = {};
    final random = Random(1);
    var now = DateTime(2026, 1, 1);
    String? next() {
      now = now.add(tipEvery);
      String? t;
      for (var i = 0; t == null && i < 500; i++) t = pickTip(random, now);
      return t;
    }

    final shown = [for (var i = 0; i < psTips.length; i++) next()];
    expect(shown.toSet(), psTips.keys.toSet());
    expect([for (var i = 0; i < 100; i++) pickTip(random, now)].whereType<String>(), isEmpty); // too soon
    expect(next(), isNotNull);
    appStateSettings["psFeatures"] = {"tips": false};
    expect(next(), null);
  });
}
