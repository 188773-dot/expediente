import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import 'package:expediente/dominio/formatos.dart';
import 'package:expediente/dominio/jornada.dart';

/// O que o widget da tela inicial mostra. Montado em Dart puro (testável) e enviado como texto.
@immutable
final class DadosWidget {
  const DadosWidget({
    required this.titulo,
    required this.detalhe,
    required this.trabalhadoMs,
    required this.contando,
    required this.salvoEm,
  });

  /// Ex.: "Trabalhando", "No intervalo", "Expediente encerrado", "Sem batidas hoje".
  final String titulo;

  /// Ex.: "Fecha às 17h48", "Intervalo até 13h05".
  final String detalhe;

  /// Tempo trabalhado até [salvoEm], em milissegundos (base do cronômetro nativo).
  final int trabalhadoMs;

  /// Se o cronômetro deve continuar andando sozinho no widget.
  final bool contando;

  final DateTime salvoEm;

  Map<String, String> toMap() => {
        'titulo': titulo,
        'detalhe': detalhe,
        'trabalhadoMs': '$trabalhadoMs',
        'contando': '$contando',
        'salvoEmMs': '${salvoEm.millisecondsSinceEpoch}',
      };

  @override
  bool operator ==(Object other) =>
      other is DadosWidget &&
      other.titulo == titulo &&
      other.detalhe == detalhe &&
      other.contando == contando &&
      // O tempo trabalhado só importa se o cronômetro está parado; andando, o widget calcula.
      (contando || other.trabalhadoMs == trabalhadoMs);

  @override
  int get hashCode => Object.hash(titulo, detalhe, contando);
}

/// Monta os dados do widget a partir do resumo do dia.
DadosWidget dadosDoWidget(ResumoDia resumo, DateTime agora, {required int intervaloExigido}) {
  final batidas = resumo.batidas;
  final trabalhado = tempoTrabalhado(batidas, agora);
  final (titulo, detalhe) = switch (resumo) {
    ResumoDia(temBatidas: false, previsto: 0) => ('Folga hoje', 'Bom descanso'),
    ResumoDia(temBatidas: false) => ('Sem batidas hoje', 'Toque para registrar a entrada'),
    ResumoDia(emIntervalo: true) => (
        'No intervalo',
        'Intervalo até ${formatarHorario(batidas.last.momento.add(Duration(minutes: intervaloExigido)))}',
      ),
    ResumoDia(emAndamento: true, :final fechamentoPrevisto?) => (
        'Trabalhando',
        'Jornada fecha às ${formatarHorario(fechamentoPrevisto)}',
      ),
    ResumoDia(emAndamento: true) => ('Trabalhando', 'Jornada cumprida'),
    ResumoDia(:final saldo) => ('Expediente encerrado', 'Saldo do dia: ${formatarSaldo(saldo)}'),
  };
  return DadosWidget(
    titulo: titulo,
    detalhe: detalhe,
    trabalhadoMs: trabalhado.inMilliseconds,
    contando: resumo.emAndamento,
    salvoEm: agora,
  );
}

abstract interface class WidgetTelaInicial {
  Future<void> atualizar(DadosWidget dados);

  /// Se o app foi aberto pelo toque no widget.
  Future<bool> abertoPeloWidget();

  /// Toques no widget com o app já aberto.
  Stream<void> get toques;
}

final class WidgetTelaInicialNativo implements WidgetTelaInicial {
  static const _androidQualificado = 'br.edu.upf.expediente.ExpedienteWidgetProvider';
  static const _ios = 'ExpedienteWidget';
  static const _grupoIos = 'group.br.edu.upf.expediente';

  DadosWidget? _ultimo;

  Future<void> iniciar() async {
    if (defaultTargetPlatform == TargetPlatform.iOS) await HomeWidget.setAppGroupId(_grupoIos);
  }

  @override
  Future<void> atualizar(DadosWidget dados) async {
    if (dados == _ultimo) return; // nada visível mudou
    _ultimo = dados;
    try {
      for (final MapEntry(:key, :value) in dados.toMap().entries) {
        await HomeWidget.saveWidgetData<String>(key, value);
      }
      await HomeWidget.updateWidget(qualifiedAndroidName: _androidQualificado, iOSName: _ios);
    } on Object catch (e) {
      // Sem widget adicionado (ou no iOS sem a extensão configurada), não há o que atualizar.
      debugPrint('Widget não atualizado: $e');
    }
  }

  @override
  Future<bool> abertoPeloWidget() async {
    try {
      return await HomeWidget.initiallyLaunchedFromHomeWidget() != null;
    } on Object {
      return false;
    }
  }

  @override
  Stream<void> get toques => HomeWidget.widgetClicked.where((uri) => uri != null);
}

final class WidgetEmMemoria implements WidgetTelaInicial {
  DadosWidget? ultimo;

  @override
  Future<void> atualizar(DadosWidget dados) async => ultimo = dados;

  @override
  Future<bool> abertoPeloWidget() async => false;

  @override
  Stream<void> get toques => const Stream.empty();
}
