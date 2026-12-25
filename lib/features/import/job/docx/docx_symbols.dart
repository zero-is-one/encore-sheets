/// A Symbol or Wingdings character as printable text.
String symbolText(int code) => switch (code) {
  0xF0B7 => '•',
  0xF0A7 => '▪',
  0xF0FC => '✓',
  0xF0E0 => '→',
  0xF0AE => '→',
  final c when c >= 0xF020 && c <= 0xF07E => String.fromCharCode(c - 0xF000),
  final c when c >= 0xE000 && c <= 0xF8FF => '•',
  final c => String.fromCharCode(c),
};
