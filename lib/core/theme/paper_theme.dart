import 'package:material_ui/material_ui.dart';

import '../widgets/paper/paper_surface.dart';
import 'paper_palette.dart';

/// Theme "cắt giấy Trung Hoa" cho toàn app. Các widget Material còn lại (hộp
/// thoại, menu, thanh trượt...) được chỉnh về cùng chất liệu: giấy kem mờ,
/// mép cắt nâu, bóng nâu ấm, chữ có chân, không gợn sóng (ripple). [c] chọn
/// bản sáng hoặc tối ([PaperColors.light] / [PaperColors.dark]).
ThemeData buildPaperTheme([PaperColors c = PaperColors.light]) {
  final scheme = ColorScheme(
    brightness: c.brightness,
    primary: c.cinnabarDeep,
    onPrimary: c.core,
    primaryContainer: c.cinnabarSoft,
    onPrimaryContainer: c.isDark ? c.core : c.cinnabarEdge,
    secondary: c.goldEdge,
    onSecondary: c.core,
    secondaryContainer: c.goldSoft,
    onSecondaryContainer: c.ink,
    tertiary: c.jade,
    onTertiary: c.core,
    error: c.error,
    onError: c.isDark ? c.pageDeep : c.core,
    surface: c.page,
    onSurface: c.ink,
    onSurfaceVariant: c.inkMuted,
    surfaceContainerLowest: c.pageLight,
    surfaceContainerLow: c.pageLight,
    surfaceContainer: c.page,
    surfaceContainerHigh: c.pageHigh,
    surfaceContainerHighest: c.pageDeep,
    outline: c.outline,
    outlineVariant: c.isDark ? c.track : c.edge,
    shadow: c.shadow,
    scrim: c.surround,
    inverseSurface: c.ink,
    onInverseSurface: c.page,
    inversePrimary: c.isDark ? c.cinnabarDeep : const Color(0xFFF0A08C),
    surfaceTint: const Color(0x00000000),
  );

  final base = ThemeData(colorScheme: scheme, fontFamily: Paper.serif, useMaterial3: true);
  final text = base.textTheme.apply(bodyColor: c.ink, displayColor: c.ink, fontFamily: Paper.serif);
  final cutSide = BorderSide(color: c.cutLine);
  final sheetShape = RoundedRectangleBorder(
    side: cutSide,
    borderRadius: const BorderRadius.only(
      topLeft: Radius.circular(6),
      topRight: Radius.circular(4),
      bottomRight: Radius.circular(5),
      bottomLeft: Radius.circular(3),
    ),
  );
  final serif = TextStyle(fontFamily: Paper.serif, color: c.ink);
  ButtonStyle buttonBase(Color bg, Color fg, {double elevation = 1.5}) => ButtonStyle(
    backgroundColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.disabled) ? bg.withValues(alpha: 0.4) : bg,
    ),
    foregroundColor: WidgetStatePropertyAll(fg),
    overlayColor: WidgetStatePropertyAll(c.shadow.withValues(alpha: 0.08)),
    elevation: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.pressed) || s.contains(WidgetState.disabled) ? 0 : elevation,
    ),
    shadowColor: WidgetStatePropertyAll(c.shadow),
    shape: WidgetStatePropertyAll(sheetShape),
    textStyle: const WidgetStatePropertyAll(
      TextStyle(fontFamily: Paper.serif, fontWeight: FontWeight.w600, letterSpacing: 0.6, fontSize: 14.5),
    ),
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 18, vertical: 12)),
  );

  return base.copyWith(
    extensions: [c],
    textTheme: text.copyWith(
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.3),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      bodyMedium: text.bodyMedium?.copyWith(color: c.inkSoft.withValues(alpha: 0.9), height: 1.35),
      bodySmall: text.bodySmall?.copyWith(color: c.inkMuted),
      labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.6),
    ),
    // Nền trong suốt: mỗi trang được dán lên một tờ giấy bởi hiệu ứng chuyển trang.
    scaffoldBackgroundColor: const Color(0x00000000),
    canvasColor: c.page,
    splashFactory: NoSplash.splashFactory,
    highlightColor: c.shadow.withValues(alpha: 0.06),
    hoverColor: c.shadow.withValues(alpha: 0.04),
    focusColor: c.shadow.withValues(alpha: 0.08),
    dividerColor: c.inkFaint.withValues(alpha: 0.35),
    iconTheme: IconThemeData(color: c.ink),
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
      backgroundColor: c.page,
      foregroundColor: c.ink,
      surfaceTintColor: const Color(0x00000000),
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
        color: c.ink,
        fontSize: 21,
      ),
      iconTheme: IconThemeData(color: c.ink),
      actionsIconTheme: IconThemeData(color: c.ink),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: c.cinnabar,
      unselectedLabelColor: c.inkSoft,
      labelStyle: const TextStyle(fontFamily: Paper.serif, fontWeight: FontWeight.w700, fontSize: 14.5),
      unselectedLabelStyle: const TextStyle(fontFamily: Paper.serif, fontWeight: FontWeight.w500, fontSize: 14.5),
      indicator: UnderlineTabIndicator(
        borderSide: BorderSide(color: c.cinnabar, width: 3),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
      ),
      dividerColor: const Color(0x00000000),
      overlayColor: WidgetStatePropertyAll(c.shadow.withValues(alpha: 0.05)),
    ),
    filledButtonTheme: FilledButtonThemeData(style: buttonBase(c.cinnabarDeep, c.core)),
    elevatedButtonTheme: ElevatedButtonThemeData(style: buttonBase(c.pageLight, c.ink)),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: buttonBase(c.pageLight, c.ink, elevation: 1).copyWith(side: WidgetStatePropertyAll(cutSide)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStatePropertyAll(c.isDark ? c.cinnabar : c.cinnabarDeep),
        overlayColor: WidgetStatePropertyAll(c.shadow.withValues(alpha: 0.06)),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontFamily: Paper.serif, fontWeight: FontWeight.w700, letterSpacing: 0.6),
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.cinnabar : c.ink),
        overlayColor: WidgetStatePropertyAll(c.shadow.withValues(alpha: 0.07)),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: c.cinnabarDeep,
      foregroundColor: c.core,
      elevation: 2,
      highlightElevation: 0,
      shape: sheetShape,
    ),
    cardTheme: CardThemeData(
      color: c.pageLight,
      surfaceTintColor: const Color(0x00000000),
      shadowColor: c.shadow,
      elevation: 1.5,
      shape: sheetShape,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: c.inkSoft,
      textColor: c.ink,
      titleTextStyle: serif.copyWith(fontSize: 16, fontWeight: FontWeight.w500),
      subtitleTextStyle: serif.copyWith(fontSize: 13.5, color: c.inkMuted, height: 1.35),
    ),
    dividerTheme: DividerThemeData(color: c.inkFaint.withValues(alpha: 0.35), thickness: 1, space: 1),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.page,
      surfaceTintColor: const Color(0x00000000),
      modalBackgroundColor: c.page,
      dragHandleColor: c.inkFaint,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        side: cutSide,
        borderRadius: const BorderRadius.only(topLeft: Radius.circular(8), topRight: Radius.circular(6)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.pageLight,
      surfaceTintColor: const Color(0x00000000),
      shadowColor: c.shadow,
      elevation: 6,
      shape: sheetShape,
      titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: c.ink),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.pageLight,
      surfaceTintColor: const Color(0x00000000),
      shadowColor: c.shadow,
      elevation: 4,
      shape: sheetShape,
      textStyle: serif.copyWith(fontSize: 15),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.isDark ? c.pageHigh : c.ink,
      contentTextStyle: TextStyle(fontFamily: Paper.serif, color: c.isDark ? c.ink : c.core, fontSize: 14.5),
      actionTextColor: c.gold,
      behavior: SnackBarBehavior.floating,
      shape: sheetShape,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: c.pageLight,
      selectedColor: c.cinnabarDeep,
      checkmarkColor: c.core,
      side: cutSide,
      shape: sheetShape,
      labelStyle: serif,
      secondaryLabelStyle: serif.copyWith(color: c.core),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: c.cinnabar,
      inactiveTrackColor: c.track,
      thumbColor: c.cinnabarDeep,
      overlayColor: c.cinnabarDeep.withValues(alpha: 0.12),
      valueIndicatorColor: c.isDark ? c.pageHigh : c.ink,
      valueIndicatorTextStyle: TextStyle(fontFamily: Paper.serif, color: c.isDark ? c.ink : c.core),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.core : c.outline),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.cinnabarDeep : c.pageDeep,
      ),
      trackOutlineColor: WidgetStatePropertyAll(c.cut.withValues(alpha: 0.7)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.cinnabar,
      linearTrackColor: c.track,
      circularTrackColor: const Color(0x00000000),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.pageLight,
      border: OutlineInputBorder(borderSide: cutSide, borderRadius: const BorderRadius.all(Radius.circular(4))),
      enabledBorder: OutlineInputBorder(borderSide: cutSide, borderRadius: const BorderRadius.all(Radius.circular(4))),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: c.cinnabar, width: 1.6),
        borderRadius: const BorderRadius.all(Radius.circular(4)),
      ),
      hintStyle: TextStyle(fontFamily: Paper.serif, color: c.outline),
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: c.page,
      surfaceTintColor: const Color(0x00000000),
      shape: RoundedRectangleBorder(
        side: cutSide,
        borderRadius: const BorderRadius.only(topRight: Radius.circular(6), bottomRight: Radius.circular(4)),
      ),
    ),
    badgeTheme: BadgeThemeData(backgroundColor: c.cinnabar, textColor: c.core),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.cinnabarDeep : c.pageLight,
        ),
        foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.core : c.ink),
        side: WidgetStatePropertyAll(cutSide),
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
