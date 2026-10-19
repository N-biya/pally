/// Search helpers for customer names (CUS-02): case- and diacritic-
/// insensitive, typo-tolerant (Levenshtein ≤ 2).
library;

/// Lowercases and strips Latin accents and Arabic-script diacritics
/// (zabar/zer/pesh etc.), so "Ayèsha" ≈ "ayesha" and "عائشَہ" ≈ "عائشہ".
String foldForSearch(String s) {
  const latin = {
    'à': 'a',
    'á': 'a',
    'â': 'a',
    'ä': 'a',
    'ã': 'a',
    'å': 'a',
    'è': 'e',
    'é': 'e',
    'ê': 'e',
    'ë': 'e',
    'ì': 'i',
    'í': 'i',
    'î': 'i',
    'ï': 'i',
    'ò': 'o',
    'ó': 'o',
    'ô': 'o',
    'ö': 'o',
    'õ': 'o',
    'ù': 'u',
    'ú': 'u',
    'û': 'u',
    'ü': 'u',
    'ñ': 'n',
    'ç': 'c',
  };
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    // Arabic harakat, tanwin, superscript alef, Urdu marks.
    if ((r >= 0x064B && r <= 0x065F) ||
        r == 0x0670 ||
        r == 0x06EA ||
        (r >= 0x0610 && r <= 0x061A)) {
      continue;
    }
    final ch = String.fromCharCode(r);
    b.write(latin[ch] ?? ch);
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Classic edit distance, capped: returns `max + 1` early once exceeded.
int levenshtein(String a, String b, {int max = 2}) {
  if ((a.length - b.length).abs() > max) return max + 1;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    var rowMin = cur[0];
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      cur[j] = [
        prev[j] + 1,
        cur[j - 1] + 1,
        prev[j - 1] + cost,
      ].reduce((x, y) => x < y ? x : y);
      if (cur[j] < rowMin) rowMin = cur[j];
    }
    if (rowMin > max) return max + 1;
    prev = cur;
  }
  return prev[b.length];
}

/// True when [query] matches [name]: substring, or any word (or the whole
/// name) within 2 edits. Short queries (< 4 chars) must be substrings, so
/// "Ali" doesn't match every three-letter name.
bool fuzzyNameMatch(String name, String query) {
  final n = foldForSearch(name);
  final q = foldForSearch(query);
  if (q.isEmpty) return true;
  if (n.contains(q)) return true;
  if (q.length < 4) return false;
  if (levenshtein(n, q) <= 2) return true;
  return n.split(' ').any((w) => levenshtein(w, q) <= 2);
}
