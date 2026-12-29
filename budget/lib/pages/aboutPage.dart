import 'package:budget/pocketsafe/updater.dart';
import 'package:budget/pocketsafe/updateUi.dart';
import 'package:budget/functions.dart';
import 'package:budget/main.dart';
import 'package:budget/pages/accountsPage.dart';
import 'package:budget/database/tables.dart' show schemaVersionGlobal;
import 'package:budget/pages/debugPage.dart';
import 'package:budget/pages/onBoardingPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/languageMap.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/ratingPopup.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:budget/pocketsafe/goHome.dart';
import 'package:budget/pocketsafe/livroPages.dart';
import 'package:budget/colors.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final colours = Theme.of(context).colorScheme, on = colours.onPrimary;
    Widget rule() => Container(height: 3, color: on);
    return PageFramework(
      title: "about".tr(),
      enableHeader: false,
      dragDownToDismiss: true,
      slivers: [
        SliverAppBar(
          pinned: true,
          automaticallyImplyLeading: false,
          toolbarHeight: 48,
          backgroundColor: colours.primary,
          surfaceTintColor: Colors.transparent,
          systemOverlayStyle: ThemeData.estimateBrightnessForColor(colours.primary) == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
          titleSpacing: 4,
          title: Row(children: [
            IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => maybePopRoute(context),
              icon: Icon(Icons.arrow_back_rounded, color: on),
            ),
            if (farFromHome(context)) HomeButton(color: on),
          ]),
        ),
        SliverToBoxAdapter(
          child: Container(
            color: colours.primary,
            padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 18),
            child: Column(children: [
              rule(),
              GestureDetector(
                onLongPress: () {
                  if (allowDebugFlags) pushRoute(context, DebugPage());
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: TextFont(text: globalAppName, fontSize: 52, fontWeight: FontWeight.bold, letterSpacing: -2.4, textColor: on),
                  ),
                ),
              ),
              rule(),
              SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextFont(text: "ps-account-book".tr(), fontSize: 17, textColor: on)),
                TextFont(text: packageInfoGlobal?.version ?? "", fontSize: 17, textColor: on),
              ]),
            ]),
          ),
        ),
        SliverToBoxAdapter(child: AboutLinks()),
      ],
    );
  }
}

/// Everyone and everything PocketSafe is made with (GPL-3 asks to name the app it comes from).
class CreditsPage extends StatelessWidget {
  const CreditsPage({super.key});

  @override
  Widget build(BuildContext context) {
    List<Widget> graphics = [
      AboutInfoBox(
        title: "freepik-credit".tr(),
        link: "https://www.flaticon.com/authors/freepik",
      ),
      AboutInfoBox(
        title: "font-awesome-credit".tr(),
        link: "https://fontawesome.com/",
      ),
      // PocketSafe: the bundled fonts (SIL Open Font License; Roboto Condensed: Apache 2.0).
      AboutInfoBox(
        title: "IBM Plex Sans, IBM Plex Mono, DM Sans, Inter, Metropolis, Inconsolata (SIL OFL 1.1) · Roboto Condensed (Apache 2.0)",
        link: "https://openfontlicense.org/",
      ),
    ];

    return PageFramework(
      dragDownToDismiss: true,
      horizontalPaddingConstrained: true,
      title: "ps-credits".tr(),
      listWidgets: [
        LivroHeading("development-team".tr(), top: 4),
        LivroRow(
          title: "TACS1997",
          sub: "lead-developer".tr(),
          end: Icon(Icons.open_in_new_rounded, size: 18, color: getColor(context, "textLight")),
          onTap: () => openUrl("https://github.com/TACS1997/pocketsafe-app"),
        ),
        LivroRow(
          title: "James Kokoska",
          sub: "ps-based-on-cashew".tr(),
          end: Icon(Icons.open_in_new_rounded, size: 18, color: getColor(context, "textLight")),
          onTap: () => openUrl("https://github.com/jameskokoska/Cashew"),
        ),
        LivroHeading("graphics".tr()),
        ...graphics,
        LivroHeading("translations".tr().capitalizeFirst),
        // the ones who wrote Cashew's Portuguese; the tools' licences are in "Licences and legal information"
        LivroRow(title: "Português", sub: [ "Alexander G.", "Jean J.", "João P.", "Junior M.", "Leandro", "Xavier B."].join(", ")),
        SizedBox(height: 40),
      ],
    );
  }
}

String getVersionString() {
  String version = packageInfoGlobal?.version ?? "";
  String buildNumber = packageInfoGlobal?.buildNumber ?? "";
  return "v" +
      version +
      "+" +
      buildNumber +
      ", db-v" +
      schemaVersionGlobal.toString();
}

void openOnBoarding(BuildContext context) {
  pushRoute(
    context,
    OnBoardingPage(
      popNavigationWhenDone: true,
      showPreviewDemoButton: false,
    ),
  );
}

void openLicensesPage(BuildContext context) {
  showLicensePage(
      context: context,
      applicationVersion: getVersionString(),
      applicationLegalese:
          "THE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE." +
              "\n\n" +
              "exchange-rate-notice-description".tr());
}

void deleteAllDataFlow(BuildContext context) {
  openPopup(
    context,
    title: "erase-everything".tr(),
    description: "erase-everything-description".tr(),
    icon: appStateSettings["outlinedIcons"]
        ? Icons.warning_outlined
        : Icons.warning_rounded,
    onExtraLabel2: "erase-synced-data-and-cloud-backups".tr(),
    onExtra2: () {
      popRoute(context);
      openBottomSheet(
        context,
        PopupFramework(
          title: "erase-cloud-data".tr(),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  bottom: 18,
                  start: 5,
                  end: 5,
                ),
                child: TextFont(
                  text: "erase-cloud-data-description".tr(),
                  fontSize: 16.5,
                  textAlign: TextAlign.center,
                  maxLines: 10,
                ),
              ),
              IntrinsicHeight(child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SyncCloudBackupButton(
                      fillHeight: true,
                      onTap: () async {
                        popRoute(context);
                        pushRoute(context, AccountsPage());
                      },
                    ),
                  ),
                  SizedBox(width: 18),
                  Expanded(
                    child: BackupsCloudBackupButton(
                      fillHeight: true,
                      onTap: () async {
                        popRoute(context);
                        pushRoute(context, AccountsPage());
                      },
                    ),
                  ),
                ],
              )),
            ],
          ),
        ),
      );
    },
    onSubmit: () async {
      popRoute(context);
      openPopup(
        context,
        title: "erase-everything-warning".tr(),
        description: "erase-everything-warning-description".tr(),
        icon: appStateSettings["outlinedIcons"]
            ? Icons.warning_amber_outlined
            : Icons.warning_amber_rounded,
        onSubmit: () async {
          popRoute(context);
          clearDatabase(context);
        },
        onSubmitLabel: "erase".tr(),
        onCancelLabel: "cancel".tr(),
        onCancel: () {
          popRoute(context);
        },
      );
    },
    onSubmitLabel: "erase".tr(),
    onCancelLabel: "cancel".tr(),
    onCancel: () {
      popRoute(context);
    },
  );
}

class AboutLinks extends StatelessWidget {
  const AboutLinks({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    Widget row(String text, VoidCallback onTap, {bool web = false, String? sub}) => LivroRow(
          title: text,
          sub: sub,
          onTap: onTap,
          end: Icon(web ? Icons.open_in_new_rounded : Icons.chevron_right_rounded, size: web ? 18 : 22, color: getColor(context, "textLight")),
        );
    return Column(children: [
      SizedBox(height: 6),
      row("ps-whats-new".tr(), () => openUrl("https://github.com/TACS1997/pocketsafe-app/releases"), web: true),
      row("ps-check-updates".tr(), () => checkUpdateNow()),
      row("ps-send-idea".tr(), () => openBottomSheet(context, RatingPopup(), fullSnap: true)),
      Builder(builder: (c) => row("ps-share-app".tr(), () async => shareToClipboard(await shareAppText(), context: c))),
      row("view-app-intro".tr(), () => openOnBoarding(context)),
      LivroHeading("ps-about-made".tr()),
      row("ps-based-on-cashew".tr(), () => openUrl("https://github.com/jameskokoska/Cashew"), web: true),
      row("ps-credits".tr(), () => pushRoute(context, CreditsPage())),
      row("app-is-open-source".tr(namedArgs: {"app": globalAppName}), () => openUrl("https://github.com/TACS1997/pocketsafe-app"), web: true),
      row("view-licenses-and-legalese".tr(), () => openLicensesPage(context)),
      row("privacy-policy".tr(), () => openUrl("https://github.com/TACS1997/pocketsafe-app/blob/main/PRIVACY.md"), web: true),
      if (getPlatform(ignoreEmulation: true) == PlatformOS.isAndroid || kIsWeb) ...[
        LivroHeading("advanced-automation".tr()),
        AboutDeepLinking(),
      ],
      SizedBox(height: 22),
      LivroRow(title: "delete-all-data".tr(), titleColour: getColor(context, "expenseAmount"), onTap: () => deleteAllDataFlow(context)),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextFont(text: getVersionString(), fontSize: 13, textColor: getColor(context, "textLight")),
        ),
      ),
    ]);
  }
}

class AboutDeepLinking extends StatelessWidget {
  const AboutDeepLinking({super.key});

  @override
  Widget build(BuildContext context) {
    return AboutInfoBox(
      title: "deep-linking".tr(),
      showLink: false,
      link:
          "https://github.com/TACS1997/pocketsafe-app/blob/main/README-Cashew.md#app-links",
      list: [
        "deep-linking-description".tr(),
      ],
    );
  }
}

// Note that this is different than forceDeleteDB()
Future clearDatabase(BuildContext context) async {
  openLoadingPopup(context);
  await Future.wait([database.deleteEverything(), sharedPreferences.clear()]);
  await database.close();
  popRoute(context);
  restartAppPopup(context);
}

class AboutInfoBox extends StatelessWidget {
  const AboutInfoBox({Key? key, required this.title, this.link, this.list, this.showLink = true}) : super(key: key);
  final String title;
  final String? link;
  final List<String>? list;
  final bool showLink;

  @override
  Widget build(BuildContext context) => LivroRow(
        title: title,
        sub: [if (link != null && showLink) link!, ...?list].join("\n"),
        onTap: link == null ? null : () => openUrl(link!),
        onLongPress: link == null ? null : () => copyToClipboard(link!),
        end: link == null ? null : Icon(Icons.open_in_new_rounded, size: 18, color: getColor(context, "textLight")),
      );
}
