/// Turns the HTML that Twin Galaxies returns for rules into plain text.
///
/// Nothing is rendered as HTML: every tag is dropped, scripts, styles and
/// comments are removed with their contents, and entities are decoded. Line
/// breaks, paragraphs and list items are kept as lines so the rules read the
/// same as on Twin Galaxies. Link targets are kept beside their text (http
/// and https only) so no reference in a rule is lost.
class TgSanitize {
  TgSanitize._();

  static final _dropBlocks = RegExp(
    r'<(script|style|head|title|iframe|object|embed|noscript|template|svg|math)\b[^>]*>[\s\S]*?</\1\s*>',
    caseSensitive: false,
  );
  // An opening block tag left without its closing tag: drop to the end.
  static final _dropUnclosed = RegExp(
    r'<(script|style|iframe|object|embed|noscript|template)\b[\s\S]*$',
    caseSensitive: false,
  );
  static final _comments = RegExp(r'<!--[\s\S]*?(-->|$)');
  static final _cdata = RegExp(r'<!\[CDATA\[[\s\S]*?(\]\]>|$)');
  static final _links = RegExp(
    r'''<a\b[^>]*?\bhref\s*=\s*("([^"]*)"|'([^']*)'|([^\s>]+))[^>]*>([\s\S]*?)</a\s*>''',
    caseSensitive: false,
  );
  static final _lineBreaks = RegExp(r'<br\s*/?>', caseSensitive: false);
  static final _listItems = RegExp(r'<li\b[^>]*>', caseSensitive: false);
  static final _blockEnds = RegExp(
    r'</?(p|div|ul|ol|li|tr|table|h[1-6]|blockquote|section|article|pre)\b[^>]*>',
    caseSensitive: false,
  );
  static final _cells = RegExp(r'</t[dh]\s*>', caseSensitive: false);
  static final _anyTag = RegExp(r'</?[a-zA-Z!?][^>]*>');
  static final _strayTagStart = RegExp(r'<[a-zA-Z/!?][^>]*$');
  static final _entities = RegExp(r'&(#x[0-9a-fA-F]+|#[0-9]+|[a-zA-Z]+);');
  static final _controls = RegExp(
    '[\\u0000-\\u0008\\u000B\\u000C\\u000E-\\u001F\\u007F'
    '\\u200B-\\u200F\\u202A-\\u202E\\u2066-\\u2069]',
  );

  static const _named = {
    'amp': '&',
    'lt': '<',
    'gt': '>',
    'quot': '"',
    'apos': "'",
    'nbsp': ' ',
    'ndash': '–',
    'mdash': '—',
    'hellip': '…',
    'lsquo': '‘',
    'rsquo': '’',
    'ldquo': '“',
    'rdquo': '”',
    'bull': '•',
    'middot': '·',
    'times': '×',
    'deg': '°',
    'frac12': '½',
    'frac14': '¼',
    'frac34': '¾',
    'copy': '©',
    'reg': '®',
    'trade': '™',
    'eacute': 'é',
  };

  /// Plain text for one rules field. Empty when there is nothing to show.
  static String toPlainText(String? html) {
    if (html == null || html.trim().isEmpty) return '';
    var s = html;
    // TG returns a literal backslash-n after <br />, not a newline.
    s = s
        .replaceAll(r'\r\n', '\n')
        .replaceAll(r'\n', '\n')
        .replaceAll(r'\t', ' ');
    s = s.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    s = s.replaceAll(_comments, '');
    s = s.replaceAll(_cdata, '');
    s = s.replaceAll(_dropBlocks, '');
    s = s.replaceAll(_dropUnclosed, '');
    s = s.replaceAllMapped(_links, (m) {
      final href = (m[2] ?? m[3] ?? m[4] ?? '').trim();
      final text = m[5] ?? '';
      final plainText = _decode(text.replaceAll(_anyTag, '')).trim();
      final url = _decode(href);
      final safe = url.startsWith('https://') || url.startsWith('http://');
      if (!safe || url == plainText || plainText.isEmpty) {
        return plainText.isEmpty && safe ? url : text;
      }
      return '$text ($url)';
    });
    // Source newlines are just whitespace in HTML; tags decide the lines.
    s = s.replaceAll('\n', ' ');
    s = s.replaceAll(_lineBreaks, '\n');
    // Block edges are soft breaks: several in a row make one line break.
    s = s.replaceAll(_listItems, '\u0001• ');
    s = s.replaceAll(_cells, ' ');
    s = s.replaceAll(_blockEnds, '\u0001');
    s = s.replaceAll(RegExp('([ \t]*\u0001[ \t]*)+'), '\n');
    s = s.replaceAll(_anyTag, '');
    s = s.replaceAll(_strayTagStart, '');
    s = _decode(s);
    s = s.replaceAll(_controls, '');
    // Tidy whitespace without changing words: collapse runs of spaces, trim
    // each line, and allow at most one blank line in a row.
    final lines = s
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'[  ]+'), ' ').trim())
        .toList();
    final out = <String>[];
    for (final line in lines) {
      if (line.isEmpty && (out.isEmpty || out.last.isEmpty)) continue;
      out.add(line);
    }
    while (out.isNotEmpty && out.last.isEmpty) {
      out.removeLast();
    }
    return out.join('\n');
  }

  static String _decode(String s) => s.replaceAllMapped(_entities, (m) {
    final e = m[1]!;
    int? code;
    if (e.startsWith('#x') || e.startsWith('#X')) {
      code = int.tryParse(e.substring(2), radix: 16);
    } else if (e.startsWith('#')) {
      code = int.tryParse(e.substring(1));
    } else {
      return _named[e.toLowerCase()] ?? m[0]!;
    }
    if (code == null || code <= 0 || code > 0x10FFFF) return '';
    if (code >= 0xD800 && code <= 0xDFFF) return '';
    return String.fromCharCode(code);
  });
}
