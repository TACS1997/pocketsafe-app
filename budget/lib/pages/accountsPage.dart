import 'package:budget/colors.dart';
import 'package:budget/functions.dart';
import 'package:budget/main.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pocketsafe/livro.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/exportCSV.dart';
import 'package:budget/widgets/exportDB.dart';
import 'package:budget/widgets/importCSV.dart';
import 'package:budget/widgets/importDB.dart';
import 'package:budget/widgets/accountAndBackup.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/dropdownSelect.dart';
import 'package:budget/widgets/fadeIn.dart';
import 'package:budget/widgets/iconButtonScaled.dart';
import 'package:budget/widgets/moreIcons.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';

class AccountsPage extends StatefulWidget {
  const AccountsPage({Key? key}) : super(key: key);

  @override
  State<AccountsPage> createState() => AccountsPageState();
}

class AccountsPageState extends State<AccountsPage> {
  bool currentlyExporting = false;

  void refreshState() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final muted = getColor(context, "textLight");
    final go = Icon(Icons.chevron_right_rounded, size: 22, color: muted);
    // lastBackup starts as "yesterday" on a new install, so it only counts after a real one
    final last = appStateSettings["psBackedUp"] == true ? DateTime.tryParse(appStateSettings["lastBackup"].toString()) : null;
    return PageFramework(
      horizontalPaddingConstrained: true,
      dragDownToDismiss: true,
      title: getPlatform() == PlatformOS.isIOS ? "backup".tr() : "data-backup".tr(),
      bottomPadding: false,
      actions: [
        // Show the tip if it was dissmissed
        if (kIsWeb && appStateSettings["autoLoginDisabledOnWebTip"] == false)
          CustomPopupMenuButton(
            showButtons: true,
            keepOutFirst: true,
            items: [
              DropdownItemMenu(
                id: "auto-login-disabled-info",
                label: "info".tr(),
                icon: appStateSettings["outlinedIcons"]
                    ? Icons.info_outlined
                    : Icons.info_outline_rounded,
                action: () {
                  openPopup(
                    context,
                    icon: appStateSettings["outlinedIcons"]
                        ? Icons.lightbulb_outlined
                        : Icons.lightbulb_outline_rounded,
                    title: "auto-login-disabled-on-web".tr(),
                    description: "why-is-auto-login-disabled-on-web".tr(),
                    onExtraLabel2: "read-more-here".tr(),
                    onExtra2: () {
                      openUrl(
                          "https://pub.dev/packages/google_sign_in_web#differences-between-google-identity-services-sdk-and-google-sign-in-for-web-sdk");
                    },
                    onSubmit: () {
                      popRoute(context);
                    },
                    onSubmitLabel: "ok".tr(),
                  );
                },
              ),
            ],
          ),
      ],
      listWidgets: [
        if (googleUser == null) ...[
          LivroNote("ps-bk-signin".tr()),
          LivroButtons([
            LivroButton(
              (getPlatform() == PlatformOS.isIOS ? "google-drive-backup" : "sign-in-with-google").tr(),
              onTap: () async {
                await signInAndSync(context, next: () {});
                if (mounted) setState(() {});
              },
            ),
          ]),
        ] else ...[
          if (last != null)
            LivroBig(
              getWordedDateShortMore(last) + ", " + getWordedTime(context.locale.toString(), last),
              sub: "ps-bk-last".tr(),
              colour: getColor(context, "incomeAmount"),
            ),
          LivroButtons([
            LivroButton(
              "ps-bk-now".tr(),
              onTap: currentlyExporting
                  ? null
                  : () async {
                      setState(() => currentlyExporting = true);
                      await createBackup(context, deleteOldBackups: true);
                      if (mounted) setState(() => currentlyExporting = false);
                    },
            ),
            LivroButton("restore".tr(), filled: false, onTap: () => chooseBackup(context)),
          ]),
          Padding(padding: livroSide, child: LivroRule(ink: true)),
          LivroRow(title: "ps-bk-saved".tr(), sub: "ps-bk-saved-desc".tr(), end: go, onTap: () => chooseBackup(context, isManaging: true)),
          LivroRow(
            title: "ps-bk-devices".tr(),
            sub: "ps-bk-devices-desc".tr(),
            end: go,
            onTap: () => chooseBackup(context, isManaging: true, isClientSync: true),
          ),
        ],
        LivroHeading("ps-bk-files".tr()),
        ExportCSV(),
        ImportCSV(),
        ExportDB(),
        ImportDB(),
        if (googleUser != null) ...[
          LivroHeading("ps-bk-account".tr()),
          LivroRow(title: googleUser?.displayName ?? "", sub: (appStateSettings["currentUserEmail"] ?? "").toString()),
          LivroRow(
            title: "logout".tr(),
            titleColour: muted,
            onTap: () async {
              final result = await signOutGoogle();
              if (result != true) return;
              if (getIsFullScreen(context) == false) {
                maybePopRoute(context);
                settingsPageStateKey.currentState?.refreshState();
              } else {
                pageNavigationFrameworkKey.currentState!.changePage(0, switchNavbar: true);
              }
            },
          ),
        ],
        if (getPlatform() == PlatformOS.isIOS && appStateSettings["showExtraInfoText"] != false)
          LivroNote("google-drive-backup-description".tr(),
              onTap: () => openUrl("https://github.com/TACS1997/pocketsafe-app/blob/main/PRIVACY.md")),
        SizedBox(height: 40),
      ],
    );
  }
}

class SyncCloudBackupButton extends StatelessWidget {
  const SyncCloudBackupButton({super.key, required this.onTap, this.fillHeight = false});
  final bool fillHeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButtonStacked(
      fillHeight: fillHeight,
      text: getPlatform() == PlatformOS.isIOS
          ? "devices".tr().capitalizeFirst
          : "sync".tr(),
      iconData: getPlatform() == PlatformOS.isIOS
          ? appStateSettings["outlinedIcons"]
              ? Icons.devices_outlined
              : Icons.devices_rounded
          : appStateSettings["outlinedIcons"]
              ? Icons.cloud_sync_outlined
              : Icons.cloud_sync_rounded,
      onTap: onTap,
    );
  }
}

class BackupsCloudBackupButton extends StatelessWidget {
  const BackupsCloudBackupButton({super.key, required this.onTap, this.fillHeight = false});
  final bool fillHeight;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButtonStacked(
      fillHeight: fillHeight,
      text: "backups".tr(),
      iconData: appStateSettings["outlinedIcons"]
          ? Icons.folder_outlined
          : Icons.folder_rounded,
      onTap: onTap,
    );
  }
}

class EnableSignInWithGoogleFlyIn extends StatelessWidget {
  const EnableSignInWithGoogleFlyIn({super.key});

  @override
  Widget build(BuildContext context) {
    if (appStateSettings["enableGoogleLoginFlyIn"] != true ||
        getIsFullScreen(context) == false) return SizedBox.shrink();
    return const SignInWithGoogleFlyIn();
  }
}

class SignInWithGoogleFlyIn extends StatefulWidget {
  const SignInWithGoogleFlyIn({super.key});

  @override
  State<SignInWithGoogleFlyIn> createState() => _SignInWithGoogleFlyInState();
}

class _SignInWithGoogleFlyInState extends State<SignInWithGoogleFlyIn> {
  bool hide = true;

  @override
  void initState() {
    checkCloudFunctionsStatus();
    super.initState();
  }

  void checkCloudFunctionsStatus() {
    Future.delayed(Duration(seconds: 1), () {
      if (!runningCloudFunctions && entireAppLoaded) {
        setState(() {
          hide = false;
        });
      } else {
        checkCloudFunctionsStatus();
      }
    });
  }

  bool get shouldExpand => !hide && googleUser == null;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 22),
      child: SlideFadeTransition(
        animate: true,
        animationDuration: Duration(milliseconds: 1700),
        curve: ElasticOutCurve(0.8),
        delayStart: Duration(milliseconds: 1900),
        offset: -0.5,
        child: AnimatedExpanded(
          expand: shouldExpand,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Align(
                alignment: AlignmentDirectional.topEnd,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 400),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius:
                          BorderRadiusDirectional.all(Radius.circular(0)),
                      color: getColor(context, "lightDarkAccentHeavyLight"),
                      boxShadow: boxShadowCheck(boxShadowSharp(context)),
                    ),
                    child: Tappable(
                      onTap: () async {
                        await signInGoogle();
                        setState(() {
                          hide = true;
                        });
                      },
                      borderRadius: 13,
                      color: dynamicPastel(
                        context,
                        Theme.of(context).colorScheme.secondaryContainer,
                        amount: 0.6,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Padding(
                              padding: const EdgeInsetsDirectional.only(
                                start: 25,
                                end: 15,
                                top: 15,
                                bottom: 15,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        MoreIcons.google,
                                        size: 25,
                                      ),
                                      SizedBox(width: 10),
                                      TextFont(
                                        text: "sign-in-with-google".tr(),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                      ),
                                    ],
                                  ),
                                  Padding(
                                    padding: const EdgeInsetsDirectional.only(
                                        start: 18.0),
                                    child: IconButtonScaled(
                                      iconData:
                                          appStateSettings["outlinedIcons"]
                                              ? Icons.close_outlined
                                              : Icons.close_rounded,
                                      iconSize: 18,
                                      scale: 1.5,
                                      onTap: () async {
                                        setState(() {
                                          hide = true;
                                        });
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          HorizontalBreak(
                            padding: EdgeInsetsDirectional.zero,
                            color: dynamicPastel(
                              context,
                              Theme.of(context).colorScheme.secondaryContainer,
                              amount: 0.1,
                              inverse: true,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: 22, vertical: 12),
                            child: Button(
                              label: "Continue with Google",
                              onTap: () async {
                                await signInGoogle();
                                setState(() {
                                  hide = true;
                                });
                              },
                              color: Theme.of(context).colorScheme.primary,
                              textColor:
                                  Theme.of(context).colorScheme.onPrimary,
                              borderRadius: 5,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                                start: 22, end: 22, bottom: 22),
                            child: TextFont(
                              text: "onboarding-info-3".tr(),
                              maxLines: 10,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
