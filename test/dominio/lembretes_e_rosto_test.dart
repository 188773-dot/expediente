import 'package:flutter_test/flutter_test.dart';

import 'package:expediente/dominio/backup.dart';
import 'package:expediente/dominio/batida.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/jornada.dart';
import 'package:expediente/dominio/lembretes.dart';
import 'package:expediente/dominio/perfil.dart';
import 'package:expediente/dominio/rosto.dart';
import 'package:expediente/dominio/verificacao_facial.dart';
import 'package:expediente/servicos/widget_tela_inicial.dart';

import '../apoio.dart';

void main() {
  final calendario = CalendarioTrabalho(config: configPadrao);

  List<Lembrete> planejar(DateTime agora, {ResumoDia? hoje, Set<DateTime> diasComJornada = const {}}) =>
      planejarLembretes(
        agora: agora,
        config: const Lembretes(),
        jornada: configPadrao,
        calendario: calendario,
        hoje: hoje,
        entradaHabitual: 8 * 60,
        diasComJornada: diasComJornada,
        diasAFrente: 3,
      );

  group('lembretes (só por horário)', () {
    test('sem batida hoje: entrada esquecida 15 min depois do habitual, só em dia de trabalho', () {
      final plano = planejar(quinta.noHorario(7 * 60));
      final entradas = plano.where((l) => l.tipo == TipoLembrete.entradaEsquecida).map((l) => l.quando);
      // quinta e sexta; sábado não é dia de trabalho
      expect(entradas, [quinta.noHorario(8 * 60 + 15), quinta.somarDias(1).noHorario(8 * 60 + 15)]);
    });

    test('trabalhando: almoço, jornada fechando, saída esquecida e limite de extras', () {
      final agora = quinta.noHorario(9 * 60);
      final hoje = calculadora().resumir(dia: quinta, agora: agora, jornada: Jornada(batidasNoDia(quinta, ['08:00'])));
      final plano = planejar(agora, hoje: hoje, diasComJornada: {quinta});
      final porTipo = {for (final l in plano) l.tipo: l.quando};
      expect(porTipo[TipoLembrete.almoco], quinta.noHorario(12 * 60));
      expect(porTipo[TipoLembrete.jornadaFechando], quinta.noHorario(17 * 60 + 33));
      expect(porTipo[TipoLembrete.saidaEsquecida], quinta.noHorario(18 * 60 + 3));
      expect(porTipo[TipoLembrete.limiteExtras], quinta.noHorario(19 * 60 + 38));
      expect(
        plano.where((l) => l.tipo == TipoLembrete.entradaEsquecida && l.quando.mesmoDia(quinta)),
        isEmpty,
        reason: 'hoje já tem jornada',
      );
    });

    test('no intervalo: avisa 5 min antes de completar 1h', () {
      final agora = quinta.noHorario(12 * 60 + 10);
      final hoje = calculadora().resumir(dia: quinta, agora: agora, jornada: Jornada(batidasNoDia(quinta, ['08:00', '12:00'])));
      final fim = planejar(agora, hoje: hoje, diasComJornada: {quinta}).firstWhere((l) => l.tipo == TipoLembrete.fimIntervalo);
      expect(fim.quando, quinta.noHorario(12 * 60 + 55));
      expect(fim.tipo.abreRegistro, isTrue);
    });

    test('nada é agendado no passado e a lista sai em ordem', () {
      final plano = planejar(quinta.noHorario(20 * 60));
      expect(plano.every((l) => l.quando.isAfter(quinta.noHorario(20 * 60))), isTrue);
      expect([...plano]..sort((a, b) => a.quando.compareTo(b.quando)), plano);
    });
  });

  group('rosto', () {
    List<double> assinatura(double desvio) => assinaturaDosPontos(
          olhoEsquerdo: (x: 100, y: 100),
          olhoDireito: (x: 200, y: 100),
          pontos: [(x: 150, y: 200 + desvio), (x: 120, y: 260), (x: 180, y: 260 - desvio)],
        )!;

    test('assinatura não muda com a distância nem com a inclinação da cabeça', () {
      final perto = assinatura(0);
      final longe = assinaturaDosPontos(
        olhoEsquerdo: (x: 50, y: 50),
        olhoDireito: (x: 100, y: 50),
        pontos: [(x: 75, y: 100), (x: 60, y: 130), (x: 90, y: 130)],
      )!;
      expect(distanciaEntre(perto, longe), closeTo(0, 1e-9));
      final inclinada = assinaturaDosPontos(
        olhoEsquerdo: (x: 0, y: 0),
        olhoDireito: (x: 0, y: 100), // girado 90°
        pontos: [(x: -100, y: 50), (x: -160, y: 20), (x: -160, y: 80)],
      )!;
      expect(distanciaEntre(perto, inclinada), closeTo(0, 1e-9));
    });

    test('modelo confere o mesmo rosto e recusa outro', () {
      final modelo = ModeloRosto.dasAmostras([assinatura(0), assinatura(1), assinatura(-1)], quinta);
      expect(modelo.confere(assinatura(0.5)), isTrue);
      expect(modelo.confere(assinatura(40)), isFalse);
      expect(ModeloRosto.fromJson(modelo.toJson()).assinatura, modelo.assinatura);
    });

    test('verificação exige piscar e esgota depois de 3 tentativas', () {
      final modelo = ModeloRosto.dasAmostras([assinatura(0), assinatura(1), assinatura(-1)], quinta);
      final certo = VerificacaoFacial(modelo);
      for (var i = 0; i < 3; i++) {
        certo.observar(assinatura(0), 0.9);
      }
      expect(certo.etapa, EtapaVerificacao.pisque, reason: 'foto parada não pisca');
      certo
        ..observar(assinatura(0), 0.1)
        ..observar(assinatura(0), 0.9);
      expect(certo.etapa, EtapaVerificacao.confirmado);

      final outro = VerificacaoFacial(modelo, quadrosPorTentativa: 5);
      for (var i = 0; i < 15; i++) {
        outro.observar(assinatura(40), 0.9);
      }
      expect(outro.falhas, 3);
      expect(outro.etapa, EtapaVerificacao.esgotado);
    });
  });

  group('backup', () {
    test('perfil e batidas (com ajustes) voltam iguais', () {
      final perfil = perfilConfigurado();
      final batidas = [
        batida(quinta.noHorario(8 * 60)).comAjuste(
          AjusteBatida(feitoEm: quinta, justificativa: 'Relógio adiantado', novoMomento: quinta.noHorario(7 * 60 + 58)),
        ),
        batida(quinta.noHorario(12 * 60), origem: OrigemBatida.semVerificacao),
      ];
      final lido = lerBackup(gerarBackup(perfil: perfil, batidas: batidas, agora: quinta));
      expect(lido.perfil, perfil);
      expect(lido.batidas, batidas);
    });

    test('arquivo que não é backup é recusado', () {
      expect(() => lerBackup('{"oi": 1}'), throwsFormatException);
      expect(() => lerBackup('não é json'), throwsFormatException);
    });
  });

  group('widget da tela inicial', () {
    test('trabalhando: cronômetro andando e horário de fechamento', () {
      final agora = quinta.noHorario(10 * 60);
      final resumo = calculadora().resumir(dia: quinta, agora: agora, jornada: Jornada(batidasNoDia(quinta, ['08:00'])));
      final dados = dadosDoWidget(resumo, agora, intervaloExigido: 60);
      expect(dados.titulo, 'Trabalhando');
      expect(dados.detalhe, 'Jornada fecha às 17h48');
      expect(dados.contando, isTrue);
      expect(dados.trabalhadoMs, const Duration(hours: 2).inMilliseconds);
      expect(dados.toMap().values.every((v) => v.isNotEmpty), isTrue, reason: 'tudo vai como texto');
    });

    test('no intervalo: cronômetro parado', () {
      final agora = quinta.noHorario(12 * 60 + 10);
      final resumo =
          calculadora().resumir(dia: quinta, agora: agora, jornada: Jornada(batidasNoDia(quinta, ['08:00', '12:00'])));
      final dados = dadosDoWidget(resumo, agora, intervaloExigido: 60);
      expect(dados.titulo, 'No intervalo');
      expect(dados.detalhe, 'Intervalo até 13h');
      expect(dados.contando, isFalse);
    });
  });
}
