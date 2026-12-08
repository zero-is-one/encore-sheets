/// [text] with its last two words joined by a no-break space, so a wrapped
/// paragraph never ends on one word alone (a runt). Text of fewer than
/// three words, or without spaces (Chinese, Japanese), is left as it is.
String noRunt(String text) {
  final trimmed = text.trimRight();
  final last = trimmed.lastIndexOf(' ');
  if (last <= 0 || !trimmed.substring(0, last).contains(' ')) return text;
  return '${trimmed.substring(0, last)} ${trimmed.substring(last + 1)}';
}
