import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Tabelas de INSS e IRRF usadas nas estimativas de salário, férias e 13º.
///
/// Os valores ficam em **centavos** (int): dinheiro em `double` acumula erro de arredondamento
/// (0,1 + 0,2 ≠ 0,3). As contas intermediárias usam `double` e só o resultado final é arredondado.
///
/// Os padrões abaixo são os de 2026 e podem ser editados em Ajustes quando a tabela mudar.

/// Uma faixa da tabela progressiva do INSS: a [aliquota] incide sobre a parte do salário que vai do
/// limite da faixa anterior até [ate] (em centavos). A última faixa termina no teto.
@immutable
final class FaixaInss {
  const FaixaInss({required this.ate, required this.aliquota});

  final int ate;
  final double aliquota;

  Map<String, Object?> toJson() => {'ate': ate, 'aliquota': aliquota};

  factory FaixaInss.fromJson(Map<String, Object?> json) => switch (json) {
        {'ate': final int ate, 'aliquota': final num aliquota} => FaixaInss(ate: ate, aliquota: aliquota.toDouble()),
        _ => throw FormatException('Faixa de INSS inválida: $json'),
      };

  @override
  bool operator ==(Object other) => other is FaixaInss && other.ate == ate && other.aliquota == aliquota;

  @override
  int get hashCode => Object.hash(ate, aliquota);
}

@immutable
final class TabelaInss {
  const TabelaInss({required this.vigencia, required this.faixas});

  /// Portaria Interministerial MPS/MF nº 13/2026 (salário mínimo de R$ 1.621,00).
  static const padrao2026 = TabelaInss(
    vigencia: '2026',
    faixas: [
      FaixaInss(ate: 162100, aliquota: 7.5),
      FaixaInss(ate: 290284, aliquota: 9),
      FaixaInss(ate: 435427, aliquota: 12),
      FaixaInss(ate: 847555, aliquota: 14),
    ],
  );

  final String vigencia;
  final List<FaixaInss> faixas;

  int get teto => faixas.last.ate;

  /// Desconto do empregado sobre a [base] (em centavos), calculado faixa a faixa.
  int calcular(int base) {
    var desconto = 0.0;
    var inicioFaixa = 0;
    for (final faixa in faixas) {
      if (base <= inicioFaixa) break;
      final parteNaFaixa = math.min(base, faixa.ate) - inicioFaixa;
      desconto += parteNaFaixa * faixa.aliquota / 100;
      inicioFaixa = faixa.ate;
    }
    return desconto.round();
  }

  Map<String, Object?> toJson() => {
        'vigencia': vigencia,
        'faixas': [for (final f in faixas) f.toJson()],
      };

  factory TabelaInss.fromJson(Map<String, Object?> json) {
    if (json case {'vigencia': final String vigencia, 'faixas': final List<Object?> faixas}) {
      return TabelaInss(
        vigencia: vigencia,
        faixas: [
          for (final f in faixas)
            if (f case final Map<String, Object?> m) FaixaInss.fromJson(m),
        ],
      );
    }
    throw FormatException('Tabela de INSS inválida: $json');
  }

  @override
  bool operator ==(Object other) =>
      other is TabelaInss && other.vigencia == vigencia && listEquals(other.faixas, faixas);

  @override
  int get hashCode => Object.hash(vigencia, Object.hashAll(faixas));
}

/// Uma faixa da tabela progressiva mensal do IRRF. [ate] `null` = sem limite (última faixa).
@immutable
final class FaixaIrrf {
  const FaixaIrrf({required this.ate, required this.aliquota, required this.parcelaADeduzir});

  final int? ate;
  final double aliquota;
  final int parcelaADeduzir;

  Map<String, Object?> toJson() => {'ate': ate, 'aliquota': aliquota, 'parcelaADeduzir': parcelaADeduzir};

  factory FaixaIrrf.fromJson(Map<String, Object?> json) => switch (json) {
        {'aliquota': final num aliquota, 'parcelaADeduzir': final int parcela} => FaixaIrrf(
            ate: json['ate'] as int?,
            aliquota: aliquota.toDouble(),
            parcelaADeduzir: parcela,
          ),
        _ => throw FormatException('Faixa de IRRF inválida: $json'),
      };

  @override
  bool operator ==(Object other) =>
      other is FaixaIrrf &&
      other.ate == ate &&
      other.aliquota == aliquota &&
      other.parcelaADeduzir == parcelaADeduzir;

  @override
  int get hashCode => Object.hash(ate, aliquota, parcelaADeduzir);
}

/// O detalhamento do IRRF, para a tela mostrar de onde veio o valor.
typedef CalculoIrrf = ({
  int base,
  int deducao,
  bool usouDescontoSimplificado,
  double aliquota,
  int impostoAntesDaReducao,
  int reducao,
  int imposto,
});

@immutable
final class TabelaIrrf {
  const TabelaIrrf({
    required this.vigencia,
    required this.faixas,
    required this.deducaoPorDependente,
    required this.descontoSimplificado,
    required this.limiteIsencao,
    required this.limiteReducao,
    required this.constanteReducao,
    required this.fatorReducao,
  });

  /// Tabela progressiva mensal (vigente desde maio/2025) com o redutor da Lei 15.270/2025:
  /// imposto zero até R$ 5.000,00 e redução decrescente até R$ 7.350,00.
  static const padrao2026 = TabelaIrrf(
    vigencia: '2026',
    faixas: [
      FaixaIrrf(ate: 242880, aliquota: 0, parcelaADeduzir: 0),
      FaixaIrrf(ate: 282665, aliquota: 7.5, parcelaADeduzir: 18216),
      FaixaIrrf(ate: 375105, aliquota: 15, parcelaADeduzir: 39416),
      FaixaIrrf(ate: 466468, aliquota: 22.5, parcelaADeduzir: 67549),
      FaixaIrrf(ate: null, aliquota: 27.5, parcelaADeduzir: 90873),
    ],
    deducaoPorDependente: 18959,
    descontoSimplificado: 60720,
    limiteIsencao: 500000,
    limiteReducao: 735000,
    constanteReducao: 97862,
    fatorReducao: 0.133145,
  );

  final String vigencia;
  final List<FaixaIrrf> faixas;
  final int deducaoPorDependente;

  /// Desconto simplificado mensal: substitui as deduções legais quando for mais vantajoso.
  final int descontoSimplificado;

  /// Até este rendimento tributável mensal, o redutor zera o imposto.
  final int limiteIsencao;

  /// Acima deste rendimento não há redução.
  final int limiteReducao;

  /// Redução entre os dois limites: [constanteReducao] − [fatorReducao] × rendimento.
  final int constanteReducao;
  final double fatorReducao;

  /// IRRF sobre um [rendimento] tributável (em centavos), já descontado o INSS e os dependentes.
  CalculoIrrf calcular({required int rendimento, required int inss, int dependentes = 0}) {
    final deducoesLegais = inss + dependentes * deducaoPorDependente;
    final simplificado = descontoSimplificado > deducoesLegais;
    final deducao = simplificado ? descontoSimplificado : deducoesLegais;
    final base = math.max(0, rendimento - deducao);

    final faixa = faixas.firstWhere(
      (f) => switch (f.ate) {
        null => true,
        final ate => base <= ate,
      },
      orElse: () => faixas.last,
    );
    final bruto = math.max(0.0, base * faixa.aliquota / 100 - faixa.parcelaADeduzir).round();

    // Lei 15.270/2025: o redutor incide sobre o imposto calculado pela tabela.
    final reducao = switch (rendimento) {
      final r when r <= limiteIsencao => bruto,
      final r when r <= limiteReducao => math.min(bruto, math.max(0.0, constanteReducao - fatorReducao * r).round()),
      _ => 0,
    };

    return (
      base: base,
      deducao: deducao,
      usouDescontoSimplificado: simplificado,
      aliquota: faixa.aliquota,
      impostoAntesDaReducao: bruto,
      reducao: reducao,
      imposto: bruto - reducao,
    );
  }

  TabelaIrrf copyWith({
    String? vigencia,
    List<FaixaIrrf>? faixas,
    int? deducaoPorDependente,
    int? descontoSimplificado,
    int? limiteIsencao,
    int? limiteReducao,
    int? constanteReducao,
    double? fatorReducao,
  }) =>
      TabelaIrrf(
        vigencia: vigencia ?? this.vigencia,
        faixas: faixas ?? this.faixas,
        deducaoPorDependente: deducaoPorDependente ?? this.deducaoPorDependente,
        descontoSimplificado: descontoSimplificado ?? this.descontoSimplificado,
        limiteIsencao: limiteIsencao ?? this.limiteIsencao,
        limiteReducao: limiteReducao ?? this.limiteReducao,
        constanteReducao: constanteReducao ?? this.constanteReducao,
        fatorReducao: fatorReducao ?? this.fatorReducao,
      );

  Map<String, Object?> toJson() => {
        'vigencia': vigencia,
        'faixas': [for (final f in faixas) f.toJson()],
        'deducaoPorDependente': deducaoPorDependente,
        'descontoSimplificado': descontoSimplificado,
        'limiteIsencao': limiteIsencao,
        'limiteReducao': limiteReducao,
        'constanteReducao': constanteReducao,
        'fatorReducao': fatorReducao,
      };

  factory TabelaIrrf.fromJson(Map<String, Object?> json) {
    if (json
        case {
          'vigencia': final String vigencia,
          'faixas': final List<Object?> faixas,
          'deducaoPorDependente': final int dependente,
          'descontoSimplificado': final int simplificado,
          'limiteIsencao': final int isencao,
          'limiteReducao': final int limite,
          'constanteReducao': final int constante,
          'fatorReducao': final num fator,
        }) {
      return TabelaIrrf(
        vigencia: vigencia,
        faixas: [
          for (final f in faixas)
            if (f case final Map<String, Object?> m) FaixaIrrf.fromJson(m),
        ],
        deducaoPorDependente: dependente,
        descontoSimplificado: simplificado,
        limiteIsencao: isencao,
        limiteReducao: limite,
        constanteReducao: constante,
        fatorReducao: fator.toDouble(),
      );
    }
    throw FormatException('Tabela de IRRF inválida: $json');
  }

  @override
  bool operator ==(Object other) =>
      other is TabelaIrrf &&
      other.vigencia == vigencia &&
      listEquals(other.faixas, faixas) &&
      other.deducaoPorDependente == deducaoPorDependente &&
      other.descontoSimplificado == descontoSimplificado &&
      other.limiteIsencao == limiteIsencao &&
      other.limiteReducao == limiteReducao &&
      other.constanteReducao == constanteReducao &&
      other.fatorReducao == fatorReducao;

  @override
  int get hashCode => Object.hash(
        vigencia,
        Object.hashAll(faixas),
        deducaoPorDependente,
        descontoSimplificado,
        limiteIsencao,
        limiteReducao,
        constanteReducao,
        fatorReducao,
      );
}

/// Alíquota do FGTS depositado pelo empregador (Lei 8.036/90).
const aliquotaFgts = 8.0;
