import 'package:flutter/foundation.dart';

import 'package:expediente/dominio/banco_de_horas.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/formatos.dart';
import 'package:expediente/dominio/jornada.dart';
import 'package:expediente/dominio/perfil.dart';

enum TipoLembrete {
  entradaEsquecida('Entrada esquecida'),
  almoco('Hora do almoço'),
  fimIntervalo('Fim do intervalo'),
  jornadaFechando('Jornada fechando'),
  saidaEsquecida('Saída esquecida'),
  limiteExtras('Limite de extras'),
  bancoVencendo('Banco de horas vencendo');

  const TipoLembrete(this.rotulo);
  final String rotulo;

  /// Lembretes que levam direto para a tela de registrar ponto quando tocados.
  bool get abreRegistro => this == entradaEsquecida || this == saidaEsquecida || this == fimIntervalo;
}

@immutable
final class Lembrete {
  const Lembrete({required this.tipo, required this.quando, required this.titulo, required this.texto});

  final TipoLembrete tipo;
  final DateTime quando;
  final String titulo;
  final String texto;

  @override
  String toString() => 'Lembrete(${tipo.name}, $quando)';
}

/// Decide quais lembretes agendar a partir de agora. Tudo por horário, sem localização.
///
/// [hoje] é o resumo da jornada em curso (ou do dia), [calendario] diz quais dias são de trabalho,
/// [entradaHabitual] é o horário habitual de entrada (minutos desde a meia-noite) e [banco] traz os
/// créditos que podem vencer. [diasAFrente] limita até onde agendar as "entradas esquecidas".
List<Lembrete> planejarLembretes({
  required DateTime agora,
  required Lembretes config,
  required ConfiguracaoJornada jornada,
  required CalendarioTrabalho calendario,
  required ResumoDia? hoje,
  required int entradaHabitual,
  required Set<DateTime> diasComJornada,
  SituacaoBanco? banco,
  int diasAFrente = 7,
}) {
  final lembretes = <Lembrete>[];
  void agendar(TipoLembrete tipo, DateTime quando, String titulo, String texto) {
    if (quando.isAfter(agora)) lembretes.add(Lembrete(tipo: tipo, quando: quando, titulo: titulo, texto: texto));
  }

  // Entrada esquecida: nos próximos dias de trabalho em que ainda não houve jornada.
  if (config.entradaEsquecida) {
    for (var i = 0; i < diasAFrente; i++) {
      final dia = agora.somenteData.somarDias(i);
      if (calendario.minutosPrevistos(dia) == 0 || diasComJornada.contains(dia)) continue;
      final quando = dia.noHorario(entradaHabitual + config.minutosEntradaEsquecida);
      agendar(
        TipoLembrete.entradaEsquecida,
        quando,
        'Registrou a entrada?',
        'Já passou ${config.minutosEntradaEsquecida} min do seu horário de entrada '
            '(${formatarMinutosDoDia(entradaHabitual)}) e não há batida hoje.',
      );
    }
  }

  final emCurso = hoje != null && (hoje.emAndamento || hoje.emIntervalo);
  if (emCurso) {
    // Hora do almoço: no horário escolhido, se ainda não saiu para o intervalo.
    if (config.almoco && hoje.emAndamento && hoje.batidas.length == 1 && jornada.intervaloExigido(hoje.previsto) > 0) {
      agendar(TipoLembrete.almoco, hoje.data.noHorario(jornada.inicioAlmoco), 'Hora do almoço',
          'Registre a saída para o intervalo antes de ir.');
    }

    // Fim do intervalo: 5 min antes de completar o intervalo mínimo.
    if (config.fimIntervalo && hoje.emIntervalo) {
      final exigido = jornada.intervaloExigido(hoje.previsto);
      final saida = hoje.batidas.last.momento;
      agendar(
        TipoLembrete.fimIntervalo,
        saida.add(Duration(minutes: exigido - 5)),
        'Seu intervalo termina em 5 min',
        'O intervalo de ${formatarDuracao(exigido)} se completa às '
            '${formatarHorario(saida.add(Duration(minutes: exigido)))}. Não esqueça de registrar o retorno.',
      );
    }

    if (hoje.fechamentoPrevisto case final fechamento?) {
      if (config.jornadaFechando) {
        agendar(TipoLembrete.jornadaFechando, fechamento.subtract(const Duration(minutes: 15)), 'Jornada fechando',
            'Sua jornada fecha às ${formatarHorario(fechamento)}.');
      }
      if (config.saidaEsquecida) {
        agendar(
          TipoLembrete.saidaEsquecida,
          fechamento.add(Duration(minutes: config.minutosSaidaEsquecida)),
          'Registrou a saída?',
          'Sua jornada fechou às ${formatarHorario(fechamento)}. Se já saiu, registre a saída.',
        );
      }
      if (config.limiteExtras) {
        agendar(
          TipoLembrete.limiteExtras,
          fechamento.add(const Duration(minutes: limiteExtrasDiarias - 10)),
          'Perto do limite de extras',
          'Em 10 min você chega a 2h extras hoje, o máximo permitido pela CLT (art. 59).',
        );
      }
    }
  }

  // Banco de horas: alguns dias antes de cada vencimento, às 9h (um aviso por dia).
  if (config.bancoVencendo && banco != null) {
    final porDia = <DateTime, int>{};
    for (final credito in banco.creditosAtivos) {
      final dia = credito.vencimento.somarDias(-config.diasAvisoBanco);
      porDia[dia] = (porDia[dia] ?? 0) + credito.restante;
    }
    for (final MapEntry(key: dia, value: minutos) in porDia.entries) {
      agendar(TipoLembrete.bancoVencendo, dia.noHorario(9 * 60), 'Banco de horas vencendo',
          '${formatarDuracao(minutos)} do banco vencem em ${config.diasAvisoBanco} dias. Combine a folga.');
    }
  }

  return lembretes..sort((a, b) => a.quando.compareTo(b.quando));
}
