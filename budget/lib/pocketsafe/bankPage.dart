// PocketSafe bank connection: Settings → Automatic → Bank connection, its step by step guide and the list of banks.
import 'dart:convert';
import 'dart:io';

import 'package:budget/colors.dart' show getColor;
import 'package:budget/database/tables.dart' show AllWallets;
import 'package:budget/functions.dart' show copyToClipboard, openUrl, pushRoute, readClipboard;
import 'package:budget/pocketsafe/bankGuide.dart' show guideStep;
import 'package:budget/pocketsafe/bankLink.dart';
import 'package:budget/pocketsafe/bankLogic.dart';
import 'package:budget/pocketsafe/catchingPage.dart' show caughtMoney;
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/pocketsafe/native.dart';
import 'package:budget/pocketsafe/statementMatch.dart' show StatementRow;
import 'package:budget/pocketsafe/settingsSearch.dart' show psSearchNorm;
import 'package:budget/pocketsafe/statementPage.dart' show addStatementRow, ignoreStatementRow, linkStatementRows, pickStatementWallet, statementParams, statementTitle;
import 'package:budget/struct/databaseGlobal.dart' show database;
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/textInput.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

const _site = "https://enablebanking.com/cp/applications";

/// What the registration form asks for, in its order: (the form's own label, what to put there). Never translated: the
/// site is in English and the description is shown on the bank's consent page.
const bankFormFields = [
  ("Application name", "PocketSafe"),
  ("Allowed redirect URLs (one per line)", bankReturnPage),
  ("Application description", "Personal budgeting app. Reads my own bank accounts, for my own use only."),
  ("Privacy URL of the application", "https://github.com/TACS1997/pocketsafe-app/blob/main/PRIVACY.md"),
  ("Terms URL of the application", "https://github.com/TACS1997/pocketsafe-app/blob/main/README.md"),
];

IconData _icon(IconData rounded, IconData outlined) => appStateSettings["outlinedIcons"] == true ? outlined : rounded;

/// Runs [action]; a problem is told in words. True when it went well.
Future<bool> _try(Future Function() action) async {
  try {
    await action();
    return true;
  } on BankError catch (e) {
    bankSay(e.message, icon: Icons.error_outline_rounded, seconds: 10);
    return false;
  }
}

Widget _text(String text) => LivroNote(text);

class BankPage extends StatefulWidget {
  const BankPage({super.key});
  @override
  State<BankPage> createState() => _BankPageState();
}

class _BankPageState extends State<BankPage> {
  bool? hasKey;
  Map<String, List<({StatementRow row, bool sure})>> news = {}; // account's hash → lines to check
  Map<StatementRow, String> likely = {}; // the category's name a new line would get
  bool all = false; // every new line, not only the first ones
  bool busy = false;

  @override
  void initState() {
    super.initState();
    bankChanged.addListener(load);
    load();
  }

  @override
  void dispose() {
    bankChanged.removeListener(load);
    super.dispose();
  }

  Future load() async {
    final key = await pocketSafeChannel.invokeMethod<bool>("bankKeyHas") == true;
    final n = {for (final l in bankLinks()) for (final a in l["accounts"]) a["hash"] as String: await accountNewLines(a)};
    if (!mounted) return;
    setState(() { hasKey = key; news = n; });
    final names = {for (final c in await database.select(database.categories).get()) c.categoryPk: c.name};
    final found = <StatementRow, String>{};
    for (final l in bankLinks())
      for (final a in l["accounts"])
        for (final x in n[a["hash"]] ?? const <({StatementRow row, bool sure})>[]) {
          if (!mounted) return;
          if (!x.sure) continue;
          final p = await statementParams(context, a["walletPk"], x.row);
          final name = names[p["subcategoryPk"] ?? p["categoryPk"]];
          if (name != null) found[x.row] = name;
        }
    if (mounted) setState(() => likely = found);
  }

  /// One tap at a time, and the list is read again after it.
  Future act(Future Function() action) async {
    if (busy) return;
    busy = true;
    try {
      await action();
      await load();
    } finally {
      busy = false;
    }
  }

  Future add(Map a, StatementRow r) => act(() async {
        final saved = await addStatementRow(context, a["walletPk"], r);
        if (saved != null && saved.walletFk == a["walletPk"]) await linkStatementRows("psBankLinks", {saved.transactionPk: r});
      });

  Widget newLine(Map link, Map a, ({StatementRow row, bool sure}) x) {
    final r = x.row;
    final about = !x.sure ? "ps-bank-like".tr() : likely[r] == null ? null : "ps-bank-looks".tr(namedArgs: {"category": likely[r]!});
    return Column(key: ObjectKey(r), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: TextFont(text: statementTitle(context, r), fontSize: 17, maxLines: 2)),
            SizedBox(width: 10),
            TextFont(text: caughtMoney(context, r.cents), fontSize: 16, textColor: r.cents > 0 ? getColor(context, "incomeAmount") : null),
          ]),
          TextFont(
            text: [DateFormat.MMMd(context.locale.toString()).format(r.date), link["bank"], if (about != null) about].join(", "),
            fontSize: 13,
            maxLines: 3,
            textColor: getColor(context, "textLight"),
          ),
        ]),
      ),
      LivroButtons(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), [
        if (x.sure) LivroButton("add".tr(), onTap: () => add(a, r)) else LivroButton("ps-bank-compare".tr(), onTap: () => act(() => openBankCheck(context, a))),
        LivroButton("ps-ignore".tr(), filled: false, onTap: () => act(() => ignoreStatementRow(a["walletPk"], r))),
      ]),
      Padding(padding: livroSide, child: LivroRule()),
    ]);
  }

  Future check() async {
    final problem = await checkBanks();
    if (problem != null)
      bankSay(problem.message, icon: Icons.error_outline_rounded, seconds: 10);
    else
      bankSay("ps-bank-checked".tr(), icon: Icons.check_circle_rounded);
  }

  Future changeWallet(Map link, Map a) async {
    final pk = await pickStatementWallet(context, "bank:${a["hash"]}", null,
        title: "ps-bank-which".tr(namedArgs: {"account": "${link["bank"]} ${a["name"]}"}));
    if (pk == null) return;
    await editBank((d) {
      for (final l in d["links"]) for (final x in l["accounts"]) if (x["hash"] == a["hash"]) x["walletPk"] = pk;
    });
  }

  Future ask(String title, String text, String yes, Future Function() action) => openPopup(
        context,
        title: title,
        description: text,
        icon: Icons.warning_amber_rounded,
        onCancel: () => Navigator.pop(context),
        onCancelLabel: "cancel".tr(),
        onSubmit: () {
          Navigator.pop(context);
          _try(action);
        },
        onSubmitLabel: yes,
      );

  @override
  Widget build(BuildContext context) {
    final links = bankLinks();
    final wallets = {for (final w in Provider.of<AllWallets>(context).list) w.walletPk: w.name};
    final day = DateFormat.yMMMd(context.locale.toString());
    final now = DateTime.now();
    String accountText(Map a) => [
          wallets[a["walletPk"]] ?? "ps-bank-no-account".tr(),
          if (a["checked"] == null)
            "ps-bank-never".tr()
          else ...[
            news[a["hash"]]?.isNotEmpty == true ? "ps-bank-to-check".tr(namedArgs: {"n": "${news[a["hash"]]!.length}"}) : "ps-bank-nothing".tr(),
            "ps-bank-last".tr(namedArgs: {
              "when": DateFormat.MMMd(context.locale.toString()).add_Hm().format(DateTime.fromMillisecondsSinceEpoch(a["checked"]))
            }),
          ],
        ].join("\n");
    final fresh = [for (final l in links) for (final a in l["accounts"]) for (final x in news[a["hash"]] ?? const <({StatementRow row, bool sure})>[]) (l, a, x)]
      ..sort((a, b) => b.$3.row.date.compareTo(a.$3.row.date));
    return PageFramework(
      title: "ps-bank-title".tr(),
      dragDownToDismiss: true,
      horizontalPaddingConstrained: true,
      listWidgets: [
        if (hasKey == false) ...[
          _text("ps-bank-intro".tr()),
          _text("ps-bank-own".tr()),
          LivroButtons([LivroButton("ps-bank-setup".tr(), onTap: () => pushRoute(context, BankSetupPage()))]),
          LivroNote("ps-bank-setup-desc".tr()),
        ],
        if (hasKey == true) ...[
          if (links.isEmpty) _text("ps-bank-none-yet".tr()),
          if (links.any((l) => l["accounts"].any((a) => a["checked"] != null)))
            LivroSay(("ps-bank-say" + (fresh.length > 1 ? "" : "-${fresh.length}")).tr(namedArgs: {"n": "${fresh.length}"})),
          if (fresh.isNotEmpty) LivroHeading("ps-bank-new-head".tr(), top: 8, end: TextFont(text: "${fresh.length}", fontSize: 16)),
          for (final (l, a, x) in all ? fresh : fresh.take(5)) newLine(l, a, x),
          if (!all && fresh.length > 5)
            LivroRow(title: "ps-bank-see-all".tr(namedArgs: {"n": "${fresh.length}"}), titleColour: Theme.of(context).colorScheme.primary, onTap: () => setState(() => all = true)),
          if (bankData()["pending"] != null) BankPaste(),
          for (final l in links) ...[
            LivroHeading(l["bank"]),
            for (final a in l["accounts"])
              LivroRow(
                title: a["name"] == "" ? l["bank"] : a["name"],
                sub: accountText(a),
                onTap: a["checked"] == null ? null : () => act(() => openBankCheck(context, a)),
                end: IconButton(
                  tooltip: "ps-bank-change-account".tr(),
                  icon: Icon(_icon(Icons.edit_rounded, Icons.edit_outlined), size: 20),
                  onPressed: () => changeWallet(l, a),
                ),
              ),
            LivroRow(
              title: (bankExpired(l, now) ? "ps-bank-ended" : "ps-bank-again").tr(namedArgs: {"bank": l["bank"]}),
              titleColour: bankExpired(l, now) ? getColor(context, "expenseAmount") : null,
              sub: bankExpired(l, now) || l["until"] == null
                  ? "ps-bank-again-tap".tr()
                  : "ps-bank-until".tr(namedArgs: {"day": day.format(DateTime.parse(l["until"]).toLocal())}),
              onTap: () => _try(() => startBankLogin(l["bank"], l["country"], l["max"])),
            ),
            LivroRow(
              title: "ps-bank-disconnect".tr(namedArgs: {"bank": l["bank"]}),
              onTap: () => ask("ps-bank-disconnect".tr(namedArgs: {"bank": l["bank"]}), "ps-bank-disconnect-desc".tr(),
                  "ps-bank-disconnect-yes".tr(), () => removeBankLink(l)),
            ),
          ],
          LivroHeading("ps-bank-more".tr()),
          if (links.isNotEmpty)
            ValueListenableBuilder<bool>(
              valueListenable: bankBusy,
              builder: (_, busy, __) => LivroRow(
                title: (busy ? "ps-bank-checking" : "ps-bank-check-now").tr(),
                titleColour: Theme.of(context).colorScheme.primary,
                sub: "ps-bank-check-desc".tr(),
                onTap: busy ? null : check,
              ),
            ),
          LivroRow(
            title: (links.isEmpty ? "ps-bank-add-first" : "ps-bank-add").tr(),
            sub: "ps-bank-add-desc".tr(),
            onTap: () => pushRoute(context, BankSetupPage(more: true)),
          ),
          LivroRow(title: "ps-bank-setup".tr(), sub: "ps-bank-setup-again".tr(), onTap: () => pushRoute(context, BankSetupPage())),
          LivroRow(
            title: "ps-bank-remove-key".tr(),
            sub: "ps-bank-remove-key-desc".tr(),
            onTap: () => ask("ps-bank-remove-key".tr(), "ps-bank-remove-key-ask".tr(), "ps-bank-remove-yes".tr(), () async {
              for (final l in bankLinks()) await removeBankLink(l);
              await removeBankKey();
            }),
          ),
        ],
        SizedBox(height: 50),
      ],
    );
  }
}

/// For when the browser doesn't come back to the app by itself.
class BankPaste extends StatelessWidget {
  const BankPaste({super.key});
  @override
  Widget build(BuildContext context) => LivroRow(
        title: "ps-bank-paste".tr(),
        sub: "ps-bank-paste-desc".tr(),
        onTap: () async {
          final text = await readClipboard(showSnackbar: false);
          if (context.mounted) await finishBankLogin(context, text ?? "", pasted: true);
        },
      );
}

/// The whole guide, or with [more] only what another bank needs: link it at Enable Banking, then log in from here.
class BankSetupPage extends StatefulWidget {
  const BankSetupPage({this.more = false, super.key});
  final bool more;
  @override
  State<BankSetupPage> createState() => _BankSetupPageState();
}

class _BankSetupPageState extends State<BankSetupPage> {
  bool hasKey = false;
  bool busy = false;
  Map<String, dynamic>? app; // as Enable Banking has it, once asked

  @override
  void initState() {
    super.initState();
    bankChanged.addListener(load);
    load();
  }

  @override
  void dispose() {
    bankChanged.removeListener(load);
    super.dispose();
  }

  Future load() async {
    final key = await pocketSafeChannel.invokeMethod<bool>("bankKeyHas") == true;
    if (mounted) setState(() => hasKey = key);
  }

  Future run(Future Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    await _try(action);
    if (mounted) setState(() => busy = false);
  }

  Future importKey() => run(() async {
        final file = (await FilePicker.platform.pickFiles(type: FileType.any))?.files.single;
        if (file?.path == null) return;
        String text = "";
        try {
          // a key is about 3 KB: anything bigger is another file
          if (file!.size < 50000) text = utf8.decode(await File(file.path!).readAsBytes(), allowMalformed: true);
        } finally {
          await FilePicker.platform.clearTemporaryFiles(); // the picker's own copy of the key
        }
        final id = bankAppId(file.name) ?? await askId();
        if (id == null) return;
        final a = await saveBankKey(text, id);
        if (mounted) setState(() => app = a);
        bankSay("ps-bank-key-ok".tr(), icon: Icons.check_circle_rounded);
      });

  /// The file was renamed: its name was the application's id.
  Future<String?> askId() async {
    final text = TextEditingController();
    final String? typed = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text("ps-bank-id".tr()),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text("ps-bank-id-desc".tr()),
          TextField(controller: text, autofocus: true, decoration: InputDecoration(hintText: "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee")),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text("cancel".tr())),
          FilledButton(onPressed: () => Navigator.pop(c, text.text), child: Text("ps-bank-continue".tr())),
        ],
      ),
    );
    if (typed == null) return null;
    final id = bankAppId(typed);
    if (id == null) bankSay("ps-bank-id-bad".tr(), icon: Icons.error_outline_rounded);
    return id;
  }

  Widget copyRow(String label, String value) => InkWell(
        onTap: () => copyToClipboard(value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: getColor(context, "dividerColor")))),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                TextFont(text: label, fontSize: 13, textColor: getColor(context, "textLight")),
                TextFont(text: value, fontSize: 15, maxLines: 5),
              ]),
            ),
            SizedBox(width: 10),
            TextFont(text: "ps-bank-copy".tr(), fontSize: 15, fontWeight: FontWeight.bold, textColor: Theme.of(context).colorScheme.primary),
          ]),
        ),
      );

  Widget small(String text) => Padding(
        padding: const EdgeInsetsDirectional.only(top: 8),
        child: TextFont(text: text, fontSize: 14, maxLines: 20, textColor: getColor(context, "textLight")),
      );

  @override
  Widget build(BuildContext context) {
    final urls = [for (final u in (app?["redirect_urls"] ?? []) as List) "$u".replaceFirst(RegExp(r"/$"), "")];
    final steps = <Widget Function(int)>[
      if (!widget.more) ...[
        (n) => guideStep(n, "ps-bank-s-account".tr(), button: "ps-bank-open-site".tr(), onTap: () => openUrl("https://enablebanking.com/sign-in/")),
        (n) => guideStep(n, "ps-bank-s-new".tr(), button: "ps-bank-open-apps".tr(), onTap: () => openUrl(_site)),
        (n) => guideStep(n, "ps-bank-s-form".tr(), children: [
              for (final (label, value) in bankFormFields) copyRow(label, value),
              small("ps-bank-s-email".tr()),
            ]),
        (n) => guideStep(n, "ps-bank-s-register".tr()),
      ],
      (n) => guideStep(n, (widget.more ? "ps-bank-s-link-more" : "ps-bank-s-link").tr(),
          button: "ps-bank-open-apps".tr(), onTap: () => openUrl(_site), children: [small("ps-bank-own".tr())]),
      if (!widget.more)
        (n) => guideStep(n, "ps-bank-s-key".tr(), done: hasKey,
            button: hasKey ? null : "ps-bank-pick-key".tr(), onTap: busy ? null : importKey, children: [
              small((hasKey ? "ps-bank-key-here" : "ps-bank-s-key-safe").tr()),
              if (hasKey)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: LivroButton("ps-bank-test".tr(),
                      onTap: busy ? null : () => run(() async {
                            final a = await bankApp();
                            if (mounted) setState(() => app = a);
                          })),
                ),
              if (app != null) ...[
                small((app!["active"] == true ? "ps-bank-active" : "ps-bank-inactive").tr()),
                if (!urls.contains(bankReturnPage)) ...[
                  small("ps-bank-address-missing".tr()),
                  copyRow("Allowed redirect URLs (one per line)", bankReturnPage),
                ],
              ],
            ]),
      (n) => guideStep(n, "ps-bank-s-login".tr(),
          button: "ps-bank-choose".tr(), onTap: !hasKey ? null : () => pushRoute(context, BankPickPage())),
    ];
    return PageFramework(
      title: (widget.more ? "ps-bank-add" : "ps-bank-setup").tr(),
      dragDownToDismiss: true,
      horizontalPaddingConstrained: true,
      listWidgets: [
        if (!widget.more) _text("ps-bank-setup-intro".tr()),
        for (final (i, s) in steps.indexed) s(i + 1),
        if (hasKey && bankData()["pending"] != null) BankPaste(),
        if (!widget.more) ...[
          LivroHeading("ps-bank-know".tr()),
          _text("ps-bank-know-text".tr()),
          LivroRow(
            title: "ps-bank-terms".tr(),
            onTap: () => openUrl("https://enablebanking.com/terms/"),
          ),
        ],
        SizedBox(height: 50),
      ],
    );
  }
}

class BankPickPage extends StatefulWidget {
  const BankPickPage({super.key});
  @override
  State<BankPickPage> createState() => _BankPickPageState();
}

class _BankPickPageState extends State<BankPickPage> {
  String country = "PT";
  String search = "";
  List<Map<String, dynamic>>? banks;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future load() async {
    final asked = country;
    setState(() => banks = null);
    List<Map<String, dynamic>> found = [];
    await _try(() async => found = await bankList(asked));
    if (mounted && asked == country) setState(() => banks = found);
  }

  Future choose(Map b) async {
    if (busy) return;
    busy = true;
    await _try(() => startBankLogin(b["name"], b["country"], b["maximum_consent_validity"]));
    busy = false;
  }

  @override
  Widget build(BuildContext context) {
    final countries = {"PT", for (final c in (bankData()["countries"] ?? []) as List) "$c"}.toList()..sort();
    final shown = [for (final b in banks ?? []) if (psSearchNorm("${b["name"]}").contains(psSearchNorm(search.trim()))) b];
    return PageFramework(
      title: "ps-bank-choose".tr(),
      dragDownToDismiss: true,
      horizontalPaddingConstrained: true,
      listWidgets: [
        _text("ps-bank-pick-desc".tr()),
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 16, vertical: 6),
          child: Row(children: [
            Expanded(
              child: TextInput(
                labelText: "ps-bank-search".tr(),
                icon: Icons.search_rounded,
                padding: EdgeInsetsDirectional.zero,
                onChanged: (t) => setState(() => search = t),
              ),
            ),
            if (countries.length > 1) ...[
              SizedBox(width: 12),
              DropdownButton<String>(
                value: country,
                items: [for (final c in countries) DropdownMenuItem(value: c, child: Text(c))],
                onChanged: (c) {
                  country = c!;
                  load();
                },
              ),
            ],
          ]),
        ),
        if (banks == null) Padding(padding: const EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
        if (banks != null && shown.isEmpty) _text("ps-bank-not-listed".tr()),
        for (final b in shown)
          LivroRow(
            key: ValueKey(b["name"]),
            title: b["name"],
            onTap: () => choose(b),
          ),
        SizedBox(height: 50),
      ],
    );
  }
}
