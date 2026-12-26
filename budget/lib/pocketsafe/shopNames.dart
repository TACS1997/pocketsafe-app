// What a bank's text is about: the shop's short name and the kind of spending it is (pure, tested).
import 'package:budget/pocketsafe/statementCsv.dart' show statementPlain;

enum ShopKind { groceries, dining, transit, bills, shopping, entertainment, health, beauty, travel, gifts, income }

/// What a category for each kind is usually called (PT and EN), and the app's own icon for it: finds yours.
const _kinds = {
  ShopKind.groceries: (["supermercado", "mercearia", "groceries", "supermarket"], "groceries.png"),
  ShopKind.dining: (["restaura", "alimentacao", "refeicoes", "dining", "eating out"], "cutlery.png"),
  ShopKind.transit: (["transport", "combustivel", "gasolina", "carro", "transit", "fuel"], "tram.png"),
  ShopKind.bills: (["fatura", "contas", "despesas fixas", "bills"], "bills.png"),
  ShopKind.shopping: (["compras", "shopping"], "shopping.png"),
  ShopKind.entertainment: (["entretenimento", "lazer", "subscric", "entertainment", "subscriptions"], "popcorn.png"),
  ShopKind.health: (["saude", "farmacia", "health", "pharmacy"], "healthcare-and-medical.png"),
  ShopKind.beauty: (["beleza", "cabeleireiro", "beauty"], "flower.png"),
  ShopKind.travel: (["viagens", "ferias", "travel"], "plane.png"),
  ShopKind.gifts: (["presentes", "prendas", "gifts"], "gift.png"),
  ShopKind.income: (["ordenado", "salario", "receita", "rendimento", "income", "salary"], "coin.png"),
};

/// The one of [categories] (name, icon) that fits [kind], by its name first; null when none does.
T? categoryForKind<T>(ShopKind kind, Iterable<T> categories, String Function(T) name, String? Function(T) icon) {
  final (words, image) = _kinds[kind]!;
  for (final w in words) for (final c in categories) if (statementPlain(name(c)).contains(w)) return c;
  return categories.where((c) => icon(c) == image).firstOrNull;
}

/// Shops by the words their bank text starts with, longer ones before what they start with. An empty name keeps the text's.
const _shops = <ShopKind, Map<String, String>>{
  ShopKind.dining: {
    "uber eats": "Uber Eats", "ubereats": "Uber Eats", "glovo": "Glovo", "bolt food": "Bolt Food", "mcdonald": "McDonald's",
    "mc donald": "McDonald's", "burger king": "Burger King", "kfc": "KFC", "telepizza": "Telepizza", "pizza hut": "Pizza Hut",
    "dominos": "Domino's", "starbucks": "Starbucks", "h3": "H3", "vitaminas": "Vitaminas", "padaria portuguesa": "Padaria Portuguesa",
    "a padaria portuguesa": "Padaria Portuguesa",
  },
  ShopKind.groceries: {
    "continente": "Continente", "modelo continente": "Continente", "pingo doce": "Pingo Doce", "lidl": "Lidl", "aldi": "Aldi",
    "mercadona": "Mercadona", "intermarche": "Intermarché", "auchan": "Auchan", "minipreco": "Minipreço", "apolonia": "Apolónia",
    "makro": "Makro", "recheio": "Recheio", "celeiro": "Celeiro", "meu super": "Meu Super", "el corte ingles supermercado": "El Corte Inglés",
  },
  ShopKind.transit: {
    "uber": "Uber", "bolt": "Bolt", "galp": "Galp", "repsol": "Repsol", "prio": "Prio", "cepsa": "Cepsa", "moeve": "Moeve",
    "via verde": "Via Verde", "cp comboios": "CP", "comboios de portugal": "CP", "metropolitano": "Metro", "metro do porto": "Metro do Porto",
    "carris": "Carris", "fertagus": "Fertagus", "rede expressos": "Rede Expressos", "flixbus": "FlixBus", "emel": "EMEL", "norauto": "Norauto",
  },
  ShopKind.bills: {
    "edp": "EDP", "endesa": "Endesa", "iberdrola": "Iberdrola", "goldenergy": "Goldenergy", "vodafone": "Vodafone", "nos comunicacoes": "NOS",
    "meo": "MEO", "nowo": "NOWO", "digi": "DIGI", "autoridade tributaria": "Finanças", "pag estado": "Estado", "seguranca social": "Segurança Social",
    "fidelidade": "Fidelidade", "ageas": "Ageas", "tranquilidade": "Tranquilidade",
  },
  ShopKind.entertainment: {
    "netflix": "Netflix", "spotify": "Spotify", "disney": "Disney+", "hbo": "HBO", "youtube": "YouTube", "google play": "Google Play",
    "apple com bill": "Apple", "playstation": "PlayStation", "steam": "Steam", "nintendo": "Nintendo", "cinemas nos": "Cinemas NOS",
    "ticketline": "Ticketline", "fnac bilheteira": "Fnac",
  },
  ShopKind.shopping: {
    "amazon": "Amazon", "amzn": "Amazon", "aliexpress": "AliExpress", "temu": "Temu", "shein": "Shein", "vinted": "Vinted", "olx": "OLX",
    "worten": "Worten", "fnac": "Fnac", "ikea": "IKEA", "leroy merlin": "Leroy Merlin", "primark": "Primark", "zara": "Zara",
    "decathlon": "Decathlon", "sport zone": "Sport Zone", "radio popular": "Rádio Popular", "pcdiga": "PCDIGA", "el corte ingles": "El Corte Inglés",
    "h m": "H&M", "kiabi": "Kiabi", "tiger": "Flying Tiger", "action": "Action", "bricomarche": "Bricomarché",
  },
  ShopKind.health: {"wells": "Wells", "cuf": "CUF", "lusiadas": "Lusíadas", "hospital da luz": "Hospital da Luz", "medicare": "Medicare"},
  ShopKind.beauty: {"perfumes companhia": "Perfumes & Companhia", "sephora": "Sephora", "notino": "Notino", "primor": "Primor"},
  ShopKind.travel: {
    "ryanair": "Ryanair", "easyjet": "easyJet", "tap air": "TAP", "tap portugal": "TAP", "booking": "Booking", "airbnb": "Airbnb",
  },
};

/// Words that say what a place is, wherever they are in its name.
const _words = <ShopKind, List<String>>{
  ShopKind.dining: ["restaurante", "rest", "cafe", "cafetaria", "pastelaria", "padaria", "snack", "pizzaria", "pizza", "sushi", "churrasqueira",
    "cervejaria", "tasca", "marisqueira", "hamburgueria", "burger", "kebab", "gelataria", "bar"],
  ShopKind.groceries: ["supermercado", "supermercados", "minimercado", "mercearia", "talho", "peixaria", "frutaria", "hipermercado"],
  ShopKind.transit: ["combustiveis", "gasolineira", "parque", "estacionamento", "parking", "taxi", "taxis", "portagem", "portagens", "comboios"],
  ShopKind.health: ["farmacia", "clinica", "hospital", "dentista", "dentaria", "medica", "optica", "laboratorio"],
  ShopKind.beauty: ["cabeleireiro", "cabeleireiros", "barbearia", "barber", "estetica"],
  ShopKind.travel: ["hotel", "hostel", "airlines", "viagens"],
  ShopKind.entertainment: ["cinema", "cinemas", "teatro", "ginasio", "fitness"],
  ShopKind.bills: ["comissao", "selo", "manutencao", "seguro", "seguros", "eletricidade", "aguas"],
  ShopKind.shopping: ["papelaria", "livraria", "sapataria"],
};

const _towns = {"lisboa", "porto", "braga", "coimbra", "faro", "loule", "almancil", "quarteira", "vilamoura", "albufeira", "portimao", "lagos",
  "olhao", "tavira", "silves", "setubal", "almada", "amadora", "sintra", "cascais", "oeiras", "loures", "odivelas", "leiria", "aveiro", "evora",
  "beja", "viseu", "guarda", "santarem", "guimaraes", "maia", "matosinhos", "gondomar", "barreiro", "seixal", "montijo", "funchal", "dublin",
  "luxembourg", "portugal", "pt", "prt", "ie", "lu"};

const _firstNames = {"ana", "maria", "joana", "ines", "sofia", "marta", "sara", "rita", "beatriz", "mariana", "carolina", "catarina", "claudia",
  "patricia", "sandra", "susana", "teresa", "helena", "isabel", "paula", "carla", "sonia", "vera", "filipa", "andreia", "raquel", "diana", "daniela",
  "leonor", "matilde", "margarida", "cristina", "fernanda", "rosa", "monica", "silvia", "joao", "jose", "antonio", "manuel", "francisco", "pedro",
  "paulo", "luis", "carlos", "rui", "miguel", "ricardo", "nuno", "bruno", "andre", "daniel", "diogo", "hugo", "jorge", "fernando", "filipe",
  "goncalo", "marco", "sergio", "vitor", "david", "duarte", "rafael", "rodrigo", "tomas", "afonso", "henrique", "alexandre", "gabriel", "mario",
  "joaquim", "fabio", "eduardo", "martim", "guilherme", "artur", "alberto", "armando", "bernardo", "simao", "vasco", "ivo"};

/// Lower case, no accents, one space between words.
String _plain(String s) => statementPlain(s).replaceAll(RegExp(r"[^a-z0-9]+"), " ").trim();

(ShopKind, String)? _shop(String plain) {
  for (final MapEntry(key: kind, value: shops) in _shops.entries)
    for (final MapEntry(:key, :value) in shops.entries)
      // "mcdonald" also starts "mcdonalds"; a short one has to be the whole word
      if (plain == key || plain.startsWith("$key ") || (key.length > 5 && plain.startsWith(key))) return (kind, value);
  return null;
}

String _withoutPayer(String s) =>
    s.replaceFirst(RegExp(r"^(?:PAYPAL|SUMUP|SQ|ZETTLE|IFTHENPAY|EASYPAY|STRIPE|KLARNA)\s*[*_\-]\s*", caseSensitive: false), "");

/// Only what matters of a shop's bank text: the shop, without who took the payment, codes, "Lda" and the town.
String shortShopName(String s) {
  final name = _withoutPayer(s.trim());
  final known = _shop(_plain(name));
  if (known != null) return known.$2;
  final w = name.split(RegExp(r"\s+"))
    ..removeWhere((x) => RegExp(r"^(?:LJ\S*\d\S*|\S*\d{5,}\S*|LDA\.?,?|UNIP\S*|S\.?A\.?|[*\-.,]+)$", caseSensitive: false).hasMatch(x));
  // the town at the end, unless it's part of the name ("Casa do Porto") or what's left says nothing ("Café")
  while (w.length > 1 &&
      _towns.contains(_plain(w.last)) &&
      !const {"de", "do", "da"}.contains(_plain(w[w.length - 2])) &&
      (w.length > 2 || !_words.values.any((l) => l.contains(_plain(w.first))))) w.removeLast();
  return w.isEmpty ? s.trim() : w.join(" ");
}

/// "ANA MARIA DA SILVA EXEMPLO" → "ANA EXEMPLO"; a company's name only loses its codes.
String shortPersonName(String s) {
  final w = s.trim().split(RegExp(r"\s+"));
  if (!_firstNames.contains(_plain(w.first)) || s.contains(RegExp(r"\d|\bLDA\b|\bUNIP", caseSensitive: false))) return shortShopName(s);
  return w.length > 2 ? "${w.first} ${w.last}" : w.join(" ");
}

/// What kind of spending (or income) a name or a bank's text is; null when it doesn't say.
ShopKind? shopKind(String text, {required bool income}) {
  final words = _plain(text).split(" ");
  if (income) return words.any(const {"ordenado", "ordenados", "salario", "vencimento", "salary"}.contains) ? ShopKind.income : null;
  final known = _shop(_plain(_withoutPayer(text)));
  if (known != null) return known.$1;
  return _words.entries.where((e) => words.any(e.value.contains)).firstOrNull?.key;
}
