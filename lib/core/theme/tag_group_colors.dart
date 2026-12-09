import 'package:material_ui/material_ui.dart';

/// The colors a tag group can take ([TagGroup.color] indexes this). Amber
/// is left out: it marks what's selected.
const tagGroupColors = [
  Color(0xFF7CC4FA), // sky
  Color(0xFFFB7185), // rose
  Color(0xFF34D399), // emerald
  Color(0xFFB79CFF), // violet
  Color(0xFFFDBA74), // orange
  Color(0xFF5EEAD4), // teal
  Color(0xFFF0ABFC), // pink
  Color(0xFFBEF264), // lime
];

/// The color at [index] (wrapping).
Color tagGroupColor(int index) => tagGroupColors[index % tagGroupColors.length];
