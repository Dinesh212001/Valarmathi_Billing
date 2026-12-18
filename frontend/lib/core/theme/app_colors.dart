
import 'package:flutter/material.dart';

class AppColors {
  // =====================================================
  // VALARMATHI INDUSTRIES BRAND THEME
  // Blue + Green + White
  // =====================================================

  // PRIMARY BRAND BLUE
  static const Color primaryBlue = Color(0xFF0757A6);
  static const Color blue = Color(0xFF0874C9);
  static const Color deepBlue = Color(0xFF123B68);
  static const Color navyBlue = Color(0xFF0A2F55);

  // BRAND GREEN
  static const Color brandGreen = Color(0xFF75C82A);
  static const Color lightGreen = Color(0xFF9BE45A);
  static const Color darkGreen = Color(0xFF39831D);

  // BACKGROUNDS
  static const Color background = Color(0xFFF4F8FC);
  static const Color cardBackground = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color lightBlueBackground = Color(0xFFEAF3FC);
  static const Color lightGreenBackground = Color(0xFFEEF9E7);

  // TEXT
  static const Color textPrimary = Color(0xFF123B68);
  static const Color textSecondary = Color(0xFF61758A);
  static const Color textLight = Color(0xFF91A2B4);
  static const Color textWhite = Color(0xFFFFFFFF);

  // BORDERS
  static const Color border = Color(0xFFDCE7F2);
  static const Color borderDark = Color(0xFFB9CEE2);
  static const Color divider = Color(0xFFE5EDF5);

  // STATUS COLORS
  static const Color success = Color(0xFF39831D);
  static const Color warning = Color(0xFFE99B21);
  static const Color error = Color(0xFFD94C4C);
  static const Color info = Color(0xFF0874C9);

  // STATUS BACKGROUNDS
  static const Color successBackground = Color(0xFFEEF9E7);
  static const Color warningBackground = Color(0xFFFFF6E6);
  static const Color errorBackground = Color(0xFFFFEEEE);
  static const Color infoBackground = Color(0xFFEAF3FC);

  // SIDEBAR
  static const Color sidebarBackground = Color(0xFF0757A6);
  static const Color sidebarSelected = Color(0xFF0874C9);
  static const Color sidebarHover = Color(0xFF146BB5);

  // DASHBOARD COLORS
  static const Color salesColor = Color(0xFF0757A6);
  static const Color ordersColor = Color(0xFF0874C9);
  static const Color outstandingColor = Color(0xFFE99B21);
  static const Color productsColor = Color(0xFF75C82A);

  // =====================================================
  // GRADIENTS
  // =====================================================

  static const LinearGradient blueGradient = LinearGradient(
    colors: [
      Color(0xFF0757A6),
      Color(0xFF0874C9),
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient greenGradient = LinearGradient(
    colors: [
      Color(0xFF75C82A),
      Color(0xFF9BE45A),
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient brandGradient = LinearGradient(
    colors: [
      Color(0xFF0757A6),
      Color(0xFF75C82A),
    ],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  // =====================================================
  // OLD COLOR NAME COMPATIBILITY
  // Existing screens can continue using these names
  // =====================================================

  static const Color woodBrown = primaryBlue;
  static const Color caramel = brandGreen;
  static const Color walnut = deepBlue;
  static const Color honeyOak = lightGreen;
  static const Color espresso = navyBlue;
  static const Color mahogany = deepBlue;

  static const Color naturalOak = lightBlueBackground;
  static const Color lightOak = lightGreenBackground;
  static const Color cream = lightBlueBackground;
  static const Color beige = borderDark;

  static const Color darkWalnut = deepBlue;
  static const Color surfaceWarm = lightBlueBackground;
}
