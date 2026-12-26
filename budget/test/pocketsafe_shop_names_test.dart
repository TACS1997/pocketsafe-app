// The short name and the kind of spending read from a bank's text (made-up lines).
import 'package:budget/pocketsafe/shopNames.dart';
import 'package:budget/pocketsafe/statementCsv.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test("only what matters of a name", () {
    const names = {
      "COMPRA CONTINENTE MODELO LOULE": "Continente",
      "TPA-PINGO DOCE FARO 2": "Pingo Doce",
      "COMPRA MCDONALDS 123 LOULE": "McDonald's",
      "UBER *EATS HELP.UBER.COM": "Uber Eats",
      "UBER *TRIP": "Uber",
      "PAYPAL *SPOTIFY": "Spotify",
      "COMPRA IKEA LOULE": "IKEA",
      "AMZN MKTP ES": "Amazon",
      "TPA-LJ12345 LOJA EXEMPLO LDA LISBOA PT": "Loja Exemplo",
      "RESTAURANTE CASA DO PORTO": "Restaurante Casa do Porto",
      "CAFE LISBOA": "Cafe Lisboa",
      "NOSSA SENHORA FLORES": "Nossa Senhora Flores", // not NOS
      "BOLTAS E PARAFUSOS": "Boltas e Parafusos", // not Bolt
      "TRF IMEDIATA SEPA+ DE ANA MARIA DA COSTA EXEMPLO": "Ana Exemplo",
      "TRF MBWAY PARA ANA SA": "Ana Sa",
      "TRF CRED SEPA+ DE EMPRESA EXEMPLO LDA": "Empresa Exemplo",
    };
    for (final e in names.entries) expect(bankLineName(e.key), e.value);
  });

  test("what it is, and your category for it", () {
    ShopKind? k(String s) => shopKind(s, income: false);
    expect(k("COMPRA CONTINENTE"), null); // the shop's text is read without the bank's words
    expect(k("CONTINENTE LOULE"), ShopKind.groceries);
    expect(k("UBER *EATS"), ShopKind.dining);
    expect(k("UBER *TRIP"), ShopKind.transit);
    expect(k("FARMÁCIA EXEMPLO"), ShopKind.health);
    expect(k("ANA EXEMPLO"), null);
    expect(shopKind("ORDENADO DEZEMBRO", income: true), ShopKind.income);
    expect(shopKind("CONTINENTE", income: true), null);

    String? cat(ShopKind kind, Map<String, String> mine) => categoryForKind(kind, mine.entries, (c) => c.key, (c) => c.value)?.key;
    expect(cat(ShopKind.groceries, {"Compras": "shopping.png", "Mercearia": "x.png"}), "Mercearia");
    expect(cat(ShopKind.groceries, {"Compras": "shopping.png", "Casa": "groceries.png"}), "Casa"); // renamed: its icon
    expect(cat(ShopKind.health, {"Compras": "shopping.png"}), null);
  });
}
