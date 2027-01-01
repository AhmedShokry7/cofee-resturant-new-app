import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/services/shared_pref.dart';

import 'typography.dart';

/// Owns the customer's chosen font family and persists it on-device.
///
/// Mirrors [ThemeModeCubit]: loads the saved preference at startup via
/// [SharedPref], updates [AppFontFamily.current] before emitting, and lets
/// [MyApp] rebuild `ThemeData` and [ThemeRebuild] across the tree.
class FontFamilyCubit extends Cubit<CustomerFontFamily> {
  FontFamilyCubit({CustomerFontFamily? initialFont})
    : super(initialFont ?? AppFontFamily.current) {
    if (initialFont == null) {
      _load();
    } else {
      AppFontFamily.setFont(initialFont);
    }
  }

  static const String _key = 'customer_font_family';

  Future<void> _load() async {
    final saved = await SharedPref.getValue(key: _key);
    if (isClosed || saved == null) return;
    final font = CustomerFontFamily.fromName(saved);
    AppFontFamily.setFont(font);
    emit(font);
  }

  Future<void> setFont(CustomerFontFamily font) async {
    if (state == font && AppFontFamily.current == font) return;
    AppFontFamily.setFont(font);
    emit(font);
    await SharedPref.setValue(key: _key, value: font.name);
  }
}
