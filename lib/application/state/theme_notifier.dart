import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../presentation/theme/comic_theme_tokens.dart';

class ThemeState extends Equatable {
  final AppThemeMode mode;
  final ComicThemeTokens tokens;
  final bool isReady;

  const ThemeState({
    this.mode = AppThemeMode.system,
    required this.tokens,
    this.isReady = false,
  });

  ThemeState copyWith({
    AppThemeMode? mode,
    ComicThemeTokens? tokens,
    bool? isReady,
  }) {
    return ThemeState(
      mode: mode ?? this.mode,
      tokens: tokens ?? this.tokens,
      isReady: isReady ?? this.isReady,
    );
  }

  @override
  List<Object?> get props => [mode, tokens, isReady];
}

class ThemeNotifier extends Notifier<ThemeState> {
  static const String _prefKey = 'app_theme_mode';

  @override
  ThemeState build() {
    _loadTheme();
    _setupBrightnessListener();
    return ThemeState(
      mode: AppThemeMode.system,
      tokens: ComicThemeTokens.fromMode(AppThemeMode.system),
      isReady: false,
    );
  }

  void _setupBrightnessListener() {
    WidgetsBinding.instance.platformDispatcher.onPlatformBrightnessChanged =
        () {
          if (state.mode == AppThemeMode.system) {
            state = state.copyWith(
              tokens: ComicThemeTokens.fromMode(AppThemeMode.system),
            );
          }
        };
  }

  Future<void> _loadTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedMode = prefs.getString(_prefKey);

      AppThemeMode mode = AppThemeMode.system;
      if (savedMode == AppThemeMode.comicLight.name) {
        mode = AppThemeMode.comicLight;
      } else if (savedMode == AppThemeMode.barcelona.name) {
        mode = AppThemeMode.barcelona;
      } else if (savedMode == AppThemeMode.comicDark.name) {
        mode = AppThemeMode.comicDark;
      } else if (savedMode == AppThemeMode.system.name) {
        mode = AppThemeMode.system;
      }

      state = state.copyWith(
        mode: mode,
        tokens: ComicThemeTokens.fromMode(mode),
        isReady: true,
      );
    } catch (_) {
      state = state.copyWith(isReady: true);
    }
  }

  Future<void> setTheme(AppThemeMode mode) async {
    state = state.copyWith(mode: mode, tokens: ComicThemeTokens.fromMode(mode));

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, mode.name);
    } catch (_) {}
  }

  Future<void> toggleBarcelona() async {
    if (state.mode == AppThemeMode.barcelona) {
      await setTheme(AppThemeMode.system);
    } else {
      await setTheme(AppThemeMode.barcelona);
    }
  }
}
