import 'package:flutter_test/flutter_test.dart';

import 'package:expediente/dominio/tabelas_tributarias.dart';

void main() {
  const inss = TabelaInss.padrao2026;
  const irrf = TabelaIrrf.padrao2026;

  group('INSS 2026 (progressivo)', () {
    test('salário mínimo paga 7,5%', () {
      expect(inss.calcular(162100), 12158); // R$ 121,58
    });

    test('acima do teto, o desconto para no máximo', () {
      expect(inss.calcular(847555), 98809); // R$ 988,09
      expect(inss.calcular(2000000), 98809);
    });

    test('salário zero não tem desconto', () => expect(inss.calcular(0), 0));
  });

  group('IRRF 2026 com a redução da Lei 15.270/2025', () {
    test('até R\$ 5.000,00 de rendimento, imposto zero', () {
      final r = irrf.calcular(rendimento: 500000, inss: inss.calcular(500000));
      expect(r.imposto, 0);
      expect(r.impostoAntesDaReducao, greaterThan(0));
    });

    test('exemplo conferido: salário de R\$ 5.900,00', () {
      final descontoInss = inss.calcular(590000);
      expect(descontoInss, 62751); // R$ 627,51
      final r = irrf.calcular(rendimento: 590000, inss: descontoInss);
      expect(r.base, 527249); // R$ 5.272,49
      expect(r.impostoAntesDaReducao, 54120); // R$ 541,20
      expect(r.reducao, 19306); // R$ 193,06
      expect(r.imposto, 34814); // R$ 348,14
    });

    test('acima de R\$ 7.350,00 não há redução', () {
      final r = irrf.calcular(rendimento: 1000000, inss: inss.calcular(1000000));
      expect(r.reducao, 0);
      expect(r.imposto, r.impostoAntesDaReducao);
    });

    test('usa o desconto simplificado quando é maior que as deduções legais', () {
      final r = irrf.calcular(rendimento: 300000, inss: 10000);
      expect(r.usouDescontoSimplificado, isTrue);
      expect(r.deducao, irrf.descontoSimplificado);
    });

    test('dependentes reduzem a base', () {
      final sem = irrf.calcular(rendimento: 900000, inss: 98809);
      final com = irrf.calcular(rendimento: 900000, inss: 98809, dependentes: 2);
      expect(com.base, sem.base - 2 * irrf.deducaoPorDependente);
    });
  });

  test('tabelas vão e voltam do JSON sem mudar', () {
    expect(TabelaInss.fromJson(inss.toJson()), inss);
    expect(TabelaIrrf.fromJson(irrf.toJson()), irrf);
  });
}
