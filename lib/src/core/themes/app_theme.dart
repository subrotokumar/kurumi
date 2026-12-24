// ignore_for_file: constant_identifier_names

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  ThemeData darkTheme = ThemeData.dark(useMaterial3: true);
  ThemeData lightTheme = ThemeData(useMaterial3: true);

  ThemeMode get themeMode => ThemeMode.light;

  static Color background = const Color(0xff111015);
  static Color secondaryColor = const Color(0xff15161b);
}

const Inter = GoogleFonts.inter;
const Poppins = GoogleFonts.poppins;
const Anton = GoogleFonts.anton;
