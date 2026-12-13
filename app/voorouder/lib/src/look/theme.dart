/// How the app looks: calm paper tones, one accent, soft corners, no
/// ripples.
library;

import 'package:flutter/material.dart';
import 'package:voorouder_core/voorouder_core.dart';

/// The colours the app's own drawing uses, beyond the theme's.
@immutable
final class Tones extends ThemeExtension<Tones> {
  const Tones({
    required this.paper,
    required this.panel,
    required this.line,
    required this.strongLine,
    required this.muted,
    required this.faint,
    required this.accent,
    required this.selection,
    required this.male,
    required this.female,
    required this.unknown,
  });

  /// What content lies on.
  final Color paper;

  /// The sidebar and lists beside content.
  final Color panel;
  final Color line;
  final Color strongLine;

  /// Text that matters less.
  final Color muted;

  /// Text that matters least.
  final Color faint;
  final Color accent;
  final Color selection;

  /// The tints of boxes in charts, by sex.
  final Color male;
  final Color female;
  final Color unknown;

  Color forSex(Sex sex) => switch (sex) {
    Sex.male => male,
    Sex.female => female,
    Sex.unknown => unknown,
  };

  static Tones of(BuildContext context) =>
      Theme.of(context).extension<Tones>()!;

  static const Tones light = Tones(
    paper: Color(0xFFFCFBF8),
    panel: Color(0xFFF3F1EC),
    line: Color(0xFFE4E0D8),
    strongLine: Color(0xFFC9C3B8),
    muted: Color(0xFF6B675F),
    faint: Color(0xFF9C978D),
    accent: Color(0xFF3D6B56),
    selection: Color(0xFFDDE8E1),
    male: Color(0xFFE3EAF2),
    female: Color(0xFFF3E4E6),
    unknown: Color(0xFFEDEBE6),
  );

  static const Tones dark = Tones(
    paper: Color(0xFF1C1D1B),
    panel: Color(0xFF232522),
    line: Color(0xFF34362F),
    strongLine: Color(0xFF4A4C45),
    muted: Color(0xFFA9A69D),
    faint: Color(0xFF7A776F),
    accent: Color(0xFF86BCA2),
    selection: Color(0xFF2D3C34),
    male: Color(0xFF263039),
    female: Color(0xFF3A2A2E),
    unknown: Color(0xFF2D2E2A),
  );

  @override
  Tones copyWith() => this;

  @override
  Tones lerp(ThemeExtension<Tones>? other, double t) =>
      t < 0.5 || other is! Tones ? this : other;
}

/// The app's themes.
abstract final class AppTheme {
  static const String font = 'IBM Plex Sans';

  static ThemeData light() => _build(Tones.light, Brightness.light);
  static ThemeData dark() => _build(Tones.dark, Brightness.dark);

  static const BorderRadius radius = BorderRadius.all(Radius.circular(6));

  static ThemeData _build(Tones t, Brightness b) {
    final dark = b == Brightness.dark;
    final text = dark ? const Color(0xFFE9E6DF) : const Color(0xFF22211E);
    final scheme = ColorScheme.fromSeed(seedColor: t.accent, brightness: b)
        .copyWith(
          primary: t.accent,
          onPrimary: dark ? const Color(0xFF10201A) : Colors.white,
          surface: t.paper,
          onSurface: text,
          surfaceContainerLowest: t.paper,
          surfaceContainerLow: t.panel,
          surfaceContainer: t.panel,
          surfaceContainerHigh: t.paper,
          surfaceContainerHighest: t.panel,
          outline: t.strongLine,
          outlineVariant: t.line,
          secondaryContainer: t.selection,
          onSecondaryContainer: text,
        );
    final base = ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      fontFamily: font,
    );
    const shape = RoundedRectangleBorder(borderRadius: radius);
    return base.copyWith(
      extensions: <ThemeExtension<Object?>>[t],
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      splashFactory: NoSplash.splashFactory,
      scaffoldBackgroundColor: t.paper,
      canvasColor: t.paper,
      dividerColor: t.line,
      hoverColor: t.line.withValues(alpha: 0.5),
      dividerTheme: DividerThemeData(color: t.line, space: 1, thickness: 1),
      textTheme: base.textTheme.apply(bodyColor: text, displayColor: text),
      iconTheme: IconThemeData(color: t.muted, size: 18),
      listTileTheme: ListTileThemeData(
        dense: true,
        shape: shape,
        selectedColor: text,
        selectedTileColor: t.selection,
        iconColor: t.muted,
        horizontalTitleGap: 10,
        minLeadingWidth: 0,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        isDense: true,
        border: const OutlineInputBorder(borderRadius: radius),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: t.strongLine),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
        ),
        labelStyle: TextStyle(color: t.muted),
        hintStyle: TextStyle(color: t.faint),
      ),
      filledButtonTheme: const FilledButtonThemeData(
        style: ButtonStyle(shape: WidgetStatePropertyAll(shape)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          shape: const WidgetStatePropertyAll(shape),
          foregroundColor: WidgetStatePropertyAll(text),
          side: WidgetStatePropertyAll(BorderSide(color: t.strongLine)),
        ),
      ),
      textButtonTheme: const TextButtonThemeData(
        style: ButtonStyle(shape: WidgetStatePropertyAll(shape)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: t.paper,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(10)),
          side: BorderSide(color: t.line),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: t.paper,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: t.line),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: t.line),
        backgroundColor: t.panel,
        labelStyle: TextStyle(color: text, fontSize: 12, fontFamily: font),
        padding: const EdgeInsets.symmetric(horizontal: 4),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 500),
        textStyle: TextStyle(color: t.paper, fontSize: 12, fontFamily: font),
        decoration: BoxDecoration(color: text, borderRadius: radius),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: text,
        contentTextStyle: TextStyle(color: t.paper, fontFamily: font),
        shape: const RoundedRectangleBorder(borderRadius: radius),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.linux: _NoTransition(),
          TargetPlatform.android: _NoTransition(),
        },
      ),
    );
  }
}

/// Pages appear at once.
final class _NoTransition extends PageTransitionsBuilder {
  const _NoTransition();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
