import 'package:budget/colors.dart';
import 'package:budget/database/generatePreviewData.dart';
import 'package:budget/database/initializeDefaultDatabase.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addWalletPage.dart' show createCorrectionTransaction;
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/pocketsafe/slipForm.dart';
import 'package:budget/pocketsafe/splitPage.dart' show askAmount;
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/languageMap.dart' show globalAppName;
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/accountAndBackup.dart';
import 'package:budget/widgets/globalLoadingProgress.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class OnBoardingPage extends StatelessWidget {
  const OnBoardingPage({
    Key? key,
    this.popNavigationWhenDone = false,
    this.showPreviewDemoButton = true,
  }) : super(key: key);

  final bool popNavigationWhenDone;
  final bool showPreviewDemoButton;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        resizeToAvoidBottomInset: false,
        body: OnBoardingPageBody(
            popNavigationWhenDone: popNavigationWhenDone,
            showPreviewDemoButton: showPreviewDemoButton));
  }
}

class OnBoardingPageBody extends StatefulWidget {
  const OnBoardingPageBody({
    Key? key,
    this.popNavigationWhenDone = false,
    this.showPreviewDemoButton = true,
  }) : super(key: key);
  final bool popNavigationWhenDone;
  final bool showPreviewDemoButton;

  @override
  State<OnBoardingPageBody> createState() => OnBoardingPageBodyState();
}

class OnBoardingPageBodyState extends State<OnBoardingPageBody> {
  double balance = 0;

  Future nextNavigation({bool generatePreview = false}) async {
    if (balance != 0 && !generatePreview) {
      final wallet = await database.getWalletInstanceOrNull("0");
      if (wallet != null) await createCorrectionTransaction(balance, wallet);
    }
    if (generatePreview) {
      openLoadingPopup(context);
      await generatePreviewData();
      popRoute(context);
    }
    if (widget.popNavigationWhenDone) {
      popRoute(context);
    } else {
      updateSettings("hasOnboarded", true, pagesNeedingRefresh: [], updateGlobalState: true);
    }
  }

  @override
  void initState() {
    super.initState();
    // the first account has to be there before its balance is set, and it needs the translations
    Future.delayed(Duration.zero, initializeDefaultDatabase);
  }

  void restoreBackup() {
                    loadingIndeterminateKey.currentState?.setVisibility(true);
                    openLoadingPopupTryCatch(
                      () async {

                        await signInGoogle(
                          context: context,
                          waitForCompletion: false,
                          next: () {},
                        );
                        if (appStateSettings["username"] == "" &&
                            googleUser != null) {
                          updateSettings(
                              "username", googleUser?.displayName ?? "",
                              pagesNeedingRefresh: [0],
                              updateGlobalState: false);
                        }

                        entireAppLoaded = true;
                        await runAllCloudFunctions(
                          context,
                          forceSignIn: true,
                        );

                        nextNavigation();
                        loadingIndeterminateKey.currentState
                            ?.setVisibility(false);
                      },
                      onError: (e) {
                        print("Error signing in: " + e.toString());
                        loadingIndeterminateKey.currentState
                            ?.setVisibility(false);
                      },
                    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary, on = Theme.of(context).colorScheme.onPrimary;
    final signIn = getPlatform() != PlatformOS.isIOS && googleUser == null;
    Widget rule() => Container(height: 3, color: on);
    return Column(children: [
      Expanded(
        child: ListView(padding: EdgeInsets.zero, children: [
          Container(
            color: accent,
            padding: EdgeInsets.fromLTRB(20, MediaQuery.viewPaddingOf(context).top + 36, 20, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              rule(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: TextFont(text: globalAppName, fontSize: 52, fontWeight: FontWeight.bold, letterSpacing: -2.4, maxLines: 1, autoSizeText: true, textColor: on),
              ),
              rule(),
              SizedBox(height: 14),
              TextFont(text: "ps-wel-line".tr(), fontSize: 18, maxLines: 5, textColor: on),
            ]),
          ),
          if (!widget.popNavigationWhenDone) ...[
            SizedBox(height: 18),
            Padding(
              padding: livroSide,
              child: TextFont(text: "ps-wel-ask".tr(), fontSize: 15, maxLines: 3, textColor: getColor(context, "textLight")),
            ),
            SlipAmount(
              convertToMoney(mask: false, Provider.of<AllWallets>(context), balance),
              onTap: () async {
                final a = await askAmount(context, "ps-wel-ask".tr(), initial: balance);
                if (a != null && mounted) setState(() => balance = a);
              },
            ),
          ],
          SizedBox(height: 10),
          if (signIn)
            LivroRow(
              title: "ps-wel-backup".tr(),
              titleColour: accent,
              sub: "ps-wel-backup-desc".tr(),
              onTap: restoreBackup,
              end: Icon(Icons.chevron_right_rounded, size: 22, color: getColor(context, "textLight")),
            ),
          for (final k in ["ps-wel-1", "ps-wel-2", "ps-wel-3"])
            LivroRow(title: k.tr(), end: Icon(Icons.check_rounded, size: 20, color: getColor(context, "incomeAmount"))),
          if (widget.showPreviewDemoButton)
            Padding(padding: const EdgeInsets.only(top: 10), child: Center(child: PreviewDemoButton(nextNavigation: nextNavigation))),
          SizedBox(height: 20),
        ]),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Row(children: [Expanded(child: LivroButton("ps-wel-start".tr(), onTap: nextNavigation))]),
        ),
      ),
    ]);
  }
}
