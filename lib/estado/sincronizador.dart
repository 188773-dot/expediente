import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/jornada.dart';
import 'package:expediente/dominio/lembretes.dart';
import 'package:expediente/estado/perfil_controller.dart';
import 'package:expediente/estado/ponto_controller.dart';
import 'package:expediente/estado/relogio.dart';
import 'package:expediente/servicos/notificacoes.dart';
import 'package:expediente/servicos/widget_tela_inicial.dart';

/// Mantém os lembretes agendados e o widget da tela inicial em dia com as batidas e o perfil.
///
/// Reage a mudanças (com uma pequena espera, para juntar várias seguidas) e, a cada minuto,
/// atualiza o widget; os lembretes são replanejados quando algo muda ou quando vira o dia.
final class Sincronizador {
  Sincronizador({
    required this.ponto,
    required this.perfil,
    required this.relogio,
    required this.notificacoes,
    required this.widget,
    this.espera = const Duration(milliseconds: 400),
  }) {
    ponto.addListener(_agendarSincronizacao);
    perfil.addListener(_agendarSincronizacao);
    relogio.minuto.addListener(_minutoVirou);
  }

  final PontoController ponto;
  final PerfilController perfil;
  final Relogio relogio;
  final Notificacoes notificacoes;
  final WidgetTelaInicial widget;
  final Duration espera;

  Timer? _timer;
  DateTime? _ultimoDia;

  /// Último plano enviado ao sistema (útil para a tela de lembretes e para testes).
  List<Lembrete> planoAtual = const [];

  void _agendarSincronizacao() {
    _timer?.cancel();
    _timer = Timer(espera, () => unawaited(sincronizar()));
  }

  void _minutoVirou() {
    final agora = relogio.agora();
    if (_ultimoDia == null || !_ultimoDia!.mesmoDia(agora)) {
      _agendarSincronizacao();
    } else {
      unawaited(_atualizarWidget(agora));
    }
  }

  Future<void> sincronizar() async {
    final agora = relogio.agora();
    _ultimoDia = agora;
    if (!perfil.perfil.configurado) return;
    try {
      await _atualizarWidget(agora);
      planoAtual = planejar(agora);
      await notificacoes.agendar(planoAtual);
    } on Object catch (e, pilha) {
      // Falhar ao agendar não pode derrubar o app; o registro do ponto já está salvo.
      debugPrint('Sincronização falhou: $e\n$pilha');
    }
  }

  /// O plano de lembretes para [agora] (puro: não agenda nada).
  List<Lembrete> planejar(DateTime agora) {
    final p = perfil.perfil;
    final resumo = ponto.resumoAtual(agora);
    return planejarLembretes(
      agora: agora,
      config: p.lembretes,
      jornada: p.jornada,
      calendario: ponto.calendario,
      hoje: resumo.temBatidas ? resumo : null,
      entradaHabitual: ponto.entradaHabitualMinutos,
      diasComJornada: {for (final Jornada j in ponto.jornadas) j.data},
      banco: p.contrato.bancoDeHoras ? ponto.banco(agora) : null,
    );
  }

  Future<void> _atualizarWidget(DateTime agora) async {
    if (!perfil.perfil.configurado) return;
    final resumo = ponto.resumoAtual(agora);
    await widget.atualizar(
      dadosDoWidget(resumo, agora, intervaloExigido: perfil.perfil.jornada.intervaloExigido(resumo.previsto)),
    );
  }

  void dispose() {
    _timer?.cancel();
    ponto.removeListener(_agendarSincronizacao);
    perfil.removeListener(_agendarSincronizacao);
    relogio.minuto.removeListener(_minutoVirou);
  }
}
