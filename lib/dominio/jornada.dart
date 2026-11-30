import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'package:expediente/dominio/batida.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/formatos.dart';
import 'package:expediente/dominio/perfil.dart';

/// Pausa máxima entre duas batidas para ainda ser o mesmo dia de trabalho (intervalo de almoço).
/// Acima disso, a próxima batida começa uma nova jornada.
const pausaMaxima = Duration(hours: 5);

/// Depois de uma entrada, até quanto tempo a próxima batida ainda é a saída dessa jornada.
/// Cobre plantões de 12h com folga; passou disso, a saída foi esquecida.
const duracaoMaximaJornada = Duration(hours: 16);

/// Hora noturna urbana (art. 73 §1º): 52min30s valem uma hora. Fator 60 / 52,5 = 8/7.
const fatorHoraNoturna = 8 / 7;

/// Limite de horas extras por dia (art. 59).
const limiteExtrasDiarias = 120;

/// Descanso mínimo entre duas jornadas (art. 66).
const interjornadaMinima = 11 * 60;

/// As batidas válidas de um mesmo dia de trabalho, em ordem.
@immutable
final class Jornada {
  Jornada(List<Batida> batidas)
      : assert(batidas.isNotEmpty, 'Uma jornada tem ao menos uma batida'),
        batidas = List.unmodifiable(batidas);

  final List<Batida> batidas;

  /// O dia de referência é o da primeira batida (um plantão das 19h às 7h conta no dia em que começou).
  DateTime get data => batidas.first.momento.somenteData;

  DateTime get inicio => _minuto(batidas.first.momento);

  /// Última saída. `null` se a jornada terminou numa entrada (trabalhando ou saída esquecida).
  DateTime? get fim => batidas.length.isEven ? _minuto(batidas.last.momento) : null;
}

/// O ponto conta minutos: os segundos da batida são descartados.
DateTime _minuto(DateTime d) => DateTime(d.year, d.month, d.day, d.hour, d.minute);

/// Separa as batidas válidas em jornadas. Uma nova jornada começa quando:
/// - a anterior está "fechada" (número par de batidas) e passou mais que [pausaMaxima]; ou
/// - a anterior está "aberta" e passou mais que [duracaoMaximaJornada] (a saída foi esquecida).
List<Jornada> agruparEmJornadas(Iterable<Batida> batidas) {
  final validas = batidas.where((b) => !b.desconsiderada).toList()..sort((a, b) => a.momento.compareTo(b.momento));
  final grupos = <List<Batida>>[];
  for (final batida in validas) {
    final atual = grupos.lastOrNull;
    if (atual == null) {
      grupos.add([batida]);
      continue;
    }
    final desdeAUltima = batida.momento.difference(atual.last.momento);
    final continua = atual.length.isOdd ? desdeAUltima <= duracaoMaximaJornada : desdeAUltima <= pausaMaxima;
    if (continua) {
      atual.add(batida);
    } else {
      grupos.add([batida]);
    }
  }
  return [for (final g in grupos) Jornada(g)];
}

/// O que se espera de cada dia, pela escala e pelos feriados.
@immutable
final class CalendarioTrabalho {
  CalendarioTrabalho({required this.config, Iterable<DateTime> feriados = const []})
      : feriados = {for (final f in feriados) f.somenteData};

  final ConfiguracaoJornada config;
  final Set<DateTime> feriados;

  bool ehFeriado(DateTime dia) => feriados.contains(dia.somenteData);

  bool get _escala12x36 => config.escala == TipoEscala.dozePorTrintaESeis;

  /// Minutos de trabalho previstos para o dia. Feriado zera a previsão, exceto na 12x36, em que o
  /// feriado trabalhado já é compensado pela própria escala (art. 59-A, parágrafo único).
  int minutosPrevistos(DateTime dia) {
    if (!config.trabalhaNoDia(dia)) return 0;
    if (ehFeriado(dia) && !_escala12x36) return 0;
    return config.minutosPorDia;
  }

  /// Trabalho neste dia, fora da escala, vale o adicional de descanso (100%): DSR ou feriado.
  bool ehDescanso(DateTime dia) => ehFeriado(dia) || (!_escala12x36 && dia.weekday == config.diaDeDescanso);
}

/// Um problema da jornada à luz da CLT.
sealed class AlertaJornada {
  const AlertaJornada();
  String get mensagem;
}

final class IntervaloInsuficiente extends AlertaJornada {
  const IntervaloInsuficiente({required this.feito, required this.exigido});
  final int feito;
  final int exigido;

  @override
  String get mensagem =>
      'Intervalo de ${formatarDuracao(feito)}; o mínimo é ${formatarDuracao(exigido)} (CLT, art. 71).';
}

final class ExtrasAcimaDoLimite extends AlertaJornada {
  const ExtrasAcimaDoLimite(this.minutos);
  final int minutos;

  @override
  String get mensagem => '${formatarDuracao(minutos)} de extras no dia; o limite é 2h (CLT, art. 59).';
}

final class InterjornadaCurta extends AlertaJornada {
  const InterjornadaCurta(this.descanso);
  final int descanso;

  @override
  String get mensagem =>
      'Só ${formatarDuracao(descanso)} de descanso desde a jornada anterior; o mínimo é 11h (CLT, art. 66).';
}

final class SaidaNaoRegistrada extends AlertaJornada {
  const SaidaNaoRegistrada();

  @override
  String get mensagem => 'A jornada não tem batida de saída. Inclua a saída com uma justificativa.';
}

/// Como o dia foi computado.
enum SituacaoDia {
  /// Dia normal, com ou sem batidas.
  registrado,

  /// Antes de o usuário começar a usar o app: considerado cumprido, sem saldo.
  presumido,

  /// Ainda não chegou.
  futuro,
}

/// O resumo de um dia de trabalho. Todos os tempos em minutos.
@immutable
final class ResumoDia {
  const ResumoDia({
    required this.data,
    required this.previsto,
    this.batidas = const [],
    this.situacao = SituacaoDia.registrado,
    this.trabalhadoReal = 0,
    this.noturnoReal = 0,
    this.trabalhado = 0,
    this.intervalo = 0,
    this.saldo = 0,
    this.extras50 = 0,
    this.extras100 = 0,
    this.emAndamento = false,
    this.emIntervalo = false,
    this.feriado = false,
    this.fechamentoPrevisto,
    this.alertas = const [],
  });

  final DateTime data;
  final List<Batida> batidas;
  final SituacaoDia situacao;

  /// Minutos previstos pela escala.
  final int previsto;

  /// Tempo de relógio trabalhado.
  final int trabalhadoReal;

  /// Parte do [trabalhadoReal] entre 22h e 5h.
  final int noturnoReal;

  /// Tempo que conta para a jornada: as horas noturnas valem 60/52,5.
  final int trabalhado;

  /// Soma das pausas entre os períodos de trabalho.
  final int intervalo;

  /// [trabalhado] − [previsto], zerado quando a diferença cabe na tolerância diária.
  final int saldo;

  /// Extras em dia de trabalho (adicional de dia útil).
  final int extras50;

  /// Trabalho no descanso semanal ou em feriado (adicional de descanso).
  final int extras100;

  /// Trabalhando agora (última batida é uma entrada ou um retorno).
  final bool emAndamento;

  /// Saiu para o intervalo e ainda não voltou.
  final bool emIntervalo;

  final bool feriado;

  /// Quando a jornada deve fechar, considerando o que falta trabalhar e o intervalo que falta.
  final DateTime? fechamentoPrevisto;

  final List<AlertaJornada> alertas;

  /// Horas noturnas já convertidas (base do adicional noturno).
  int get noturnoComputado => (noturnoReal * fatorHoraNoturna).round();

  int get extras => extras50 + extras100;

  /// Minutos devidos num dia encerrado (saldo negativo).
  int get faltante => saldo < 0 ? -saldo : 0;

  bool get temBatidas => batidas.isNotEmpty;

  bool get encerrado => !emAndamento && !emIntervalo;

  /// O papel de cada batida, deduzido pela posição: entrada, saída para intervalo, retorno, saída.
  TipoBatida tipoDa(int indice) {
    if (indice == 0) return TipoBatida.entrada;
    if (indice.isEven) return TipoBatida.retornoIntervalo;
    final ultima = indice == batidas.length - 1;
    return ultima && encerrado ? TipoBatida.saida : TipoBatida.saidaIntervalo;
  }
}

/// Aplica as regras da jornada a um dia.
@immutable
final class CalculadoraJornada {
  const CalculadoraJornada(this.calendario);

  final CalendarioTrabalho calendario;

  ConfiguracaoJornada get _config => calendario.config;

  /// Resume [dia]. [jornada] são as batidas do dia (ou `null` se não houve). [anterior] é a jornada
  /// imediatamente anterior, para conferir a interjornada. [agora] define se o dia está em
  /// andamento e até onde contar um período aberto.
  ResumoDia resumir({
    required DateTime dia,
    required DateTime agora,
    Jornada? jornada,
    Jornada? anterior,
  }) {
    final data = dia.somenteData;
    final hoje = agora.somenteData;
    final previsto = calendario.minutosPrevistos(data);
    final feriado = calendario.ehFeriado(data);

    if (jornada == null) {
      // Sem batidas: dia passado com jornada prevista é falta; hoje ainda pode começar.
      final passou = data.isBefore(hoje);
      return ResumoDia(data: data, previsto: previsto, feriado: feriado, saldo: passou ? -previsto : 0);
    }

    final momentos = [for (final b in jornada.batidas) _minuto(b.momento)];
    final ultima = momentos.last;
    final instante = _minuto(agora);
    final aberta = momentos.length.isOdd;
    final emAndamento = aberta && instante.difference(ultima) <= duracaoMaximaJornada;

    // Períodos de trabalho: (entrada, saída), (retorno, saída)… O último, se aberto, vai até agora.
    final periodos = <({DateTime inicio, DateTime fim})>[];
    for (var i = 0; i < momentos.length; i += 2) {
      final fim = i + 1 < momentos.length ? momentos[i + 1] : (emAndamento ? instante : null);
      if (fim != null && fim.isAfter(momentos[i])) periodos.add((inicio: momentos[i], fim: fim));
    }

    final trabalhadoReal = periodos.fold(0, (soma, p) => soma + p.fim.difference(p.inicio).inMinutes);
    final noturnoReal = periodos.fold(0, (soma, p) => soma + minutosNoturnos(p.inicio, p.fim));
    final trabalhado = trabalhadoReal - noturnoReal + (noturnoReal * fatorHoraNoturna).round();

    var intervalo = 0;
    for (var i = 1; i < periodos.length; i++) {
      intervalo += periodos[i].inicio.difference(periodos[i - 1].fim).inMinutes;
    }

    // Saiu uma vez, faz pouco tempo e ainda falta jornada: está no intervalo.
    final tolerancia = _config.toleranciaDiaria;
    final emIntervalo = momentos.length == 2 &&
        !instante.isBefore(ultima) &&
        instante.difference(ultima) < pausaMaxima &&
        trabalhado < previsto - tolerancia;
    if (emIntervalo) intervalo += instante.difference(ultima).inMinutes;

    final diferenca = trabalhado - previsto;
    final saldo = diferenca.abs() <= tolerancia ? 0 : diferenca;

    final extrasDoDia = previsto == 0 ? (trabalhado <= tolerancia ? 0 : trabalhado) : math.max(0, saldo);
    final descanso = previsto == 0 && calendario.ehDescanso(data);
    final extras50 = descanso ? 0 : extrasDoDia;
    final extras100 = descanso ? extrasDoDia : 0;

    final alertas = <AlertaJornada>[
      if (aberta && !emAndamento) const SaidaNaoRegistrada(),
      if (!emAndamento && !emIntervalo && _intervaloExigido(trabalhadoReal) > intervalo)
        IntervaloInsuficiente(feito: intervalo, exigido: _intervaloExigido(trabalhadoReal)),
      if (previsto > 0 && extrasDoDia > limiteExtrasDiarias) ExtrasAcimaDoLimite(extrasDoDia),
      if (anterior?.fim case final fimAnterior?)
        if (jornada.inicio.difference(fimAnterior).inMinutes case final descanso when descanso < interjornadaMinima)
          InterjornadaCurta(descanso),
    ];

    DateTime? fechamento;
    if ((emAndamento || emIntervalo) && previsto > 0) {
      final restante = math.max(0, previsto - trabalhado);
      final intervaloRestante = math.max(0, _config.intervaloExigido(previsto) - intervalo);
      fechamento = instante.add(Duration(minutes: restante + intervaloRestante));
    }

    return ResumoDia(
      data: data,
      batidas: jornada.batidas,
      previsto: previsto,
      trabalhadoReal: trabalhadoReal,
      noturnoReal: noturnoReal,
      trabalhado: trabalhado,
      intervalo: intervalo,
      saldo: emAndamento || emIntervalo ? diferenca : saldo,
      extras50: extras50,
      extras100: extras100,
      emAndamento: emAndamento,
      emIntervalo: emIntervalo,
      feriado: feriado,
      fechamentoPrevisto: fechamento,
      alertas: alertas,
    );
  }

  /// O intervalo exigido depende do tempo efetivamente trabalhado (art. 71): só se exige quando a
  /// jornada passou de 4h.
  int _intervaloExigido(int trabalhadoReal) => trabalhadoReal > 360
      ? _config.intervaloMinimo
      : trabalhadoReal > 240
          ? 15
          : 0;

  /// Resume cada dia de [inicio] a [fim]. Dias antes de [inicioDoControle] contam como cumpridos;
  /// dias depois de [agora] ficam como futuros (só com a previsão).
  List<ResumoDia> resumirPeriodo({
    required DateTime inicio,
    required DateTime fim,
    required List<Jornada> jornadas,
    required DateTime agora,
    DateTime? inicioDoControle,
  }) {
    final hoje = agora.somenteData;
    final porDia = <DateTime, List<Batida>>{};
    for (final j in jornadas) {
      (porDia[j.data] ??= []).addAll(j.batidas);
    }
    final dias = <ResumoDia>[];
    for (final dia in diasEntre(inicio, fim)) {
      final previsto = calendario.minutosPrevistos(dia);
      if (dia.isAfter(hoje)) {
        dias.add(ResumoDia(data: dia, previsto: previsto, situacao: SituacaoDia.futuro, feriado: calendario.ehFeriado(dia)));
        continue;
      }
      final batidas = porDia[dia];
      if (batidas == null && inicioDoControle != null && dia.isBefore(inicioDoControle.somenteData)) {
        dias.add(ResumoDia(
          data: dia,
          previsto: previsto,
          situacao: SituacaoDia.presumido,
          trabalhado: previsto,
          trabalhadoReal: previsto,
          feriado: calendario.ehFeriado(dia),
        ));
        continue;
      }
      final jornada = batidas == null ? null : Jornada(batidas);
      dias.add(resumir(dia: dia, agora: agora, jornada: jornada, anterior: _anteriorA(jornada, jornadas)));
    }
    return dias;
  }

  Jornada? _anteriorA(Jornada? jornada, List<Jornada> jornadas) {
    if (jornada == null) return null;
    Jornada? anterior;
    for (final j in jornadas) {
      if (!j.inicio.isBefore(jornada.inicio)) break;
      anterior = j;
    }
    return anterior;
  }
}

/// Minutos entre 22h e 5h dentro do período [inicio]–[fim].
int minutosNoturnos(DateTime inicio, DateTime fim) {
  if (!fim.isAfter(inicio)) return 0;
  var total = 0;
  // A janela noturna que começa às 22h do dia anterior ao início pode cobrir a madrugada.
  for (final dia in diasEntre(inicio.somenteData.somarDias(-1), fim.somenteData)) {
    final janelaInicio = dia.noHorario(22 * 60);
    final janelaFim = dia.noHorario(29 * 60); // 5h do dia seguinte
    final a = inicio.isAfter(janelaInicio) ? inicio : janelaInicio;
    final b = fim.isBefore(janelaFim) ? fim : janelaFim;
    if (b.isAfter(a)) total += b.difference(a).inMinutes;
  }
  return total;
}

/// Qual será a próxima batida, para o botão dizer "Registrar entrada", "Registrar retorno"…
TipoBatida proximaBatida(ResumoDia? atual, ConfiguracaoJornada config) {
  if (atual == null || !atual.temBatidas || atual.encerrado) return TipoBatida.entrada;
  if (atual.emIntervalo) return TipoBatida.retornoIntervalo;
  // Trabalhando: na primeira saída do dia, se ainda falta jornada e ela exige intervalo, é o intervalo.
  final primeiraSaida = atual.batidas.length == 1;
  final faltaJornada = atual.trabalhado < atual.previsto - config.toleranciaDiaria;
  final exigeIntervalo = config.intervaloExigido(atual.previsto) > 0;
  return primeiraSaida && faltaJornada && exigeIntervalo ? TipoBatida.saidaIntervalo : TipoBatida.saida;
}

/// Horário habitual de entrada: a mediana das últimas [amostras] entradas. Sem histórico, vale o da
/// escala.
int entradaHabitual(List<Jornada> jornadas, ConfiguracaoJornada config, {int amostras = 10}) {
  final recentes = jornadas.reversed.take(amostras).map((j) => j.inicio.minutosDoDia).toList()..sort();
  if (recentes.length < 3) return config.entradaPadrao;
  return recentes[recentes.length ~/ 2];
}

/// Tempo trabalhado com precisão de segundos (para o cronômetro): soma os pares entrada/saída e,
/// se o último período está aberto, conta até [agora].
Duration tempoTrabalhado(List<Batida> batidas, DateTime agora) {
  var total = Duration.zero;
  for (var i = 0; i < batidas.length; i += 2) {
    final inicio = batidas[i].momento;
    final fim = i + 1 < batidas.length ? batidas[i + 1].momento : agora;
    if (fim.isAfter(inicio)) total += fim.difference(inicio);
  }
  return total;
}
