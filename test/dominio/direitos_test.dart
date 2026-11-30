import 'package:flutter_test/flutter_test.dart';

import 'package:expediente/dominio/banco_de_horas.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/feriado.dart';
import 'package:expediente/dominio/ferias_e_13.dart';
import 'package:expediente/dominio/jornada.dart';
import 'package:expediente/dominio/perfil.dart';
import 'package:expediente/dominio/tabelas_tributarias.dart';

import '../apoio.dart';

/// Um dia já encerrado com o saldo pedido (para o banco de horas).
ResumoDia diaComSaldo(DateTime data, int saldo) => ResumoDia(
      data: data,
      batidas: batidasNoDia(data, ['08:00', '17:00']),
      previsto: 528,
      saldo: saldo,
    );

void main() {
  group('feriados', () {
    test('Páscoa calculada (algoritmo de Meeus)', () {
      expect(domingoDePascoa(2026), DateTime(2026, 4, 5));
      expect(domingoDePascoa(2027), DateTime(2027, 3, 28));
    });

    test('lista nacional calculada tem Sexta-feira Santa e Natal', () {
      final nomes = feriadosNacionaisCalculados(2026).map((f) => f.nome);
      expect(nomes, containsAll(['Sexta-feira Santa', 'Natal', 'Tiradentes']));
    });

    test('feriado local entra no ano certo; o "só neste ano" não se repete', () {
      final locais = [
        const FeriadoLocal(dia: 7, mes: 8, nome: 'Aniversário da cidade'),
        const FeriadoLocal(dia: 3, mes: 6, ano: 2026, nome: 'Ponto facultativo'),
      ];
      expect(combinarFeriados(2026, const [], locais), hasLength(2));
      expect(combinarFeriados(2027, const [], locais).single.nome, 'Aniversário da cidade');
    });

    test('destaque para feriado perto do fim de semana', () {
      final sexta = Feriado(data: DateTime(2026, 11, 20), nome: 'X', abrangencia: AbrangenciaFeriado.local);
      final quarta = Feriado(data: DateTime(2026, 11, 18), nome: 'Y', abrangencia: AbrangenciaFeriado.local);
      expect(sexta.destaque, 'Fim de semana prolongado');
      expect(sexta.pertoDoFimDeSemana, isTrue);
      expect(quarta.destaque, isNull);
    });
  });

  group('banco de horas', () {
    test('crédito vence depois da validade', () {
      final situacao = calcularBanco(
        dias: [diaComSaldo(DateTime(2026, 1, 10), 60)],
        validadeMeses: 6,
        hoje: DateTime(2026, 8, 1),
      );
      expect(situacao.creditosAtivos, isEmpty);
      expect(situacao.vencidos, 60);
    });

    test('falta consome primeiro as horas mais antigas', () {
      final situacao = calcularBanco(
        dias: [
          diaComSaldo(DateTime(2026, 11, 2), 60),
          diaComSaldo(DateTime(2026, 11, 3), 30),
          diaComSaldo(DateTime(2026, 11, 4), -70),
        ],
        validadeMeses: 6,
        hoje: quinta,
      );
      expect(situacao.saldo, 20);
      expect(situacao.creditosAtivos.single.data, DateTime(2026, 11, 3));
      expect(situacao.evolucao.map((e) => e.saldo), [60, 90, 20]);
    });

    test('débito é quitado pelo próximo crédito', () {
      final situacao = calcularBanco(
        dias: [diaComSaldo(DateTime(2026, 11, 2), -30), diaComSaldo(DateTime(2026, 11, 3), 50)],
        validadeMeses: 6,
        hoje: quinta,
      );
      expect(situacao.debito, 0);
      expect(situacao.saldo, 20);
    });
  });

  group('férias', () {
    test('períodos aquisitivo e concessivo', () {
      final periodos = periodosDeFerias(admissao: DateTime(2024, 3, 1), hoje: quinta);
      expect(periodos, hasLength(3));
      expect(periodos[0].fimAquisitivo, DateTime(2025, 2, 28));
      expect(periodos[0].situacao(quinta), isA<Vencida>(), reason: 'o prazo para tirar acabou em 28/02/2026');
      expect(periodos[1].situacao(quinta), isA<Disponivel>());
      expect(periodos[2].situacao(quinta), isA<EmAquisicao>());
    });

    test('perto do fim do prazo: ainda dá para tirar, mas o que passar é em dobro', () {
      // Admissão 01/03/2025: aquisitivo até 28/02/2026, prazo para tirar até 28/02/2027.
      final periodo = periodosDeFerias(admissao: DateTime(2025, 3, 1), hoje: DateTime(2027, 2, 10)).first;
      expect(periodo.situacao(DateTime(2027, 1, 29)), isA<Disponivel>());
      final estourando = periodo.situacao(DateTime(2027, 2, 10));
      expect(estourando, isA<PrazoEstourando>());
      expect((estourando as PrazoEstourando).prazo, DateTime(2027, 2, 28));
      expect(estourando.dias, 18);
      expect(periodo.situacao(DateTime(2027, 3, 1)), isA<Vencida>());
    });

    test('férias não tiradas no prazo vencem (pagas em dobro)', () {
      final periodos = periodosDeFerias(admissao: DateTime(2023, 1, 2), hoje: quinta);
      expect(periodos.first.situacao(quinta), isA<Vencida>());
      final marcadas = periodosDeFerias(admissao: DateTime(2023, 1, 2), hoje: quinta, gozadas: {0});
      expect(marcadas.first.situacao(quinta), isA<Gozada>());
    });

    test('simulação: 1/3 sobre as férias; venda de 10 dias é isenta', () {
      final normal = simularFerias(salario: 300000, inss: TabelaInss.padrao2026, irrf: TabelaIrrf.padrao2026);
      expect(normal.valorFerias, 300000);
      expect(normal.tercoConstitucional, 100000);
      final vendendo = simularFerias(
        salario: 300000,
        venderDezDias: true,
        inss: TabelaInss.padrao2026,
        irrf: TabelaIrrf.padrao2026,
      );
      expect(vendendo.diasDeGozo, 20);
      expect(vendendo.abonoPecuniario, 100000);
      expect(vendendo.tercoDoAbono, 33333);
      // O abono não aumenta o INSS: ele incide só sobre férias + 1/3.
      expect(vendendo.inss, TabelaInss.padrao2026.calcular(vendendo.valorFerias + vendendo.tercoConstitucional));
    });
  });

  group('13º salário', () {
    test('mês conta com 15 dias ou mais', () {
      expect(mesesParaDecimoTerceiro(admissao: DateTime(2020, 1, 1), ano: 2026), 12);
      expect(mesesParaDecimoTerceiro(admissao: DateTime(2026, 3, 17), ano: 2026), 10); // março tem 15 dias
      expect(mesesParaDecimoTerceiro(admissao: DateTime(2026, 3, 18), ano: 2026), 9);
    });

    test('1ª parcela é metade, sem descontos; 2ª desconta INSS e IRRF do total', () {
      final s = simularDecimoTerceiro(salario: 400000, meses: 12, inss: TabelaInss.padrao2026, irrf: TabelaIrrf.padrao2026);
      expect(s.primeiraParcela, 200000);
      expect(s.inss, TabelaInss.padrao2026.calcular(400000));
      expect(s.segundaParcela, 400000 - 200000 - s.inss - s.irrf);
      expect(s.liquidoTotal, s.primeiraParcela + s.segundaParcela);
    });
  });

  test('escala 6x1 sugere 7h20 por dia', () {
    expect(TipoEscala.seisPorUm.sugestao.minutosPorDia, 440);
    expect(quinta.inicioDaSemana, DateTime(2026, 11, 16));
  });
}
