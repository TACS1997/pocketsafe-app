// PocketSafe purchase catching: the extra details read from a caught notification's text (pure, tested).

/// The card's last digits: "•••• 1234", "cartão ****977", "1111 22** **** 3344".
String? caughtCard(String text) => RegExp(r"[*•]+\s?(\d{3,4})\b").allMatches(text).lastOrNull?.group(1);

/// The date and time written in the text ("em 2026-01-15 10:55", "15/01/2026 às 10h55") when it is within
/// 2 days of when the notification came; otherwise that moment.
DateTime caughtTime(String text, DateTime posted) {
  int g(RegExpMatch m, int i) => int.parse(m.group(i)!);
  DateTime? t;
  var m = RegExp(r"(\d{4})-(\d{2})-(\d{2})[ T]+(\d{1,2})[:h](\d{2})").firstMatch(text);
  if (m != null) t = DateTime(g(m, 1), g(m, 2), g(m, 3), g(m, 4), g(m, 5));
  m = t != null ? null : RegExp(r"(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})\D{1,5}(\d{1,2})[:h](\d{2})").firstMatch(text);
  if (m != null) t = DateTime(g(m, 3), g(m, 2), g(m, 1), g(m, 4), g(m, 5));
  return t != null && t.difference(posted).inHours.abs() <= 48 ? t : posted;
}

/// "LOJA EXEMPLO LISBOA" → "Loja Exemplo Lisboa"; names already in mixed or lower case stay as they are.
String tidyShop(String s) {
  if (s.contains(RegExp(r"\p{Ll}", unicode: true)) || !s.contains(RegExp(r"\p{Lu}", unicode: true))) return s;
  const small = {"de", "da", "do", "das", "dos", "e"};
  var i = 0;
  return s.toLowerCase().split(" ").map((w) {
    final keep = w.isEmpty || (i++ > 0 && small.contains(w));
    return keep ? w : w[0].toUpperCase() + w.substring(1);
  }).join(" ");
}

/// The key a learned shop name is kept under.
String caughtKey(String merchant) => merchant.toLowerCase().replaceAll(RegExp(r"\s+"), " ").trim();

/// [names] (a bank's text -> the name used for it) without those that are plainly another bank line's: a bare
/// "Transfer", or words found in the bank's text of another transaction ([notes]) and not in this one's.
Map namesWithoutSwaps(Map names, List<String> notes) {
  Set<String> words(String s) => {for (final m in RegExp(r"[\p{L}\p{N}]+", unicode: true).allMatches(s.toLowerCase())) m[0]!};
  final lines = [for (final n in [...notes, ...names.keys.cast<String>()]) words(n)];
  return {
    for (final MapEntry(:key, :value) in names.entries)
      if (!const {"transferência", "transfer"}.contains(value.toString().toLowerCase()) &&
          (words(key).containsAll(words(value)) || !lines.any((l) => l.containsAll(words(value)))))
        key: value
  };
}
