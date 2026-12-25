import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Colours come from Indian roads: highway sign boards, road paint, tar and
/// concrete. Yellow marks the one main action on a screen.
class AppColors {
  static const board = Color(0xFF0B5D46); // highway sign green
  static const boardDeep = Color(0xFF07402F);
  static const boardTint = Color(0xFFDCEBE4);
  static const paint = Color(0xFFFFC21A); // road-marking yellow
  static const tar = Color(0xFF1D2B2F); // main text
  static const gravel = Color(0xFF54656A); // secondary text
  static const kerb = Color(0xFFC9D3D3); // borders
  static const concrete = Color(0xFFE9EEED); // page background
  static const stone = Color(0xFFFFFFFF); // surfaces
  static const danger = Color(0xFFA3172A);
  static const dangerTint = Color(0xFFFBE9EA);
}

/// 4-based spacing scale.
class Gap {
  static const xs = 4.0, s = 8.0, m = 16.0, l = 24.0, xl = 40.0;
}

class Radii {
  static const control = 10.0, panel = 14.0;
}

/// How serious a report is. Always shown with its word, never colour alone.
enum Severity {
  low('Low', Color(0xFF5E7F8C), Colors.white),
  medium('Medium', Color(0xFFF2B01E), AppColors.tar),
  high('High', Color(0xFFD4500C), Colors.white),
  critical('Critical', Color(0xFF8E1220), Colors.white);

  const Severity(this.label, this.color, this.onColor);
  final String label;
  final Color color;
  final Color onColor;

  static Severity parse(String? name) =>
      Severity.values.firstWhere((s) => s.name == name, orElse: () => Severity.low);
}

enum Stage {
  reported('Reported', Icons.flag_outlined, AppColors.gravel),
  inProgress('In progress', Icons.construction_rounded, Color(0xFF8A5A00)),
  resolved('Fixed', Icons.check_circle_rounded, AppColors.board);

  const Stage(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;

  static Stage parse(String? name) => switch (name) {
        'resolved' => Stage.resolved,
        'in_progress' => Stage.inProgress,
        _ => Stage.reported,
      };
}

class IssueKind {
  const IssueKind(this.id, this.label, this.icon);
  final String id;
  final String label;
  final IconData icon;

  static const all = [
    IssueKind('pothole', 'Pothole', Icons.remove_road_rounded),
    IssueKind('garbage', 'Garbage', Icons.delete_outline_rounded),
    IssueKind('tangled_wires', 'Tangled wires', Icons.electrical_services_rounded),
    IssueKind('broken_streetlight', 'Broken streetlight', Icons.lightbulb_outline_rounded),
    IssueKind('broken_divider', 'Broken divider', Icons.fence_rounded),
  ];

  static IssueKind of(String? id) => all.firstWhere(
        (k) => k.id == id,
        orElse: () => IssueKind(id ?? '', id == null ? 'Not identified' : _words(id), Icons.help_outline_rounded),
      );

  static String _words(String id) {
    final text = id.replaceAll('_', ' ').trim();
    return text.isEmpty ? 'Not identified' : text[0].toUpperCase() + text.substring(1);
  }
}

class AppTheme {
  static ThemeData get theme {
    const scheme = ColorScheme.light(
      primary: AppColors.board,
      onPrimary: Colors.white,
      primaryContainer: AppColors.boardTint,
      onPrimaryContainer: AppColors.boardDeep,
      secondary: AppColors.paint,
      onSecondary: AppColors.tar,
      secondaryContainer: AppColors.boardTint,
      onSecondaryContainer: AppColors.boardDeep,
      surface: AppColors.stone,
      onSurface: AppColors.tar,
      onSurfaceVariant: AppColors.gravel,
      outline: AppColors.gravel,
      outlineVariant: AppColors.kerb,
      error: AppColors.danger,
    );
    // Overpass is drawn from the lettering on highway signs.
    TextStyle type(double size, FontWeight weight, {double height = 1.4, Color color = AppColors.tar}) =>
        GoogleFonts.overpass(fontSize: size, fontWeight: weight, height: height, color: color);

    final text = TextTheme(
      displaySmall: type(40, FontWeight.w800, height: 1.08),
      headlineSmall: type(24, FontWeight.w700, height: 1.2),
      headlineMedium: type(30, FontWeight.w800, height: 1.15),
      titleLarge: type(21, FontWeight.w700, height: 1.25),
      titleMedium: type(17, FontWeight.w700, height: 1.3),
      titleSmall: type(15, FontWeight.w700, height: 1.3),
      bodyLarge: type(17, FontWeight.w400, height: 1.5),
      bodyMedium: type(15, FontWeight.w400, height: 1.45),
      bodySmall: type(13.5, FontWeight.w400, color: AppColors.gravel),
      labelLarge: type(16, FontWeight.w700, height: 1.2),
      labelMedium: type(13.5, FontWeight.w600, height: 1.2),
      labelSmall: type(12.5, FontWeight.w600, height: 1.2),
    );
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.control));
    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.control),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.concrete,
      textTheme: text,
      dividerTheme: const DividerThemeData(color: AppColors.kerb, thickness: 1, space: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.board,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          textStyle: text.labelLarge,
          shape: shape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.board,
          backgroundColor: AppColors.stone,
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          side: const BorderSide(color: AppColors.board, width: 1.5),
          textStyle: text.labelLarge,
          shape: shape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.board,
          minimumSize: const Size(48, 44),
          textStyle: text.labelLarge,
          shape: shape,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.stone,
        border: border(AppColors.gravel),
        enabledBorder: border(const Color(0xFF8A999C)),
        focusedBorder: border(AppColors.board, 2),
        errorBorder: border(AppColors.danger),
        focusedErrorBorder: border(AppColors.danger, 2),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
        labelStyle: text.bodyMedium?.copyWith(color: AppColors.gravel),
        hintStyle: text.bodyMedium?.copyWith(color: AppColors.gravel),
        errorStyle: text.labelMedium?.copyWith(color: AppColors.danger),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.stone,
        selectedColor: AppColors.board,
        side: const BorderSide(color: Color(0xFF8A999C)),
        shape: shape,
        labelStyle: text.labelMedium,
        secondaryLabelStyle: text.labelMedium?.copyWith(color: Colors.white),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        showCheckmark: false,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.tar,
        contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: shape,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.stone,
        indicatorColor: AppColors.boardTint,
        labelTextStyle: WidgetStatePropertyAll(text.labelSmall),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: AppColors.tar, borderRadius: BorderRadius.circular(6)),
        textStyle: text.labelMedium?.copyWith(color: Colors.white),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.stone,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.panel)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.board),
    );
  }

  /// Yellow button for the main thing to do on a screen.
  static ButtonStyle get paintButton => FilledButton.styleFrom(
        backgroundColor: AppColors.paint,
        foregroundColor: AppColors.tar,
      );
}
