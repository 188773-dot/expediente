import 'package:flutter_test/flutter_test.dart';

import 'package:expediente/dominio/batida.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/jornada.dart';
import 'package:expediente/dominio/perfil.dart';

import '../apoio.dart';

void main() {
  final calc = calculadora();
  final depois = quinta.noHorario(23 * 60);

  ResumoDia resumo(List<String> horarios, {DateTime? agora, DateTime? dia}) {
    final d = dia ?? quinta;
    return calc.resumir(dia: d, agora: agora ?? depois, jornada: Jornada(batidasNoDia(d, horarios)));
  }

  group('dia comum (8h48 com 1h de intervalo)', () {
    test('jornada cumprida certinho: saldo zero', () {
      final r = resumo(['08:00', '12:00', '13:00', '17:48']);
      expect(r.trabalhado, 528);
      expect(r.intervalo, 60);
      expect(r.saldo, 0);
      expect(r.alertas, isEmpty);
      expect(r.encerrado, isTrue);
    });

    test('até 10 minutos de diferença no dia não contam (art. 58, §1º)', () {
      expect(resumo(['08:00', '12:00', '13:00', '17:55']).saldo, 0);
      expect(resumo(['08:05', '12:00', '13:00', '17:48']).saldo, 0);
    });

    test('passou da tolerância: conta tudo como extra 50%', () {
      final r = resumo(['08:00', '12:00', '13:00', '18:30']);
      expect(r.saldo, 42);
      expect(r.extras50, 42);
      expect(r.extras100, 0);
    });

    test('saiu cedo: saldo negativo', () {
      final r = resumo(['08:00', '12:00', '13:00', '16:48']);
      expect(r.saldo, -60);
      expect(r.faltante, 60);
    });

    test('intervalo menor que 1h gera alerta (art. 71)', () {
      final r = resumo(['08:00', '12:00', '12:30', '17:18']);
      expect(r.alertas.whereType<IntervaloInsuficiente>(), hasLength(1));
    });

    test('mais de 2h extras gera alerta (art. 59)', () {
      final r = resumo(['08:00', '12:00', '13:00', '20:30']);
      expect(r.alertas.whereType<ExtrasAcimaDoLimite>(), hasLength(1));
    });

    test('jornada sem saída em dia passado avisa', () {
      final r = calc.resumir(
        dia: quinta,
        agora: quinta.somarDias(1).noHorario(12 * 60),
        jornada: Jornada(batidasNoDia(quinta, ['08:00'])),
      );
      expect(r.alertas.whereType<SaidaNaoRegistrada>(), hasLength(1));
    });
  });

  group('durante o dia', () {
    test('trabalhando: fechamento previsto inclui o intervalo que falta', () {
      final agora = quinta.noHorario(10 * 60);
      final r = resumo(['08:00'], agora: agora);
      expect(r.emAndamento, isTrue);
      expect(r.fechamentoPrevisto, quinta.noHorario(17 * 60 + 48));
    });

    test('no intervalo: o retorno empurra o fechamento', () {
      final agora = quinta.noHorario(12 * 60 + 30);
      final r = resumo(['08:00', '12:00'], agora: agora);
      expect(r.emIntervalo, isTrue);
      expect(r.fechamentoPrevisto, quinta.noHorario(17 * 60 + 48));
    });

    test('a próxima batida é deduzida pela posição', () {
      final agora = quinta.noHorario(10 * 60);
      expect(proximaBatida(null, configPadrao), TipoBatida.entrada);
      expect(proximaBatida(resumo(['08:00'], agora: agora), configPadrao), TipoBatida.saidaIntervalo);
      expect(
        proximaBatida(resumo(['08:00', '12:00'], agora: quinta.noHorario(12 * 60 + 30)), configPadrao),
        TipoBatida.retornoIntervalo,
      );
      expect(
        proximaBatida(resumo(['08:00', '12:00', '13:00'], agora: quinta.noHorario(15 * 60)), configPadrao),
        TipoBatida.saida,
      );
    });

    test('tempo trabalhado em segundos para o cronômetro', () {
      final batidas = batidasNoDia(quinta, ['08:00', '12:00', '13:00']);
      expect(tempoTrabalhado(batidas, quinta.noHorario(14 * 60).add(const Duration(seconds: 30))),
          const Duration(hours: 5, seconds: 30));
    });
  });

  group('descanso, feriado e noite', () {
    test('trabalho no domingo é extra 100%', () {
      final domingo = DateTime(2026, 11, 22);
      final r = resumo(['08:00', '12:00'], dia: domingo, agora: domingo.noHorario(23 * 60));
      expect(r.previsto, 0);
      expect(r.extras100, 240);
      expect(r.extras50, 0);
    });

    test('feriado não tem jornada prevista', () {
      final feriado = DateTime(2026, 11, 20);
      final cal = CalendarioTrabalho(config: configPadrao, feriados: [feriado]);
      expect(cal.minutosPrevistos(feriado), 0);
      expect(cal.ehDescanso(feriado), isTrue);
    });

    test('minutos noturnos entre 22h e 5h, inclusive virando o dia', () {
      expect(minutosNoturnos(quinta.noHorario(20 * 60), quinta.noHorario(23 * 60)), 60);
      expect(minutosNoturnos(quinta.noHorario(22 * 60), quinta.noHorario(30 * 60)), 7 * 60);
      expect(minutosNoturnos(quinta.noHorario(8 * 60), quinta.noHorario(17 * 60)), 0);
    });

    test('jornada noturna fica numa jornada só', () {
      final batidas = [
        batida(quinta.noHorario(22 * 60)),
        batida(quinta.noHorario(26 * 60)),
        batida(quinta.noHorario(27 * 60)),
        batida(quinta.noHorario(30 * 60)),
      ];
      expect(agruparEmJornadas(batidas), hasLength(1));
    });

    test('escala 12x36 alterna dias de trabalho', () {
      final config = ConfiguracaoJornada(escala: TipoEscala.dozePorTrintaESeis, inicioCiclo12x36: quinta, minutosPorDia: 660);
      expect(config.trabalhaNoDia(quinta), isTrue);
      expect(config.trabalhaNoDia(quinta.somarDias(1)), isFalse);
      expect(config.trabalhaNoDia(quinta.somarDias(2)), isTrue);
    });
  });

  group('ajustes nunca apagam o original', () {
    test('o horário ajustado vale para as contas, o registrado continua', () {
      final b = batida(quinta.noHorario(8 * 60 + 30));
      final ajustada = b.comAjuste(AjusteBatida(
        feitoEm: quinta.noHorario(9 * 60),
        justificativa: 'Esqueci de bater na entrada',
        novoMomento: quinta.noHorario(8 * 60),
      ));
      expect(ajustada.momento, quinta.noHorario(8 * 60));
      expect(ajustada.registradaEm, quinta.noHorario(8 * 60 + 30));
      expect(Batida.fromJson(ajustada.toJson()), ajustada);
    });

    test('batida desconsiderada sai das jornadas', () {
      final b = batida(quinta.noHorario(8 * 60)).comAjuste(
        AjusteBatida(feitoEm: quinta, justificativa: 'Batida duplicada', desconsiderar: true),
      );
      expect(agruparEmJornadas([b]), isEmpty);
    });
  });

  test('entrada habitual é a mediana das últimas entradas', () {
    final jornadas = [
      for (final (i, h) in ['08:10', '07:55', '08:02', '08:20'].indexed)
        Jornada(batidasNoDia(quinta.somarDias(-i - 1), [h, '17:00'])),
    ]..sort((a, b) => a.inicio.compareTo(b.inicio));
    expect(entradaHabitual(jornadas, configPadrao), 8 * 60 + 10);
    expect(entradaHabitual(jornadas.take(2).toList(), configPadrao), configPadrao.entradaPadrao);
  });
}
