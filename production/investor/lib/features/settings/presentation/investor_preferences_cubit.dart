import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _themeModeKey = 'investor_theme_mode';
const _hideBalanceByDefaultKey = 'investor_hide_balance_by_default';

@immutable
class InvestorPreferences {
  const InvestorPreferences({
    this.themeMode = ThemeMode.light,
    this.hideBalanceByDefault = false,
  });

  final ThemeMode themeMode;
  final bool hideBalanceByDefault;

  InvestorPreferences copyWith({
    ThemeMode? themeMode,
    bool? hideBalanceByDefault,
  }) => InvestorPreferences(
    themeMode: themeMode ?? this.themeMode,
    hideBalanceByDefault: hideBalanceByDefault ?? this.hideBalanceByDefault,
  );

  @override
  bool operator ==(Object other) =>
      other is InvestorPreferences &&
      other.themeMode == themeMode &&
      other.hideBalanceByDefault == hideBalanceByDefault;

  @override
  int get hashCode => Object.hash(themeMode, hideBalanceByDefault);
}

class InvestorPreferencesCubit extends Cubit<InvestorPreferences> {
  InvestorPreferencesCubit([this._prefs])
    : super(
        InvestorPreferences(
          themeMode: _prefs?.getString(_themeModeKey) == 'dark'
              ? ThemeMode.dark
              : ThemeMode.light,
          hideBalanceByDefault:
              _prefs?.getBool(_hideBalanceByDefaultKey) ?? false,
        ),
      );

  final SharedPreferences? _prefs;

  void setThemeMode(ThemeMode mode) {
    final normalized = mode == ThemeMode.dark
        ? ThemeMode.dark
        : ThemeMode.light;
    if (state.themeMode == normalized) return;
    emit(state.copyWith(themeMode: normalized));
    unawaited(
      _prefs?.setString(
        _themeModeKey,
        normalized == ThemeMode.dark ? 'dark' : 'light',
      ),
    );
  }

  void setHideBalanceByDefault(bool hide) {
    if (state.hideBalanceByDefault == hide) return;
    emit(state.copyWith(hideBalanceByDefault: hide));
    unawaited(_prefs?.setBool(_hideBalanceByDefaultKey, hide));
  }
}
