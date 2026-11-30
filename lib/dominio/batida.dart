import 'package:flutter/foundation.dart';

/// Como a batida entrou no app.
enum OrigemBatida {
  rostoVerificado('Rosto verificado'),
  semVerificacao('Sem verificação'),
  inclusaoManual('Incluída manualmente');

  const OrigemBatida(this.rotulo);
  final String rotulo;
}

/// O papel de cada batida na jornada. Não é guardado: é deduzido pela posição da batida no dia.
enum TipoBatida {
  entrada('Entrada'),
  saidaIntervalo('Saída para intervalo'),
  retornoIntervalo('Retorno do intervalo'),
  saida('Saída');

  const TipoBatida(this.rotulo);
  final String rotulo;
}

/// Uma correção feita pelo próprio usuário. Sempre tem justificativa e nunca apaga o registro
/// original: os ajustes se acumulam, e o último vale.
@immutable
final class AjusteBatida {
  const AjusteBatida({
    required this.feitoEm,
    required this.justificativa,
    this.novoMomento,
    this.desconsiderar = false,
  });

  /// Quando o ajuste foi feito.
  final DateTime feitoEm;

  /// O horário corrigido. `null` quando o ajuste só desconsidera (ou volta a considerar) a batida.
  final DateTime? novoMomento;

  /// `true`: a batida deixa de contar (ex.: batida duplicada). O registro continua no histórico.
  final bool desconsiderar;

  final String justificativa;

  Map<String, Object?> toJson() => {
        'feitoEm': feitoEm.toIso8601String(),
        'novoMomento': novoMomento?.toIso8601String(),
        'desconsiderar': desconsiderar,
        'justificativa': justificativa,
      };

  factory AjusteBatida.fromJson(Map<String, Object?> json) {
    if (json case {'feitoEm': final String feitoEm, 'justificativa': final String justificativa}) {
      return AjusteBatida(
        feitoEm: DateTime.parse(feitoEm),
        justificativa: justificativa,
        novoMomento: switch (json['novoMomento']) {
          final String s => DateTime.parse(s),
          _ => null,
        },
        desconsiderar: json['desconsiderar'] == true,
      );
    }
    throw FormatException('Ajuste de batida inválido: $json');
  }

  @override
  bool operator ==(Object other) =>
      other is AjusteBatida &&
      other.feitoEm == feitoEm &&
      other.novoMomento == novoMomento &&
      other.desconsiderar == desconsiderar &&
      other.justificativa == justificativa;

  @override
  int get hashCode => Object.hash(feitoEm, novoMomento, desconsiderar, justificativa);
}

/// Uma batida de ponto.
@immutable
final class Batida {
  const Batida({
    required this.id,
    required this.registradaEm,
    required this.origem,
    this.justificativaInclusao,
    this.ajustes = const [],
  });

  final String id;

  /// O horário em que a batida foi registrada (ou o informado, se foi incluída à mão).
  /// Nunca muda depois de gravado.
  final DateTime registradaEm;

  final OrigemBatida origem;

  /// Obrigatória quando [origem] é [OrigemBatida.inclusaoManual].
  final String? justificativaInclusao;

  /// Histórico de correções, do mais antigo ao mais recente.
  final List<AjusteBatida> ajustes;

  /// O horário que vale para os cálculos: o do último ajuste com horário, ou o registrado.
  DateTime get momento {
    for (final ajuste in ajustes.reversed) {
      if (ajuste.novoMomento case final novo?) return novo;
    }
    return registradaEm;
  }

  /// Uma batida desconsiderada continua no histórico, mas não entra nas contas.
  bool get desconsiderada => ajustes.lastOrNull?.desconsiderar ?? false;

  bool get foiAjustada => ajustes.isNotEmpty;

  bool get verificada => origem == OrigemBatida.rostoVerificado;

  Batida comAjuste(AjusteBatida ajuste) => Batida(
        id: id,
        registradaEm: registradaEm,
        origem: origem,
        justificativaInclusao: justificativaInclusao,
        ajustes: [...ajustes, ajuste],
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'registradaEm': registradaEm.toIso8601String(),
        'origem': origem.name,
        'justificativaInclusao': justificativaInclusao,
        'ajustes': [for (final a in ajustes) a.toJson()],
      };

  factory Batida.fromJson(Map<String, Object?> json) {
    if (json case {'id': final String id, 'registradaEm': final String registradaEm}) {
      return Batida(
        id: id,
        registradaEm: DateTime.parse(registradaEm),
        origem: OrigemBatida.values.asNameMap()[json['origem']] ?? OrigemBatida.semVerificacao,
        justificativaInclusao: json['justificativaInclusao'] as String?,
        ajustes: switch (json['ajustes']) {
          final List<Object?> lista => [
              for (final a in lista)
                if (a case final Map<String, Object?> m) AjusteBatida.fromJson(m),
            ],
          _ => const [],
        },
      );
    }
    throw FormatException('Batida inválida: $json');
  }

  @override
  bool operator ==(Object other) =>
      other is Batida &&
      other.id == id &&
      other.registradaEm == registradaEm &&
      other.origem == origem &&
      other.justificativaInclusao == justificativaInclusao &&
      listEquals(other.ajustes, ajustes);

  @override
  int get hashCode => Object.hash(id, registradaEm, origem, justificativaInclusao, Object.hashAll(ajustes));

  @override
  String toString() => 'Batida($id, $momento${desconsiderada ? ', desconsiderada' : ''})';
}
