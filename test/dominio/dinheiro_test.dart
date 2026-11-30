import 'package:flutter_test/flutter_test.dart';

import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/dinheiro.dart';
import 'package:expediente/dominio/formatos.dart';
import 'package:expediente/dominio/jornada.dart';

import '../apoio.dart';

void main() {
  group('formatos', () {
    test('moeda em reais', () {
      expect(formatarMoeda(123456), 'R\$ 1.234,56');
      expect(formatarMoeda(5), 'R\$ 0,05');
      expect(formatarMoeda(-1200), '−R\$ 12,00');
      expect(lerMoeda('1.234,56'), 123456);
      expect(lerMoeda('R\$ 5900'), 590000);
      expect(lerMoeda('abc'), isNull);
    });

    test('durações e horários', () {
      expect(formatarDuracao(528), '8h48');
      expect(formatarDuracao(45), '45 min');
      expect(formatarSaldo(65), '+1h05');
      expect(formatarSaldo(-20), '−20 min');
      expect(formatarMinutosDoDia(17 * 60 + 48), '17h48');
      expect(formatarCronometro(const Duration(hours: 3, minutes: 5, seconds: 7)), '3:05:07');
    });
  });

  group('mês financeiro', () {
    final perfil = perfilConfigurado(salario: 440000); // R$ 4.400 / 220 = R$ 20,00 a hora
    final calendario = CalendarioTrabalho(config: perfil.jornada);
    final calc = CalculadoraJornada(calendario);
    final fimDoMes = DateTime(2026, 11, 30, 23);

    List<ResumoDia> mesCom(Map<DateTime, List<String>> dias) => calc.resumirPeriodo(
          inicio: DateTime(2026, 11, 1),
          fim: DateTime(2026, 11, 30),
          jornadas: [for (final MapEntry(:key, :value) in dias.entries) Jornada(batidasNoDia(key, value))],
          agora: fimDoMes,
        );

    // Mês cheio: todo dia útil com a jornada exata.
    final completo = {
      for (final d in diasEntre(DateTime(2026, 11, 1), DateTime(2026, 11, 30)))
        if (calendario.minutosPrevistos(d) > 0) d: ['08:00', '12:00', '13:00', '17:48'],
    };

    test('jornada exata o mês todo: bruto = salário', () {
      final r = calcularMes(perfil: perfil, calendario: calendario, dias: mesCom(completo), agora: fimDoMes);
      expect(r.salarioHora, 2000);
      expect(r.brutoProjetado, 440000);
      expect(r.valorExtras, 0);
      expect(r.inss, perfil.tabelaInss.calcular(440000));
      expect(r.liquidoProjetado, 440000 - r.inss - r.irrf.imposto);
      expect(r.fgtsDoMes, 35200);
    });

    test('2h extras em dia útil: 2 × R\$ 20 × 1,5 = R\$ 60, mais DSR', () {
      final dias = {...completo, quinta: ['08:00', '12:00', '13:00', '19:48']};
      final r = calcularMes(perfil: perfil, calendario: calendario, dias: mesCom(dias), agora: fimDoMes);
      expect(r.minutosExtras50, 120);
      expect(r.valorExtras50, 6000);
      expect(r.valorDsr, greaterThan(0));
      expect(r.brutoProjetado, 440000 + 6000 + r.valorDsr);
    });

    test('com banco de horas, as extras não viram dinheiro', () {
      final comBanco = perfilConfigurado(salario: 440000, banco: true);
      final dias = {...completo, quinta: ['08:00', '12:00', '13:00', '19:48']};
      final r = calcularMes(perfil: comBanco, calendario: calendario, dias: mesCom(dias), agora: fimDoMes);
      expect(r.valorExtras, 0);
      expect(r.bancoDeHoras, isTrue);
    });
  });
}
