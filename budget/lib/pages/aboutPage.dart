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
      AboutInfoBox(
        title: "pch-vector-credit".tr(),
        link: "https://www.freepik.com/author/pch-vector",
      ),
      // PocketSafe: the bundled fonts (SIL Open Font License; Roboto Condensed: Apache 2.0).
      AboutInfoBox(
        title: "IBM Plex Sans, IBM Plex Mono, DM Sans, Inter, Metropolis, Inconsolata (SIL OFL 1.1) · Roboto Condensed (Apache 2.0)",
        link: "https://openfontlicense.org/",
      ),
      AboutInfoBox(
        title: "PocketSafe icon (CC0, made for PocketSafe)",
        link: "https://github.com/TACS1997/pocketsafe-app/tree/main/budget/assets/icon/src",
      ),
    ];

    List<Widget> majorTools = [
      // PocketSafe: receipt scan (google_mlkit_* plugins, MIT; ML Kit is free to use)
      AboutInfoBox(
        title: "Google ML Kit · google_mlkit plugins (MIT)",
        link: "https://developers.google.com/ml-kit",
      ),
      // PocketSafe: background check for share invites
      AboutInfoBox(
        title: "workmanager (MIT)",
        link: "https://pub.dev/packages/workmanager",
      ),
      AboutInfoBox(
        title: "Flutter",
        link: "https://flutter.dev/",
      ),
      AboutInfoBox(
        title: "Google Cloud APIs",
        link: "https://cloud.google.com/",
      ),
      AboutInfoBox(
        title: "Drift SQL Database",
        link: "https://drift.simonbinder.eu/",
      ),
      AboutInfoBox(
        title: "FL Charts",
        link: "https://github.com/imaNNeoFighT/fl_chart",
      ),
      AboutInfoBox(
        title: "exchange-rates-api".tr(),
        link: "https://github.com/fawazahmed0/exchange-api",
      ),
    ];

    List<Widget> translators = [
      TranslationInfoBox(
        title: "Italian",
        list: [
          "Thomas B.",
          "Mattia A.",
        ],
      ),
      TranslationInfoBox(
        title: "Polish",
        list: [
          "Michał S.",
          "Michał P.",
          "Kaczusia",
        ],
      ),
      TranslationInfoBox(
        title: "Serbian",
        list: [
          "Jovan P.",
        ],
      ),
      TranslationInfoBox(
        title: "Swahili",
        list: [
          "Anthony K.",
        ],
      ),
      TranslationInfoBox(
        title: "German",
        list: [
          "Fabian S.",
          "Christian R.",
          "Samuel R.",
          "Bettina S.",
        ],
      ),
      TranslationInfoBox(
        title: "Arabic",
        list: [
          "Dorra Y.",
          "Ammar N.",
          "Hussain A.",
          "Mahmoud E.",
        ],
      ),
      TranslationInfoBox(
        title: "Portuguese",
        list: [
          "Alexander G.",
          "Jean J.",
          "João P.",
          "Junior M.",
          "Leandro",
          "Xavier B.",
        ],
      ),
      TranslationInfoBox(
        title: "Bulgarian",
        list: [
          "Денислав C.",
        ],
      ),
      TranslationInfoBox(
        title: "Chinese (Simplified)",
        list: [
          "Clyde",
        ],
      ),
      TranslationInfoBox(
        title: "Chinese (Traditional)",
        list: [
          "qazlll456",
        ],
      ),
      TranslationInfoBox(
        title: "Hindi",
        list: [
          "Dikshant S.",
          "Nikunj K.",
          "Darshan L.",
        ],
      ),
      TranslationInfoBox(
        title: "Vietnamese",
        list: [
          "Ng. Anh",
        ],
      ),
      TranslationInfoBox(
        title: "French",
        list: [
          "Antoine C.",
          "Fabien H.",
          "Samuel S.",
        ],
      ),
      TranslationInfoBox(
        title: "Indonesian",
        list: [
          "Gusairi P.",
        ],
      ),
      TranslationInfoBox(
        title: "Ukrainian",
        list: [
          "Chris M.",
          "Yurii S.",
          "Mariia",
        ],
      ),
      TranslationInfoBox(
        title: "Russian",
        list: [
          "Ilya A.",
          "Konstantin B.",
          "Dennis Q",
          "Innokentii B.",
        ],
      ),
      TranslationInfoBox(
        title: "Romanian",
        list: [
          "Valentin G.",
          "Tarciziu",
        ],
      ),
      TranslationInfoBox(
        title: "Spanish",
        list: [
          "Pablo S.",
          "Gonzalo R.",
          "Ramon M.",
        ],
      ),
      TranslationInfoBox(
        title: "Swedish",
        list: [
          "Anna M.",
        ],
      ),
      TranslationInfoBox(
        title: "Danish",
        list: [
          "Mittheo",
        ],
      ),
      TranslationInfoBox(
        title: "Turkish",
        list: [
          "Serdar A.",
        ],
      ),
      TranslationInfoBox(
        title: "Slovak",
        list: [
          "Igor V.",
        ],
      ),
      TranslationInfoBox(
        title: "Macedonian",
        list: [
          "Andrej A.",
        ],
      ),
      TranslationInfoBox(
        title: "Czech",
        list: [
          "Kamil T.",
          "Hana B.",
        ],
      ),
      TranslationInfoBox(
        title: "Hebrew",
        list: [
          "Happy Bear",
        ],
      ),
      TranslationInfoBox(
        title: "Afrikaans",
        list: [
          "Andrè B.",
        ],
      ),
      TranslationInfoBox(
        title: "Filipino",
        list: [
          "Waren G.",
        ],
      ),
      TranslationInfoBox(
        title: "Tamil",
        list: [
          "Mohamed A.",
        ],
      ),
      TranslationInfoBox(
        title: "Japanese",
        list: [
          "Tetta N.",
        ],
      ),
      TranslationInfoBox(
        title: "Hungarian",
        list: [
          "Döbröntei S.",
          "Myra S.",
        ],
      ),
      TranslationInfoBox(
        title: "Thai",
        list: [
          "Jateniphat U.",
        ],
      ),
      TranslationInfoBox(
        title: "Gujarati",
        list: [
          "Darshan L.",
          "Harsh S.",
        ],
      ),
      TranslationInfoBox(
        title: "Finnish",
        list: [
          "Mirko J.",
        ],
      ),
      TranslationInfoBox(
        title: "Dutch",
        list: [
          "Niels S.",
        ],
      ),
      TranslationInfoBox(
        title: "Malay",
        list: [
          "アリフ",
        ],
      ),
      TranslationInfoBox(
        title: "Sinhala",
        list: [
          "Bhagya S.",
        ],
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
        LivroHeading("major-tools".tr()),
        ...majorTools,
        LivroHeading("translations".tr().capitalizeFirst),
        ...translators,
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

class TranslationInfoBox extends StatelessWidget {
  const TranslationInfoBox({Key? key, required this.title, this.list}) : super(key: key);
  final String title;
  final List<String>? list;

  @override
  Widget build(BuildContext context) => LivroRow(title: title, sub: list?.join(", "));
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
