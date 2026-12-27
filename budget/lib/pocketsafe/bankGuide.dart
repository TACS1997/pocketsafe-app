// PocketSafe: how to turn on a bank app's own notifications, shown when you let PocketSafe read that app.
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/pocketsafe/native.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/util/onAppResume.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;

/// Apps with their own steps inside the app (texts ps-guide-<key>); every other app gets ps-guide-other.
/// From the banks' help pages (Dec 2026) for novobanco, Caixadirecta, Revolut and Google Wallet; the menu names of the
/// others aren't published, so their steps say where such a menu usually is.
String bankGuideKey(String pkg) => switch (pkg) {
      "com.google.android.apps.walletnfcrel" => "wallet",
      "pt.sibs.android.mbway" => "mbway",
      "com.revolut.revolut" => "revolut",
      "de.traderepublic.app" => "traderepublic",
      "pt.cgd.caixadirecta" => "caixadirecta",
      "pt.novobanco.nbsmarter" => "novobanco",
      _ => pkg.contains("moey") ? "moey" : "other",
    };

/// One numbered step of a guide; [children] come between its text and its button.
Widget guideStep(int n, String text, {String? button, VoidCallback? onTap, List<Widget> children = const [], bool done = false}) => LivroStep("$n", text, done: done, children: [
      ...children,
      if (button != null) Padding(padding: const EdgeInsetsDirectional.only(top: 10), child: LivroButton(button, onTap: onTap)),
    ]);

class BankGuidePage extends StatefulWidget {
  const BankGuidePage({required this.app, super.key});
  final CatchApp app;
  @override
  State<BankGuidePage> createState() => _BankGuidePageState();
}

class _BankGuidePageState extends State<BankGuidePage> {
  late CatchApp app = widget.app;

  Future load() async {
    final a = (await catchApps()).where((a) => a.pkg == app.pkg).firstOrNull;
    if (mounted && a != null) setState(() => app = a);
  }

  @override
  Widget build(BuildContext context) {
    final name = {"app": app.label};
    return OnAppResume(
      onAppResume: load,
      child: PageFramework(
        title: app.label,
        dragDownToDismiss: true,
        listWidgets: [
          LivroSay("ps-guide-intro".tr(namedArgs: name)),
          Padding(padding: livroSide, child: LivroRule(height: 3, ink: true)),
          guideStep(1, "ps-guide-android".tr(namedArgs: name),
              button: "ps-guide-open-settings".tr(),
              onTap: () => pocketSafeChannel.invokeMethod("openNotifSettings", {"pkg": app.pkg})),
          guideStep(2, ("ps-guide-" + bankGuideKey(app.pkg)).tr(namedArgs: name),
              button: "ps-guide-open-app".tr(namedArgs: name),
              onTap: () => pocketSafeChannel.invokeMethod("openApp", {"pkg": app.pkg})),
          guideStep(3, "ps-guide-test".tr(namedArgs: name)),
          LivroStep(
            app.heard == 0 ? "…" : "✓",
            (app.heard == 0 ? "ps-guide-waiting" : "ps-guide-works").tr(namedArgs: name),
            sub: app.heard == 0
                ? "ps-guide-waiting-desc".tr(namedArgs: name)
                : "ps-guide-last".tr(namedArgs: {
                    "when": intl.DateFormat.MMMd(context.locale.toString()).add_Hm().format(DateTime.fromMillisecondsSinceEpoch(app.heard))
                  }),
            done: app.heard != 0,
          ),
          SizedBox(height: 40),
        ],
      ),
    );
  }
}
