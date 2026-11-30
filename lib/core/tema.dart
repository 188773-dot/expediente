import 'package:flutter/material.dart';

import 'package:expediente/dominio/perfil.dart';

const _semente = Color(0xFF2E5E8C); // azul "crachá"

ThemeData _tema(Brightness brilho) {
  final cores = ColorScheme.fromSeed(seedColor: _semente, brightness: brilho);
  return ThemeData(
    colorScheme: cores,
    useMaterial3: true,
    visualDensity: VisualDensity.standard,
    cardTheme: const CardThemeData(margin: EdgeInsets.zero, clipBehavior: Clip.antiAlias),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

final temaClaro = _tema(Brightness.light);
final temaEscuro = _tema(Brightness.dark);

ThemeMode modoDoTema(PreferenciaTema preferencia) => switch (preferencia) {
      .sistema => ThemeMode.system,
      .claro => ThemeMode.light,
      .escuro => ThemeMode.dark,
    };

/// Cores com significado (saldo positivo/negativo, alerta), ajustadas ao claro e ao escuro.
extension CoresSemanticas on ColorScheme {
  bool get _claro => brightness == Brightness.light;

  Color get positivo => _claro ? const Color(0xFF1B7F3B) : const Color(0xFF7BD88F);
  Color get negativo => _claro ? const Color(0xFFB3261E) : const Color(0xFFF2B8B5);
  Color get atencao => _claro ? const Color(0xFF8A5A00) : const Color(0xFFFFCC80);

  /// Verde para saldo positivo, vermelho para negativo, neutro para zero.
  Color doSaldo(int minutos) => switch (minutos) {
        > 0 => positivo,
        < 0 => negativo,
        _ => onSurfaceVariant,
      };
}

/// Espaçamentos padrão (múltiplos de 4).
abstract final class Espaco {
  static const p = 8.0;
  static const m = 16.0;
  static const g = 24.0;
}
