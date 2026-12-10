import 'package:material_ui/material_ui.dart';

import '../widgets/paper/paper_surface.dart';
import 'paper_palette.dart';

/// Theme "cắt giấy Trung Hoa" cho toàn app. Các widget Material còn lại (hộp
/// thoại, menu, thanh trượt...) được chỉnh về cùng chất liệu: giấy kem mờ,
/// mép cắt nâu, bóng nâu ấm, chữ có chân, không gợn sóng (ripple).
ThemeData buildPaperTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: Paper.cinnabarDeep,
    onPrimary: Paper.core,
    primaryContainer: Color(0xFFF0CDBF),
    onPrimaryContainer: Paper.cinnabarEdge,
    secondary: Paper.goldEdge,
    onSecondary: Paper.core,
    secondaryContainer: Color(0xFFF1DDAE),
    onSecondaryContainer: Paper.ink,
    tertiary: Paper.jade,
    onTertiary: Paper.core,
    error: Color(0xFF8E2A1E),
    onError: Paper.core,
    surface: Paper.page,
    onSurface: Paper.ink,
    onSurfaceVariant: Color(0xFF6A4A36),
    surfaceContainerLowest: Paper.pageLight,
    surfaceContainerLow: Paper.pageLight,
    surfaceContainer: Paper.page,
    surfaceContainerHigh: Color(0xFFEADBBB),
    surfaceContainerHighest: Paper.pageDeep,
    outline: Color(0xFF9C7F62),
    outlineVariant: Color(0xFFCDB487),
    shadow: Paper.shadow,
    scrim: Paper.surround,
    inverseSurface: Paper.ink,
    onInverseSurface: Paper.page,
    inversePrimary: Color(0xFFF0A08C),
    surfaceTint: Color(0x00000000),
  );

  final base = ThemeData(colorScheme: scheme, fontFamily: Paper.serif, useMaterial3: true);
  final text = base.textTheme.apply(bodyColor: Paper.ink, displayColor: Paper.ink, fontFamily: Paper.serif);
  const cutSide = BorderSide(color: Color(0xD94A2618));
  const sheetShape = RoundedRectangleBorder(
    side: cutSide,
    borderRadius: BorderRadius.only(
      topLeft: Radius.circular(6),
      topRight: Radius.circular(4),
      bottomRight: Radius.circular(5),
      bottomLeft: Radius.circular(3),
    ),
  );
  ButtonStyle buttonBase(Color bg, Color fg, {double elevation = 1.5}) => ButtonStyle(
    backgroundColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.disabled) ? bg.withValues(alpha: 0.4) : bg,
    ),
    foregroundColor: WidgetStatePropertyAll(fg),
    overlayColor: WidgetStatePropertyAll(Paper.shadow.withValues(alpha: 0.08)),
    elevation: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.pressed) || s.contains(WidgetState.disabled) ? 0 : elevation,
    ),
    shadowColor: const WidgetStatePropertyAll(Paper.shadow),
    shape: const WidgetStatePropertyAll(sheetShape),
    textStyle: const WidgetStatePropertyAll(
      TextStyle(fontFamily: Paper.serif, fontWeight: FontWeight.w600, letterSpacing: 0.6, fontSize: 14.5),
    ),
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 18, vertical: 12)),
  );

  return base.copyWith(
    textTheme: text.copyWith(
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.3),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      bodyMedium: text.bodyMedium?.copyWith(color: Paper.inkSoft.withValues(alpha: 0.9), height: 1.35),
      bodySmall: text.bodySmall?.copyWith(color: const Color(0xFF6A4A36)),
      labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.6),
    ),
    // Nền trong suốt: mỗi trang được dán lên một tờ giấy bởi hiệu ứng chuyển trang.
    scaffoldBackgroundColor: const Color(0x00000000),
    canvasColor: Paper.page,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Paper.shadow.withValues(alpha: 0.06),
    hoverColor: Paper.shadow.withValues(alpha: 0.04),
    focusColor: Paper.shadow.withValues(alpha: 0.08),
    dividerColor: Paper.inkFaint.withValues(alpha: 0.35),
    iconTheme: const IconThemeData(color: Paper.ink),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: PaperSheetTransitionsBuilder(),
        TargetPlatform.iOS: PaperSheetTransitionsBuilder(),
        TargetPlatform.windows: PaperSheetTransitionsBuilder(),
        TargetPlatform.macOS: PaperSheetTransitionsBuilder(),
        TargetPlatform.linux: PaperSheetTransitionsBuilder(),
      },
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Paper.page,
      foregroundColor: Paper.ink,
      surfaceTintColor: const Color(0x00000000),
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
        color: Paper.ink,
        fontSize: 21,
      ),
      iconTheme: const IconThemeData(color: Paper.ink),
      actionsIconTheme: const IconThemeData(color: Paper.ink),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: Paper.cinnabarDeep,
      unselectedLabelColor: Paper.inkSoft,
      labelStyle: const TextStyle(fontFamily: Paper.serif, fontWeight: FontWeight.w700, fontSize: 14.5),
      unselectedLabelStyle: const TextStyle(fontFamily: Paper.serif, fontWeight: FontWeight.w500, fontSize: 14.5),
      indicator: const UnderlineTabIndicator(
        borderSide: BorderSide(color: Paper.cinnabar, width: 3),
        borderRadius: BorderRadius.vertical(top: Radius.circular(2)),
      ),
      dividerColor: const Color(0x00000000),
      overlayColor: WidgetStatePropertyAll(Paper.shadow.withValues(alpha: 0.05)),
    ),
    filledButtonTheme: FilledButtonThemeData(style: buttonBase(Paper.cinnabarDeep, Paper.core)),
    elevatedButtonTheme: ElevatedButtonThemeData(style: buttonBase(Paper.pageLight, Paper.ink)),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: buttonBase(Paper.pageLight, Paper.ink, elevation: 1).copyWith(side: const WidgetStatePropertyAll(cutSide)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        foregroundColor: const WidgetStatePropertyAll(Paper.cinnabarDeep),
        overlayColor: WidgetStatePropertyAll(Paper.shadow.withValues(alpha: 0.06)),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontFamily: Paper.serif, fontWeight: FontWeight.w700, letterSpacing: 0.6),
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Paper.cinnabarDeep : Paper.ink,
        ),
        overlayColor: WidgetStatePropertyAll(Paper.shadow.withValues(alpha: 0.07)),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Paper.cinnabarDeep,
      foregroundColor: Paper.core,
      elevation: 2,
      highlightElevation: 0,
      shape: sheetShape,
    ),
    cardTheme: const CardThemeData(
      color: Paper.pageLight,
      surfaceTintColor: Color(0x00000000),
      shadowColor: Paper.shadow,
      elevation: 1.5,
      shape: sheetShape,
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: Paper.inkSoft,
      textColor: Paper.ink,
      titleTextStyle: TextStyle(fontFamily: Paper.serif, fontSize: 16, color: Paper.ink, fontWeight: FontWeight.w500),
      subtitleTextStyle: TextStyle(fontFamily: Paper.serif, fontSize: 13.5, color: Color(0xFF6A4A36), height: 1.35),
    ),
    dividerTheme: DividerThemeData(color: Paper.inkFaint.withValues(alpha: 0.35), thickness: 1, space: 1),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Paper.page,
      surfaceTintColor: Color(0x00000000),
      modalBackgroundColor: Paper.page,
      dragHandleColor: Paper.inkFaint,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        side: cutSide,
        borderRadius: BorderRadius.only(topLeft: Radius.circular(8), topRight: Radius.circular(6)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Paper.pageLight,
      surfaceTintColor: const Color(0x00000000),
      shadowColor: Paper.shadow,
      elevation: 6,
      shape: sheetShape,
      titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: Paper.ink),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Paper.pageLight,
      surfaceTintColor: const Color(0x00000000),
      shadowColor: Paper.shadow,
      elevation: 4,
      shape: sheetShape,
      textStyle: const TextStyle(fontFamily: Paper.serif, fontSize: 15, color: Paper.ink),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Paper.ink,
      contentTextStyle: TextStyle(fontFamily: Paper.serif, color: Paper.core, fontSize: 14.5),
      actionTextColor: Paper.gold,
      behavior: SnackBarBehavior.floating,
      shape: sheetShape,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Paper.pageLight,
      selectedColor: Paper.cinnabarDeep,
      checkmarkColor: Paper.core,
      side: cutSide,
      shape: sheetShape,
      labelStyle: const TextStyle(fontFamily: Paper.serif, color: Paper.ink),
      secondaryLabelStyle: const TextStyle(fontFamily: Paper.serif, color: Paper.core),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: Paper.cinnabar,
      inactiveTrackColor: Color(0xFFD9C49C),
      thumbColor: Paper.cinnabarDeep,
      overlayColor: Color(0x1F9C3122),
      valueIndicatorColor: Paper.ink,
      valueIndicatorTextStyle: TextStyle(fontFamily: Paper.serif, color: Paper.core),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Paper.core : Paper.edge),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Paper.cinnabarDeep : Paper.pageDeep,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Color(0xB34A2618)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: Paper.cinnabar,
      linearTrackColor: Color(0xFFD9C49C),
      circularTrackColor: Color(0x00000000),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Paper.pageLight,
      border: OutlineInputBorder(borderSide: cutSide, borderRadius: BorderRadius.all(Radius.circular(4))),
      enabledBorder: OutlineInputBorder(borderSide: cutSide, borderRadius: BorderRadius.all(Radius.circular(4))),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: Paper.cinnabarDeep, width: 1.6),
        borderRadius: BorderRadius.all(Radius.circular(4)),
      ),
      hintStyle: TextStyle(fontFamily: Paper.serif, color: Color(0xFF9C7F62)),
    ),
    drawerTheme: const DrawerThemeData(
      backgroundColor: Paper.page,
      surfaceTintColor: Color(0x00000000),
      shape: RoundedRectangleBorder(
        side: cutSide,
        borderRadius: BorderRadius.only(topRight: Radius.circular(6), bottomRight: Radius.circular(4)),
      ),
    ),
    badgeTheme: const BadgeThemeData(backgroundColor: Paper.cinnabar, textColor: Paper.core),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Paper.cinnabarDeep : Paper.pageLight,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Paper.core : Paper.ink,
        ),
        side: const WidgetStatePropertyAll(cutSide),
        textStyle: const WidgetStatePropertyAll(TextStyle(fontFamily: Paper.serif, fontWeight: FontWeight.w600)),
      ),
    ),
  );
}

/// Chuyển trang như một tờ giấy trượt lên từ dưới, hơi nghiêng lúc đầu, đổ
/// một dải bóng nâu trước mép đầu lên trang cũ. Mỗi trang được dán lên nền
/// giấy gạo ở đây (scaffold trong suốt).
class PaperSheetTransitionsBuilder extends PageTransitionsBuilder {
  const PaperSheetTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 420);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _PaperSheetTransition(
    animation: animation,
    child: PaperBackground(child: child),
  );
}

class _PaperSheetTransition extends StatelessWidget {
  const _PaperSheetTransition({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeInOutCubic);
    return AnimatedBuilder(
      animation: curved,
      child: child,
      builder: (context, child) {
        final v = curved.value;
        if (v >= 1) return child!;
        final h = MediaQuery.sizeOf(context).height;
        final d = 1 - v;
        return Transform.translate(
          offset: Offset(0, d * h * 1.02),
          child: Transform.rotate(
            angle: -0.05 * d,
            alignment: Alignment.bottomLeft,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Dải bóng trước mép trên của tờ giấy, nhạt dần khi đã phủ kín.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: h,
                  height: h * 0.18,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            const Color(0xFF120A05).withValues(alpha: 0.42 * d.clamp(0.3, 1)),
                            const Color(0x00120A05),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                child!,
              ],
            ),
          ),
        );
      },
    );
  }
}
