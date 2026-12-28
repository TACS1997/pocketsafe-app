<div align="center">

<img src="fastlane/metadata/android/en-US/images/icon.png" width="128" alt="PocketSafe icon">

# PocketSafe

A free budget app that catches your purchases for you.

[![Release](https://img.shields.io/github/v/release/TACS1997/pocketsafe-app?label=release)](https://github.com/TACS1997/pocketsafe-app/releases)
[![Tests](https://github.com/TACS1997/pocketsafe-app/actions/workflows/tests.yml/badge.svg)](https://github.com/TACS1997/pocketsafe-app/actions/workflows/tests.yml)
[![Licence: GPL-3.0](https://img.shields.io/badge/licence-GPL--3.0-blue)](LICENSE)
[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-support-FFDD00?logo=buymeacoffee&logoColor=black)](https://buymeacoffee.com/tacs1997)

[Português](#português)

</div>

<p align="center">
<img src="fastlane/metadata/android/en-US/images/phoneScreenshots/1.png" width="24%" alt="Screenshot 1">
<img src="fastlane/metadata/android/en-US/images/phoneScreenshots/2.png" width="24%" alt="Screenshot 2">
<img src="fastlane/metadata/android/en-US/images/phoneScreenshots/3.png" width="24%" alt="Screenshot 3">
<img src="fastlane/metadata/android/en-US/images/phoneScreenshots/4.png" width="24%" alt="Screenshot 4">
</p>

A free budget app for Android, in English and Portuguese (Portugal). No ads, no analytics and nothing to pay for.

**PocketSafe is a modified version of [Cashew](https://github.com/jameskokoska/Cashew) by James Kokoska**, used under the GNU General Public License v3.0. PocketSafe is GPL-3.0 too (see [LICENSE](LICENSE)). Cashew's original README is in [README-Cashew.md](README-Cashew.md). "Cashew" and its logo belong to their owner and aren't used by PocketSafe, and Cashew's author has no part in this version.

> **PocketSafe is a work in progress.** I'm still working on it, so some things may change or not work yet. If you have a suggestion, an idea or a problem to report, [open an issue on GitHub](https://github.com/TACS1997/pocketsafe-app/issues). English and Portuguese are both fine.

**[Download the latest version](https://github.com/TACS1997/pocketsafe-app/releases/latest)** · [What changed](CHANGELOG.md) · [Tutorial](TUTORIAL.md) · [Privacy](PRIVACY.md) · [Report a problem](https://github.com/TACS1997/pocketsafe-app/issues) · [Buy me a coffee](https://buymeacoffee.com/tacs1997)

## What PocketSafe adds to Cashew (since 20 December 2026)
- **Purchase catching:** reads payment notifications on the phone (Google Wallet, MB WAY, Revolut, bank apps) and asks "Add it?", or stays quiet when it's already there. [How to set it up](TUTORIAL.md#catch-purchases-from-notifications)
- **Statement check:** compares a bank statement with the app, line by line. PDF reading was made for novobanco; other banks may need a CSV file
- **Bank connection (advanced):** reads your accounts through [Enable Banking](https://enablebanking.com/). You need your own registration there, for personal use only. [Step by step](TUTORIAL.md#connect-your-bank)
- **Scheduled payments** confirm themselves when they arrive, and regular transfers are confirmed on each account
- **Its own look:** an account book, by day and by night, in the colour you choose
- Receipts, splitting bills with people, loans, round-ups and warnings before the money runs out
- Home screen widgets, with their settings one tap away
- Updates from inside the app

**Good to know:** Google Drive backup hasn't been confirmed in this public version yet. The app can also save a backup to a file.

It leaves out Cashew's purchases, its "Pro" version and its shared budgets.

## Install
You need Android 7 or newer.

1. Download `PocketSafe.apk` from [Releases](https://github.com/TACS1997/pocketsafe-app/releases) on your phone and open it. Old 32-bit phones need `PocketSafe-armv7-<version>.apk`.
2. If Android asks, allow your browser to install apps, then tap Install.

If the switch for purchase catching is greyed out (Android 13 or newer), open App info → ⋮ → Allow restricted settings.

**Check the APK (optional):** official versions are signed with the certificate below. `apksigner verify --print-certs file.apk` shows it, and so does [AppVerifier](https://github.com/soupslurpr/AppVerifier).

```
SHA-256 afb03617ed8d5e20377af1fd701afa10b02b62c3f95724c4922238e6a381ece6
```

[Obtainium](https://github.com/ImranR98/Obtainium) can also install and update the app from `https://github.com/TACS1997/pocketsafe-app`.

## Build
```
cd budget
flutter test
flutter build apk --release --split-per-abi
```

Built with Flutter 3.50.3. Without `android/key.properties`, builds are signed with the debug key. Google Drive backup then needs your own Google sign-in setup.

---

# Português

Uma app grátis de orçamento para Android, em português de Portugal e inglês. Sem anúncios, sem estatísticas e sem nada para pagar.

**O PocketSafe é uma versão modificada do [Cashew](https://github.com/jameskokoska/Cashew), de James Kokoska**, usado com a licença GPL-3.0, que o PocketSafe também tem (ver [LICENSE](LICENSE)). O autor do Cashew não participa nesta versão.

> **O PocketSafe ainda está em desenvolvimento.** Continuo a trabalhar nele, por isso algumas coisas podem mudar ou ainda não funcionar. Sugestões, ideias e problemas são bem-vindos: [abre um tema no GitHub](https://github.com/TACS1997/pocketsafe-app/issues), em português ou em inglês.

**[Transferir a versão mais recente](https://github.com/TACS1997/pocketsafe-app/releases/latest)** · [Tutorial](TUTORIAL.md#português) · [Privacidade](PRIVACY.md#português) · [Comunicar um problema](https://github.com/TACS1997/pocketsafe-app/issues) · [Pagar-me um café](https://buymeacoffee.com/tacs1997)

**Instalar (Android 7 ou mais recente):** transfere `PocketSafe.apk` das [versões](https://github.com/TACS1997/pocketsafe-app/releases) no telemóvel, abre-o e, se o Android pedir, deixa o navegador instalar apps. Se o interruptor de apanhar compras estiver cinzento (Android 13 ou mais recente), abre Informações da app → ⋮ → Permitir definições restritas.

- **Cópia de segurança no Google Drive:** ainda não foi confirmada nesta versão pública. A app também guarda uma cópia num ficheiro.
- **Extratos em PDF:** a leitura foi feita para o novobanco. Os outros bancos podem precisar de um ficheiro CSV.
- **Ligação ao banco (avançado):** precisas do teu próprio registo no [Enable Banking](https://enablebanking.com/), só para uso pessoal. [Passo a passo](TUTORIAL.md#ligar-o-banco)

---

## Buy me a coffee / Pagar-me um café

This app is free and has no ads. If you like it, you can buy me a coffee. It's optional and unlocks nothing in the app. The money goes to PocketSafe's developer, not to the author of Cashew.

Esta app é grátis e não tem anúncios. Quem gostar dela pode pagar-me um café. É opcional e não desbloqueia nada na app. O dinheiro vai para quem faz o PocketSafe, não para o autor do Cashew.

<a href="https://buymeacoffee.com/tacs1997"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" height="50" alt="Buy me a coffee"></a>
