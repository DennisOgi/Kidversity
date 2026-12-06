/// One multiple-choice option: the label sent as the answer ("A") and its
/// text (may contain $…$ maths).
class Choice {
  final String label;
  final String text;

  const Choice(this.label, this.text);
}

/// Reads a question's `options` in any of the shapes content may use:
///   ["2", "4", "8"]
///   [{"label": "A", "text_markdown": "..."}]  (also id / key, text / markdown)
///   {"A": "...", "B": "..."}
List<Choice> parseChoices(Object? raw) {
  String letter(int i) => String.fromCharCode(65 + i);
  if (raw is Map) {
    return [
      for (final e in raw.entries) Choice('${e.key}', '${e.value ?? ''}'),
    ];
  }
  if (raw is! List) return const [];
  return [
    for (final (i, o) in raw.indexed)
      if (o is Map)
        Choice(
          '${o['label'] ?? o['id'] ?? o['key'] ?? letter(i)}',
          '${o['text_markdown'] ?? o['text'] ?? o['markdown'] ?? o['value'] ?? ''}',
        )
      else
        Choice(letter(i), '${o ?? ''}'),
  ];
}

/// A short, display-safe excerpt of question text: whole words, and never
/// cut inside a $…$ formula.
String excerpt(String text, [int max = 220]) {
  final flat = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (flat.length <= max) return flat;
  var cut = flat.substring(0, max);
  if (r'$'.allMatches(cut).length.isOdd) {
    cut = cut.substring(0, cut.lastIndexOf(r'$'));
  }
  final space = cut.lastIndexOf(' ');
  if (space > max * 0.6) cut = cut.substring(0, space);
  return '${cut.trimRight()}…';
}
