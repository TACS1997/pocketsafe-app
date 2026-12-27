// PocketSafe: settle up with a person. Their balance is what's left on loans named after them:
// lent (they owe you) minus borrowed (you owe them). "Mark as paid" closes both at once: the overlap is
// cancelled out on the two loans and only the difference moves through an account.
// Settings: psSettleIban, psSettleMbway (shown in the settle-up message).
import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart' show CapExtension, pushRoute;
import 'package:budget/pages/objectivesListPage.dart' show getIsDifferenceOnlyLoan;
import 'package:budget/pocketsafe/analysisPages.dart' show loanRemaining, psHeader, psMoney;
import 'package:budget/pocketsafe/autoSettings.dart' show pickWallet;
import 'package:budget/pocketsafe/people.dart';
import 'package:budget/pocketsafe/splitPage.dart' show askText;
import 'package:budget/pocketsafe/splitSync.dart' show addSplitLine, splitLines;
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

class PersonBalance {
  PersonBalance(this.lent, this.borrowed, this.loans);
  final List<(Objective, double)> lent, borrowed;
  final List<Objective> loans;
  double get theyOwe => lent.fold(0.0, (a, e) => a + e.$2);
  double get iOwe => borrowed.fold(0.0, (a, e) => a + e.$2);
  double get net => theyOwe - iOwe; // > 0: they owe you
}

/// Loans linked to the person (or named after them).
Future<PersonBalance> personBalance(AllWallets aw, Person p) async {
  final loans = (await database.getAllObjectives(objectiveType: ObjectiveType.loan, isArchived: false))
      .where((o) => loanPerson(o.objectivePk)?.id == p.id || o.name.trim().toLowerCase() == p.name.trim().toLowerCase())
      .toList();
  final lent = <(Objective, double)>[], borrowed = <(Objective, double)>[];
  for (final o in loans) {
    final r = await loanRemaining(aw, o);
    if (r < 0.005) continue;
    (o.income ? lent : borrowed).add((o, r));
  }
  return PersonBalance(lent, borrowed, loans);
}

/// Pure: how a settle-up splits: (cancelled on both sides, money that moves; > 0 = to you).
(double, double) settleParts(double theyOwe, double iOwe) {
  final overlap = theyOwe < iOwe ? theyOwe : iOwe;
  return (overlap, theyOwe - iOwe);
}

class PersonPage extends StatefulWidget {
  const PersonPage({super.key, required this.person});
  final Person person;
  @override
  State<PersonPage> createState() => _PersonPageState();
}

class _PersonPageState extends State<PersonPage> {
  PersonBalance? b;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future _load() async {
    final r = await personBalance(Provider.of<AllWallets>(context, listen: false), widget.person);
    if (mounted) setState(() => b = r);
  }

  Future _markPaid() async {
    final bal = b!;
    final (overlap, net) = settleParts(bal.theyOwe, bal.iOwe);
    String? wallet;
    if (net.abs() > 0.005) {
      wallet = await pickWallet(context);
      if (wallet == null) return;
    }
    // cancel the overlap on non-difference loans (their amount is what's owed)
    double leftL = overlap, leftB = overlap;
    for (final (o, r) in bal.lent) {
      if (leftL <= 0.005 || getIsDifferenceOnlyLoan(o)) continue;
      final take = r < leftL ? r : leftL;
      await database.createOrUpdateObjective(o.copyWith(amount: o.amount - take));
      await addSplitLine(o.objectivePk, "ps-settle-cancel".tr(), -(take * 100).round());
      leftL -= take;
    }
    for (final (o, r) in bal.borrowed) {
      if (leftB <= 0.005 || getIsDifferenceOnlyLoan(o)) continue;
      final take = r < leftB ? r : leftB;
      await database.createOrUpdateObjective(o.copyWith(amount: o.amount - take));
      await addSplitLine(o.objectivePk, "ps-settle-cancel".tr(), -(take * 100).round());
      leftB -= take;
    }
    // the difference moves through the account, as a repayment of the loan
    if (net.abs() > 0.005 && wallet != null) {
      final loan = (net > 0 ? bal.lent : bal.borrowed).firstOrNull?.$1;
      await database.createOrUpdateTransaction(
        insert: true,
        Transaction(
          transactionPk: "-1",
          name: "ps-settle-line".tr(namedArgs: {"name": widget.person.name}),
          amount: net,
          note: "",
          categoryFk: "0",
          walletFk: wallet,
          dateCreated: DateTime.now(),
          income: net > 0,
          paid: true,
          skipPaid: false,
          objectiveLoanFk: loan?.objectivePk,
        ),
      );
    }
    _load();
  }

  Future _message() async {
    final bal = b!;
    final iban = appStateSettings["psSettleIban"], mbway = appStateSettings["psSettleMbway"];
    final text = (bal.net > 0 ? "ps-settle-msg-they" : "ps-settle-msg-me").tr(namedArgs: {
          "name": widget.person.name,
          "amount": psMoney(context, bal.net.abs(), mask: false),
        }) +
        (bal.net > 0 && (mbway ?? "").toString().isNotEmpty ? "\nMB WAY: $mbway" : "") +
        (bal.net > 0 && (iban ?? "").toString().isNotEmpty ? "\nIBAN: $iban" : "");
    await Share.share(text);
  }

  String month(Map l) => DateFormat.yMMMM(context.locale.toString()).format(DateTime.fromMillisecondsSinceEpoch(l["date"])).capitalizeFirst;

  /// One split, as in a conversation: what they owe you on the right, what you owe them on the left.
  Widget said(Objective o, Map l) => Align(
        alignment: o.income ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
        child: Container(
          width: MediaQuery.sizeOf(context).width * 0.7,
          constraints: const BoxConstraints(maxWidth: 420),
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
          color: getColor(context, "lightDarkAccent"),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextFont(text: "${l["title"]}", fontSize: 15, maxLines: 3),
            TextFont(text: psMoney(context, (l["cents"] as num) / 100 * (o.income ? 1 : -1)), fontSize: 18, textColor: getColor(context, o.income ? "incomeAmount" : "expenseAmount")),
            TextFont(
              text: DateFormat.MMMd(context.locale.toString()).format(DateTime.fromMillisecondsSinceEpoch(l["date"])) +
                  (o.name.trim().toLowerCase() == widget.person.name.trim().toLowerCase() ? "" : ", " + o.name),
              fontSize: 13,
              textColor: getColor(context, "textLight"),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final bal = b;
    final lines = [
      for (final o in bal?.loans ?? <Objective>[])
        for (final l in splitLines(o.objectivePk)) (o, l)
    ]..sort((a, b) => (b.$2["date"] as int).compareTo(a.$2["date"] as int));
    return PageFramework(
      title: widget.person.name,
      dragDownToDismiss: true,
      horizontalPaddingConstrained: true,
      actions: [
        IconButton(
          icon: Icon(Icons.edit_rounded),
          onPressed: () async {
            await pushRoute(context, EditPersonPage(person: widget.person));
            _load();
          },
        ),
      ],
      listWidgets: [
        if (bal == null) Padding(padding: const EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
        if (bal != null) ...[
          Row(children: [
            Expanded(
              child: LivroBig(
                psMoney(context, bal.net),
                colour: getColor(context, bal.net.abs() < 0.005 ? "black" : bal.net > 0 ? "incomeAmount" : "expenseAmount"),
                sub: [
                  bal.net.abs() < 0.005
                      ? "ps-settle-even".tr()
                      : (bal.net > 0 ? "ps-settle-they-owe" : "ps-settle-you-owe").tr(namedArgs: {"amount": psMoney(context, bal.net.abs())}),
                  if (bal.theyOwe > 0 && bal.iOwe > 0)
                    "ps-settle-both".tr(namedArgs: {"lent": psMoney(context, bal.theyOwe), "borrowed": psMoney(context, bal.iOwe)}),
                ].join("\n"),
              ),
            ),
            PersonAvatar(person: widget.person, size: 56),
            SizedBox(width: 16),
          ]),
          if (bal.net.abs() >= 0.005 || bal.theyOwe > 0)
            LivroButtons([
              LivroButton("ps-settle-paid".tr(), onTap: _markPaid),
              LivroButton("ps-settle-message".tr(), filled: false, onTap: _message),
            ]),
          if ((widget.person.notes ?? "").isNotEmpty) LivroNote(widget.person.notes!),
          if (lines.isEmpty) ...[psHeader("ps-split-lines"), LivroNote("ps-settle-no-lines".tr())],
          for (final (i, (o, l)) in lines.take(60).indexed) ...[
            if (i == 0 || month(l) != month(lines[i - 1].$2)) LivroHeading(month(l)),
            said(o, l),
          ],
          LivroHeading("ps-p-settle-info".tr()),
          ...psSettleRows(context),
        ],
        SizedBox(height: 40),
      ],
    );
  }
}

/// A person's balance as a short line (for the People list).
class PersonBalanceText extends StatelessWidget {
  const PersonBalanceText({super.key, required this.person});
  final Person person;
  @override
  Widget build(BuildContext context) => FutureBuilder<PersonBalance>(
        future: personBalance(Provider.of<AllWallets>(context, listen: false), person),
        builder: (context, s) {
          final n = s.data?.net ?? 0;
          if (n.abs() < 0.005) return SizedBox.shrink();
          return TextFont(text: psMoney(context, n), fontSize: 15, textColor: getColor(context, n > 0 ? "incomeAmount" : "expenseAmount"));
        },
      );
}

/// Settings → Sharing: your IBAN and MB WAY number for the settle-up message.
List<Widget> psSettleRows(BuildContext context) => [
      StatefulBuilder(
        builder: (context, setState) => Column(children: [
          for (final (key, label) in [("psSettleMbway", "ps-settle-mbway"), ("psSettleIban", "ps-settle-iban")])
            LivroRow(
              title: label.tr(),
              sub: (appStateSettings[key] ?? "").toString().isEmpty ? "ps-settle-not-set".tr() : appStateSettings[key].toString(),
              onTap: () async {
                final v = await askText(context, label.tr(), initial: (appStateSettings[key] ?? "").toString());
                if (v == null) return;
                await updateSettings(key, v.trim(), updateGlobalState: false);
                setState(() {});
              },
            ),
        ]),
      ),
    ];
