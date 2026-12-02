import 'package:flutter/material.dart';

import 'package:expediente/dominio/perfil.dart';

/// Cores da marca: paleta "verde-água e terracota". Cada aba tem a sua cor, para o app ficar vivo
/// e para a pessoa saber onde está só de bater o olho.
abstract final class Marca {
  static const verdeAgua = Color(0xFF2A9D8F);
  static const petroleo = Color(0xFF264653);
  static const terracota = Color(0xFFE76F51);

  /// Terracota um pouco mais escura, para texto branco em botões ter contraste.
  static const terracotaForte = Color(0xFFD45A3C);
  static const azul = Color(0xFF457B9D);
  static const lavanda = Color(0xFF8E7DBE);
  static const verde = Color(0xFF52A675);
  static const areia = Color(0xFFE9A03B);
}

/// As cinco abas e a cor de cada uma.
enum AbaApp {
  hoje(Marca.verdeAgua),
  historico(Marca.azul),
  graficos(Marca.lavanda),
  dinheiro(Marca.verde),
  direitos(Marca.areia);

  const AbaApp(this.cor);
  final Color cor;
}

ThemeData _tema(Brightness brilho) {
  final cores = ColorScheme.fromSeed(seedColor: Marca.verdeAgua, brightness: brilho);
  final claro = brilho == Brightness.light;
  // Tipografia padrão da plataforma (Roboto no Android, a do sistema no iPhone).
  final texto = ThemeData(brightness: brilho, useMaterial3: true).textTheme;
  return ThemeData(
    colorScheme: cores,
    useMaterial3: true,
    visualDensity: VisualDensity.standard,
    scaffoldBackgroundColor: claro ? const Color(0xFFF5F7F6) : cores.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: claro ? const Color(0xFFF5F7F6) : cores.surface,
      scrolledUnderElevation: 0,
      titleTextStyle: texto.titleLarge?.copyWith(fontSize: 22, fontWeight: FontWeight.w600, color: cores.onSurface),
    ),
    cardTheme: CardThemeData(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      color: claro ? Colors.white : cores.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: cores.outlineVariant.withValues(alpha: 0.5)),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Marca.terracotaForte,
      foregroundColor: Colors.white,
    ),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    expansionTileTheme: const ExpansionTileThemeData(shape: Border(), collapsedShape: Border()),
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

  Color get positivo => _claro ? const Color(0xFF2E8B57) : const Color(0xFF7BD88F);
  Color get negativo => _claro ? const Color(0xFFC0392B) : const Color(0xFFF2B8B5);
  Color get atencao => _claro ? const Color(0xFFB7791F) : const Color(0xFFFFCC80);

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

/// Largura a partir da qual a tela é "larga" (tablet ou janela grande), seguindo as faixas do
/// Material Design: até 600 dp é compacta (celular).
const larguraTelaLarga = 600.0;

/// Largura máxima do conteúdo: em telas largas, os cartões ficam numa coluna central em vez de
/// esticar de ponta a ponta.
const larguraMaximaConteudo = 720.0;
