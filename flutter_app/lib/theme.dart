import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class TimeToGoColors {
  static const Color porcelain = Color(0xFFF6F8FC);
  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color royalBlue = Color(0xFF1F5BFF);
  static const Color royalBlueHover = Color(0xFF1749D1);
  static const Color deepNavy = Color(0xFF0B1F4D);
  static const Color skyBlue = Color(0xFF7CB3FF);
  static const Color skyCyan = Color(0xFF1CA7E5);
  static const Color ink = Color(0xFF101828);
  static const Color slateMuted = Color(0xFF5B6475);
  static const Color outline = Color(0xFFD0D7E6);
  static const Color containerBlue = Color(0xFFE8EEF8);
  static const Color amberDelay = Color(0xFFB45309);
  static const Color mapWater = Color(0xFFDCE7F7);
}

ThemeData buildTimeToGoTheme() {
  final baseText = GoogleFonts.dmSansTextTheme();
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: TimeToGoColors.porcelain,
    colorScheme: ColorScheme.fromSeed(
      seedColor: TimeToGoColors.royalBlue,
      primary: TimeToGoColors.royalBlue,
      secondary: TimeToGoColors.deepNavy,
      surface: TimeToGoColors.pureWhite,
      onSurface: TimeToGoColors.ink,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: const Color(0xFFE5E7EB),
      selectedColor: const Color(0xFF374151),
      disabledColor: const Color(0xFFD1D5DB),
      side: const BorderSide(color: Color(0xFF6B7280), width: 1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      labelStyle: GoogleFonts.dmSans(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF111827),
      ),
      secondaryLabelStyle: GoogleFonts.dmSans(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
      checkmarkColor: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    ),
    textTheme: baseText.copyWith(
      displaySmall: GoogleFonts.plusJakartaSans(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        color: TimeToGoColors.ink,
        letterSpacing: -0.6,
      ),
      headlineMedium: GoogleFonts.plusJakartaSans(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: TimeToGoColors.ink,
        letterSpacing: -0.4,
      ),
      titleLarge: GoogleFonts.plusJakartaSans(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: TimeToGoColors.ink,
      ),
      titleMedium: GoogleFonts.plusJakartaSans(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: TimeToGoColors.ink,
      ),
      bodyMedium: GoogleFonts.dmSans(
        fontSize: 14,
        color: TimeToGoColors.ink,
      ),
      bodySmall: GoogleFonts.dmSans(
        fontSize: 12,
        color: TimeToGoColors.slateMuted,
      ),
    ),
  );
}

TextStyle monoStyle({
  double fontSize = 13,
  FontWeight fontWeight = FontWeight.w600,
  Color color = TimeToGoColors.ink,
}) {
  return GoogleFonts.jetBrainsMono(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

/// Apple-style frosted liquid-glass surface with backdrop blur and hairline border.
class GlassSurface extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final Color? tint;
  final Color? borderColor;
  final double blur;
  final bool dark;

  const GlassSurface({
    super.key,
    required this.child,
    this.radius = 22,
    this.padding,
    this.tint,
    this.borderColor,
    this.blur = 8,
    this.dark = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = tint ??
        (dark
            ? TimeToGoColors.deepNavy.withOpacity(0.88)
            : Colors.white.withOpacity(0.86));
    final border = borderColor ??
        (dark ? Colors.white.withOpacity(0.16) : Colors.white.withOpacity(0.88));

    final inner = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border, width: 1),
        boxShadow: [
          BoxShadow(
            color: TimeToGoColors.deepNavy.withOpacity(dark ? 0.22 : 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );

    if (blur <= 0) {
      return ClipRRect(borderRadius: BorderRadius.circular(radius), child: inner);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: inner,
      ),
    );
  }
}
