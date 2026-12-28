// PocketSafe: Settings → Purchase catching (replaces Cashew's template-based notification scanning).
import 'package:budget/colors.dart' show getColor;
import 'package:budget/functions.dart' show psMask, psPrivate, pushRoute;
import 'package:budget/pocketsafe/bankGuide.dart';
import 'package:budget/pocketsafe/catching.dart';
import 'package:budget/pocketsafe/feedback.dart';
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/pocketsafe/native.dart';
import 'package:budget/pocketsafe/statementCsv.dart' show bankLineName;
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/util/onAppResume.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;

String caughtMoney(BuildContext context, int cents, {bool mask = true}) => mask && psPrivate
    ? psMask
    : intl.NumberFormat.simpleCurrency(name: "EUR", locale: context.locale.toString()).format(cents / 100);

class PurchaseCatchingPage extends StatefulWidget {
  const PurchaseCatchingPage({super.key});
  @override
  State<PurchaseCatchingPage> createState() => _PurchaseCatchingPageState();
}

class _PurchaseCatchingPageState extends State<PurchaseCatchingPage> {
  bool enabled = false;
  List<Caught> caught = [];
  List<CatchApp> apps = [];
  bool showHidden = false;

  // Apps hidden from the list (setting psCatchHiddenApps); hiding doesn't change whether they are read.
  List<String> get hidden => [for (final p in (appStateSettings["psCatchHiddenApps"] ?? []) as List) p.toString()];
  Future setHidden(String pkg, bool hide) async {
    final h = hidden..remove(pkg);
    if (hide) h.add(pkg);
    await updateSettings("psCatchHiddenApps", h, updateGlobalState: false);
    setState(() {});
  }

  // catchHealth: connected/heard (ms, 0 = never), notifs (PocketSafe may post), xiaomi.
  Map<String, dynamic> health = {};

  @override
  void initState() {
    super.initState();
    load();
  }

  Future load() async {
    final e = await catchEnabled();
    final c = await nativeCaught();
    final a = await catchApps();
    final h = Map<String, dynamic>.from(await pocketSafeChannel.invokeMethod("catchHealth") ?? {});
    if (mounted) setState(() { enabled = e; caught = c; apps = a; health = h; });
  }

  Future act(Caught c, String state) async {
    await setCaughtState(c.id, state);
    if (state == "add") await syncCaught();
    await load();
  }

  Future turn(CatchApp a) async {
    await setCatchApp(a.pkg, !a.on);
    await load();
    if (!a.on && !a.mail && mounted) pushRoute(context, BankGuidePage(app: a));
  }

  @override
  Widget build(BuildContext context) {
    final waiting = caught.where((c) => c.state == "new").toList();
    final unknown = caught.where((c) => c.state == "unknown").toList();
    final there = caught.where((c) => c.state == "there").take(8).toList();
    final locale = context.locale.toString(), accent = Theme.of(context).colorScheme.primary;
    final now = DateTime.now();
    final month = caught.where((c) => c.state != "unknown" && c.time.year == now.year && c.time.month == now.month).length;
    final on = [for (final a in apps) if (a.on && !a.mail) a.label];
    final xiaomi = health["xiaomi"] == true;
    // (works, what, more about it, how to fix it). Autostart as Xiaomi reports it or, where it can't be read, once its page was opened.
    final needs = <(bool, String, String, VoidCallback?)>[
      (
        enabled,
        "ps-catch-read",
        !enabled
            ? "ps-catch-missing".tr()
            : (health["heard"] ?? 0) == 0
                ? "ps-catch-heard-never".tr()
                // When Android last gave PocketSafe any notification: a stale time means the reader was stopped.
                : "ps-catch-heard".tr(namedArgs: {"when": intl.DateFormat.MMMd(locale).add_Hm().format(DateTime.fromMillisecondsSinceEpoch(health["heard"]))}),
        () => pocketSafeChannel.invokeMethod("openCatchSettings"),
      ),
      (health["notifs"] != false, "ps-catch-ask", (health["notifs"] != false ? "ps-catch-allowed" : "ps-catch-notifs-off-desc").tr(), () => pocketSafeChannel.invokeMethod("openNotifSettings")),
      if (xiaomi) ...[
        ((health["autostart"] ?? health["autostartOpened"] == true) == true, "ps-catch-auto", "ps-catch-autostart-desc".tr(), () => pocketSafeChannel.invokeMethod("openAutostart")),
        (health["battery"] == true, "ps-catch-power", "ps-catch-battery-desc".tr(), () => pocketSafeChannel.invokeMethod("openAppInfo")),
      ],
      (on.isNotEmpty, "ps-catch-app", on.isEmpty ? "ps-catch-no-app".tr() : on.join(", "), null),
    ];
    final fine = needs.where((n) => n.$1).length;
    return OnAppResume(
      onAppResume: load,
      child: PageFramework(
        title: "ps-catch-title".tr(),
        dragDownToDismiss: true,
        listWidgets: [
          LivroSay(fine < needs.length ? "ps-catch-say-bad".tr() : ("ps-catch-say" + (month > 1 ? "" : "-$month")).tr(namedArgs: {"n": "$month"}),
              colours: [fine < needs.length ? getColor(context, "expenseAmount") : null]),
          if (waiting.isNotEmpty) LivroHeading("ps-caught-waiting".tr(), top: 8, end: TextFont(text: "${waiting.length}", fontSize: 16)),
          for (final c in waiting) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: TextFont(text: bankLineName(c.merchant, pt: context.locale.languageCode == "pt"), fontSize: 17, maxLines: 2)),
                  if (c.cents != 0) ...[SizedBox(width: 10), TextFont(text: caughtMoney(context, c.cents), fontSize: 16)],
                ]),
                TextFont(
                  text: c.isDebit
                      ? ["ps-debit".tr(), if (c.due != null) intl.DateFormat.MMMd(locale).format(c.due!)].join(", ")
                      : intl.DateFormat.MMMd(locale).add_Hm().format(c.time),
                  fontSize: 13,
                  textColor: getColor(context, "textLight"),
                ),
              ]),
            ),
            LivroButtons(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), [
              LivroButton("add".tr(), onTap: () async { await syncEdit(c); await load(); }),
              LivroButton("ps-ignore".tr(), filled: false, onTap: () => act(c, "ignored")),
            ]),
            Padding(padding: livroSide, child: LivroRule()),
          ],
          if (there.isNotEmpty) ...[
            LivroHeading("ps-caught-there".tr(), top: waiting.isEmpty ? 8 : 22),
            LivroNote("ps-caught-there-sub".tr()),
            for (final c in there)
              LivroRow(
                title: bankLineName(c.merchant, pt: context.locale.languageCode == "pt"),
                sub: intl.DateFormat.MMMd(locale).add_Hm().format(c.time),
                value: c.cents == 0 ? null : caughtMoney(context, c.cents),
                onTap: () async { await syncEdit(c); await load(); },
              ),
          ],
          LivroHeading("ps-catch-need".tr(),
              top: waiting.isEmpty ? 8 : 22, end: TextFont(text: "ps-catch-of".tr(namedArgs: {"n": "$fine", "total": "${needs.length}"}), fontSize: 14, textColor: getColor(context, "textLight"))),
          for (final (ok, what, more, fix) in needs)
            InkWell(
              onTap: ok ? null : fix,
              child: Container(
                margin: livroSide,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "dividerColor")))),
                child: Row(children: [
                  LivroTick(ok, colour: getColor(context, "incomeAmount"), offColour: getColor(context, "expenseAmount")),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      TextFont(text: what.tr(), fontSize: 16, maxLines: 3),
                      TextFont(text: ok && (what == "ps-catch-auto" || what == "ps-catch-power") ? "on".tr().toLowerCase() : more, fontSize: 13, maxLines: 6, textColor: getColor(context, "textLight")),
                    ]),
                  ),
                  if (!ok && fix != null) ...[
                    SizedBox(width: 10),
                    TextFont(text: "ps-catch-fix".tr(), fontSize: 15, fontWeight: FontWeight.bold, textColor: accent),
                  ],
                ]),
              ),
            ),
          if (!enabled) ...[
            LivroNote("ps-catch-restricted".tr()),
            LivroRow(title: "ps-app-info".tr(), titleColour: accent, onTap: () => pocketSafeChannel.invokeMethod("openAppInfo")),
          ],
          LivroHeading("ps-catch-apps".tr(),
              end: TextFont(text: "ps-catch-of".tr(namedArgs: {"n": "${apps.where((a) => a.on).length}", "total": "${apps.length}"}), fontSize: 14, textColor: getColor(context, "textLight"))),
          if (apps.isEmpty) LivroNote("ps-catch-apps-none".tr()),
          for (final a in apps)
            if (showHidden || !hidden.contains(a.pkg))
              LivroRow(
                key: ValueKey(a.pkg),
                title: a.label,
                sub: hidden.contains(a.pkg) ? "ps-catch-hidden".tr() : a.mail ? "ps-catch-mail".tr() : (a.known ? null : "ps-catch-seen".tr()),
                onTap: () => turn(a),
                end: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (!a.mail)
                    IconButton(
                      icon: Icon(Icons.help_outline_rounded, size: 20),
                      tooltip: "ps-guide-how".tr(),
                      onPressed: () => pushRoute(context, BankGuidePage(app: a)),
                    ),
                  IconButton(
                    icon: Icon(hidden.contains(a.pkg) ? Icons.visibility_rounded : Icons.visibility_off_rounded, size: 20),
                    tooltip: (hidden.contains(a.pkg) ? "ps-catch-unhide" : "ps-catch-hide").tr(),
                    onPressed: () => setHidden(a.pkg, !hidden.contains(a.pkg)),
                  ),
                  LivroSwitch(value: a.on, onTap: () => turn(a)),
                ]),
              ),
          if (apps.any((a) => hidden.contains(a.pkg)))
            LivroRow(
              title: showHidden
                  ? "ps-catch-hide-hidden".tr()
                  : "ps-catch-show-hidden".tr(namedArgs: {"n": "${apps.where((a) => hidden.contains(a.pkg)).length}"}),
              titleColour: accent,
              onTap: () => setState(() => showHidden = !showHidden),
            ),
          if (unknown.isNotEmpty) ...[
            LivroHeading("ps-catch-unknown".tr(namedArgs: {"count": unknown.length.toString()})),
            LivroNote("ps-catch-unknown-sub".tr()),
            for (final u in unknown.take(10)) LivroRow(title: u.text.replaceAll("\n", ", ")),
            LivroRow(title: "ps-report".tr(), sub: "ps-report-sub".tr(), titleColour: accent, onTap: () => reportUnknown(context, unknown)),
          ],
          LivroNote("ps-catch-explain".tr()),
          SizedBox(height: 50),
        ],
      ),
    );
  }
}


/** Sends the texts it couldn't read (with an optional note) as a bug report, so the reader can learn them. */
Future reportUnknown(BuildContext context, List<Caught> unknown) async {
  final note = TextEditingController();
  final bool? send = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text("ps-report".tr()),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text("ps-report-privacy".tr()),
        TextField(controller: note, maxLines: 3, decoration: InputDecoration(hintText: "ps-report-hint".tr())),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text("cancel".tr())),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text("ps-send".tr())),
      ],
    ),
  );
  if (send != true) return;
  final ok = await sendFeedback(note.text.trim().isEmpty ? "Notifications not understood" : note.text.trim(),
      bug: true, extra: unknown.map((u) => "${u.pkg}\n${u.text}").join("\n\n"));
  openSnackbar(SnackbarMessage(title: (ok ? "ps-sent" : (feedbackReady ? "ps-send-failed" : "ps-feedback-not-ready")).tr()));
}
