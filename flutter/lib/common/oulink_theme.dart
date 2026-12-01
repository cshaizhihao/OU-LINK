import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../common.dart';
import '../models/platform_model.dart';

class OuLinkPaletteSpec {
  final String id;
  final String name;
  final Color swatch;

  final Color darkBg;
  final Color darkBgEnd;
  final Color darkSurface;
  final Color darkSubtle;
  final Color darkBorder;
  final Color darkText;
  final Color darkTextMuted;
  final Color darkAccent;
  final Color darkOnAccent;

  final Color lightBg;
  final Color lightBgEnd;
  final Color lightSurface;
  final Color lightSubtle;
  final Color lightBorder;
  final Color lightText;
  final Color lightTextMuted;
  final Color lightAccent;
  final Color lightOnAccent;

  const OuLinkPaletteSpec({
    required this.id,
    required this.name,
    required this.swatch,
    required this.darkBg,
    required this.darkBgEnd,
    required this.darkSurface,
    required this.darkSubtle,
    required this.darkBorder,
    required this.darkText,
    required this.darkTextMuted,
    required this.darkAccent,
    required this.darkOnAccent,
    required this.lightBg,
    required this.lightBgEnd,
    required this.lightSurface,
    required this.lightSubtle,
    required this.lightBorder,
    required this.lightText,
    required this.lightTextMuted,
    required this.lightAccent,
    required this.lightOnAccent,
  });
}

class OuLinkColors {
  final String id;
  final String name;
  final bool isDark;
  final Color bg;
  final Color bgEnd;
  final Color surface;
  final Color subtle;
  final Color border;
  final Color text;
  final Color textMuted;
  final Color accent;
  final Color onAccent;

  const OuLinkColors({
    required this.id,
    required this.name,
    required this.isDark,
    required this.bg,
    required this.bgEnd,
    required this.surface,
    required this.subtle,
    required this.border,
    required this.text,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
  });

  List<BoxShadow> get cardShadow => isDark
      ? [
          BoxShadow(
            color: Colors.black.withOpacity(0.32),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ]
      : [
          BoxShadow(
            color: Colors.black.withOpacity(0.045),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ];
}

class OuLinkThemeController {
  static const String _kStorageKey = 'oulink_palette_v2';

  static const List<OuLinkPaletteSpec> palettes = [
    // 1. 白瓷曜石 (Apple Studio / Things 3 / Linear Monochrome)
    OuLinkPaletteSpec(
      id: 'studio_porcelain',
      name: '白瓷曜石',
      swatch: Color(0xFF27272A),
      darkBg: Color(0xFF141416),
      darkBgEnd: Color(0xFF101012),
      darkSurface: Color(0xFF1E1E22),
      darkSubtle: Color(0xFF151518),
      darkBorder: Color(0xFF2C2C32),
      darkText: Color(0xFFF5F5F7),
      darkTextMuted: Color(0xFF8E8E93),
      darkAccent: Color(0xFFF5F5F7),
      darkOnAccent: Color(0xFF141416),
      lightBg: Color(0xFFF5F5F7),
      lightBgEnd: Color(0xFFECECF0),
      lightSurface: Color(0xFFFFFFFF),
      lightSubtle: Color(0xFFF3F3F6),
      lightBorder: Color(0xFFE5E5EA),
      lightText: Color(0xFF1D1D1F),
      lightTextMuted: Color(0xFF86868B),
      lightAccent: Color(0xFF1D1D1F),
      lightOnAccent: Color(0xFFFFFFFF),
    ),
    // 2. 奶牛珊瑚 (呼应猫咪粉鼻 · Craft / Arc 暖白珊瑚)
    OuLinkPaletteSpec(
      id: 'tuxedo_coral',
      name: '奶牛珊瑚',
      swatch: Color(0xFFE05246),
      darkBg: Color(0xFF161517),
      darkBgEnd: Color(0xFF121113),
      darkSurface: Color(0xFF201E22),
      darkSubtle: Color(0xFF171619),
      darkBorder: Color(0xFF302D34),
      darkText: Color(0xFFF6F4F5),
      darkTextMuted: Color(0xFF9A949C),
      darkAccent: Color(0xFFE55A4F),
      darkOnAccent: Color(0xFFFFFFFF),
      lightBg: Color(0xFFF7F5F3),
      lightBgEnd: Color(0xFFEEEAE5),
      lightSurface: Color(0xFFFFFFFF),
      lightSubtle: Color(0xFFF3F0EC),
      lightBorder: Color(0xFFE6E1DA),
      lightText: Color(0xFF201D1D),
      lightTextMuted: Color(0xFF857D78),
      lightAccent: Color(0xFFE05246),
      lightOnAccent: Color(0xFFFFFFFF),
    ),
    // 3. 松林翡翠 (Raycast / Supabase 自然森绿)
    OuLinkPaletteSpec(
      id: 'forest_jade',
      name: '松林翡翠',
      swatch: Color(0xFF10B981),
      darkBg: Color(0xFF121614),
      darkBgEnd: Color(0xFF0E1210),
      darkSurface: Color(0xFF1B201D),
      darkSubtle: Color(0xFF141816),
      darkBorder: Color(0xFF29322D),
      darkText: Color(0xFFEDF2EF),
      darkTextMuted: Color(0xFF8B9990),
      darkAccent: Color(0xFF10B981),
      darkOnAccent: Color(0xFF0C1712),
      lightBg: Color(0xFFF2F6F4),
      lightBgEnd: Color(0xFFE8EFEA),
      lightSurface: Color(0xFFFFFFFF),
      lightSubtle: Color(0xFFEDF2EF),
      lightBorder: Color(0xFFDCE5DF),
      lightText: Color(0xFF161E19),
      lightTextMuted: Color(0xFF6B7A70),
      lightAccent: Color(0xFF0D9468),
      lightOnAccent: Color(0xFFFFFFFF),
    ),
    // 4. 暖砂陶土 (Claude / Zed 羊皮暖砂)
    OuLinkPaletteSpec(
      id: 'warm_terracotta',
      name: '暖砂陶土',
      swatch: Color(0xFFD96B38),
      darkBg: Color(0xFF171513),
      darkBgEnd: Color(0xFF12110F),
      darkSurface: Color(0xFF211E1B),
      darkSubtle: Color(0xFF181614),
      darkBorder: Color(0xFF322E29),
      darkText: Color(0xFFF5F2EC),
      darkTextMuted: Color(0xFF9C948A),
      darkAccent: Color(0xFFE07A48),
      darkOnAccent: Color(0xFFFFFFFF),
      lightBg: Color(0xFFF6F3EC),
      lightBgEnd: Color(0xFFEDE8DD),
      lightSurface: Color(0xFFFFFEFC),
      lightSubtle: Color(0xFFF1EDE4),
      lightBorder: Color(0xFFE4DDD1),
      lightText: Color(0xFF221E1A),
      lightTextMuted: Color(0xFF82796E),
      lightAccent: Color(0xFFD96B38),
      lightOnAccent: Color(0xFFFFFFFF),
    ),
  ];

  final RxString currentId = 'studio_porcelain'.obs;
  final RxBool isDarkMode = false.obs;
  bool _initialized = false;

  void ensureInitialized() {
    if (_initialized) return;
    _initialized = true;
    MyTheme.onThemeModeChanged = syncFromMode;
    try {
      final saved = bind.getLocalFlutterOption(k: _kStorageKey);
      if (saved.isNotEmpty && palettes.any((p) => p.id == saved)) {
        currentId.value = saved;
      }
      isDarkMode.value = MyTheme.currentThemeMode() == ThemeMode.dark;
    } catch (_) {}
  }

  void syncFromMode(ThemeMode mode) {
    if (mode == ThemeMode.dark) {
      isDarkMode.value = true;
    } else if (mode == ThemeMode.light) {
      isDarkMode.value = false;
    } else {
      isDarkMode.value =
          WidgetsBinding.instance.platformDispatcher.platformBrightness ==
              Brightness.dark;
    }
  }

  Future<void> selectPalette(String id) async {
    if (!palettes.any((p) => p.id == id)) return;
    currentId.value = id;
    try {
      await bind.setLocalFlutterOption(k: _kStorageKey, v: id);
    } catch (_) {}
  }

  /// 纯响应式颜色读取：同时订阅 `currentId` 与 `isDarkMode`，日夜秒切 0 延迟
  OuLinkColors get colors {
    ensureInitialized();
    return resolve(currentId.value, isDark: isDarkMode.value);
  }

  OuLinkColors colorsOf(BuildContext context) => colors;

  OuLinkColors resolve(String id, {required bool isDark}) {
    final spec = palettes.firstWhere(
      (p) => p.id == id,
      orElse: () => palettes.first,
    );
    if (isDark) {
      return OuLinkColors(
        id: spec.id,
        name: spec.name,
        isDark: true,
        bg: spec.darkBg,
        bgEnd: spec.darkBgEnd,
        surface: spec.darkSurface,
        subtle: spec.darkSubtle,
        border: spec.darkBorder,
        text: spec.darkText,
        textMuted: spec.darkTextMuted,
        accent: spec.darkAccent,
        onAccent: spec.darkOnAccent,
      );
    } else {
      return OuLinkColors(
        id: spec.id,
        name: spec.name,
        isDark: false,
        bg: spec.lightBg,
        bgEnd: spec.lightBgEnd,
        surface: spec.lightSurface,
        subtle: spec.lightSubtle,
        border: spec.lightBorder,
        text: spec.lightText,
        textMuted: spec.lightTextMuted,
        accent: spec.lightAccent,
        onAccent: spec.lightOnAccent,
      );
    }
  }

  Future<void> toggleBrightness() async {
    ensureInitialized();
    final nextDark = !isDarkMode.value;
    isDarkMode.value = nextDark;
    await MyTheme.changeDarkMode(nextDark ? ThemeMode.dark : ThemeMode.light);
    WidgetsBinding.instance.scheduleForcedFrame();
  }
}

final OuLinkThemeController ouTheme = OuLinkThemeController();
