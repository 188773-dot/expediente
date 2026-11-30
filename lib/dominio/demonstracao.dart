import 'dart:math';

import 'package:expediente/dominio/batida.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/jornada.dart';

/// Prefixo do id das batidas de exemplo: assim dá para removê-las depois sem tocar nas reais.
const prefixoDemonstracao = 'demo-';

bool ehDemonstracao(Batida batida) => batida.id.startsWith(prefixoDemonstracao);

/// Gera batidas de exemplo para os [dias] anteriores a [hoje] (hoje fica livre para registrar ao
/// vivo na apresentação). Os dias seguem a escala de [calendario] e pulam feriados.
///
/// O mês de exemplo tem de tudo um pouco, para cada tela ter o que mostrar: dias certinhos, horas
/// extras, um dia passando de 2h extras, um almoço curto, uma saída antecipada, um turno que entra
/// na noite (adicional noturno), um domingo (extras 100%), batidas sem verificação, uma batida
/// esquecida incluída à mão, um horário corrigido e uma batida duplicada desconsiderada.
/// A [semente] fixa o sorteio: o mesmo dia gera sempre os mesmos horários.
List<Batida> gerarBatidasDeDemonstracao({
  required DateTime hoje,
  required CalendarioTrabalho calendario,
  int dias = 45,
  int semente = 2026,
}) {
  final sorteio = Random(semente);
  final config = calendario.config;
  final batidas = <Batida>[];
  var n = 0;

  Batida nova(DateTime momento, {OrigemBatida? origem, String? justificativa, List<AjusteBatida> ajustes = const []}) =>
      Batida(
        id: '$prefixoDemonstracao${n++}',
        registradaEm: momento,
        origem: origem ?? (sorteio.nextInt(10) == 0 ? OrigemBatida.semVerificacao : OrigemBatida.rostoVerificado),
        justificativaInclusao: justificativa,
        ajustes: ajustes,
      );

  int entre(int min, int max) => min + sorteio.nextInt(max - min + 1);

  final inicio = hoje.somenteData.somarDias(-dias);
  final diasUteis = [
    for (final d in diasEntre(inicio, hoje.somenteData.somarDias(-1)))
      if (calendario.minutosPrevistos(d) > 0) d,
  ];
  // Dias "especiais", escolhidos entre os úteis (do mais recente para trás, para aparecerem no mês atual).
  DateTime? especial(int distanciaDoFim) =>
      diasUteis.length > distanciaDoFim ? diasUteis[diasUteis.length - 1 - distanciaDoFim] : null;
  final muitasExtras = especial(2);
  final almocoCurto = especial(4);
  final saidaCedo = especial(6);
  final turnoDaTarde = especial(8);
  final esqueceuRetorno = especial(3);
  final horarioCorrigido = especial(5);
  final duplicada = especial(7);

  for (final (indice, dia) in diasUteis.indexed) {
    final previsto = calendario.minutosPrevistos(dia);
    final intervalo = config.intervaloExigido(previsto);

    if (dia == turnoDaTarde) {
      // Troca de turno: 13h às 22h48, com parte da jornada depois das 22h.
      batidas.addAll([
        nova(dia.noHorario(13 * 60 + entre(-3, 4))),
        nova(dia.noHorario(18 * 60 + entre(0, 5))),
        nova(dia.noHorario(19 * 60 + entre(2, 6))),
        nova(dia.noHorario(22 * 60 + 48 + entre(0, 6))),
      ]);
      continue;
    }

    final entrada = config.entradaPadrao + entre(-6, 9);
    final saidaAlmoco = config.inicioAlmoco + entre(0, 12);
    final duracaoAlmoco = dia == almocoCurto ? 38 : intervalo + entre(0, 8);
    final retorno = saidaAlmoco + duracaoAlmoco;
    final trabalhadoAntes = saidaAlmoco - entrada;
    final fechamento = retorno + (previsto - trabalhadoAntes);
    final saida = switch (dia) {
      _ when dia == muitasExtras => fechamento + 155, // passa do limite de 2h (CLT, art. 59)
      _ when dia == saidaCedo => fechamento - 75, // consulta médica
      _ when indice % 4 == 1 => fechamento + entre(25, 95), // extras: um dia a cada quatro
      _ => fechamento + entre(-6, 8), // dentro da tolerância de 10 min
    };

    // Entrada: num dos dias, a batida saiu atrasada e o horário foi corrigido depois.
    final momentoEntrada = dia.noHorario(entrada);
    batidas.add(dia == horarioCorrigido
        ? nova(
            momentoEntrada.add(const Duration(minutes: 23)),
            origem: OrigemBatida.rostoVerificado,
            ajustes: [
              AjusteBatida(
                feitoEm: dia.noHorario(10 * 60),
                justificativa: 'O relógio de ponto travou; cheguei no horário de sempre',
                novoMomento: momentoEntrada,
              ),
            ],
          )
        : nova(momentoEntrada));
    if (dia == duplicada) {
      // Toque duplo no ponto da empresa: a segunda batida foi desconsiderada (continua no histórico).
      batidas.add(nova(
        momentoEntrada.add(const Duration(minutes: 1, seconds: 40)),
        origem: OrigemBatida.semVerificacao,
        ajustes: [
          AjusteBatida(feitoEm: dia.noHorario(9 * 60), justificativa: 'Batida duplicada', desconsiderar: true),
        ],
      ));
    }
    batidas.add(nova(dia.noHorario(saidaAlmoco)));
    batidas.add(dia == esqueceuRetorno
        ? nova(
            dia.noHorario(retorno),
            origem: OrigemBatida.inclusaoManual,
            justificativa: 'Esqueci de bater a volta do almoço',
          )
        : nova(dia.noHorario(retorno)));
    batidas.add(nova(dia.noHorario(saida)));
  }

  // Um domingo (dia de descanso) trabalhado: extras a 100%. No 5x2 o sábado é dia útil não
  // trabalhado, então a extra no sábado vale 50%; por isso o exemplo usa o domingo.
  final domingo = [
    for (final d in diasEntre(inicio, hoje.somenteData.somarDias(-1)))
      if (calendario.ehDescanso(d) && !calendario.ehFeriado(d) && calendario.minutosPrevistos(d) == 0) d,
  ].reversed.skip(1).firstOrNull;
  if (domingo != null) {
    batidas.addAll([nova(domingo.noHorario(8 * 60 + entre(0, 5))), nova(domingo.noHorario(12 * 60 + entre(0, 20)))]);
  }

  return batidas..sort((a, b) => a.momento.compareTo(b.momento));
}
