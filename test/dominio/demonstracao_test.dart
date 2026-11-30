import 'package:flutter_test/flutter_test.dart';

import 'package:expediente/dominio/batida.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/demonstracao.dart';
import 'package:expediente/dominio/jornada.dart';

import '../apoio.dart';

void main() {
  final calendario = CalendarioTrabalho(
    config: configPadrao,
    feriados: [DateTime(2026, 11, 2), DateTime(2026, 11, 15), DateTime(2026, 11, 20)],
  );
  final hoje = quinta.noHorario(9 * 60);
  final exemplos = gerarBatidasDeDemonstracao(hoje: hoje, calendario: calendario);

  test('mesma data gera os mesmos exemplos, todos marcados como demonstração', () {
    final denovo = gerarBatidasDeDemonstracao(hoje: hoje, calendario: calendario);
    expect(denovo.map((b) => b.momento), exemplos.map((b) => b.momento));
    expect(exemplos.every(ehDemonstracao), isTrue);
    expect(exemplos.map((b) => b.id).toSet(), hasLength(exemplos.length), reason: 'ids únicos');
  });

  test('hoje fica livre e feriados não têm batidas', () {
    expect(exemplos.where((b) => b.momento.mesmoDia(hoje)), isEmpty);
    expect(exemplos.where((b) => b.momento.mesmoDia(DateTime(2026, 11, 2))), isEmpty);
    expect(exemplos.where((b) => b.momento.mesmoDia(DateTime(2026, 11, 20))), isEmpty);
  });

  test('o mês de exemplo mostra todos os casos que o app trata', () {
    final calc = CalculadoraJornada(calendario);
    final jornadas = agruparEmJornadas(exemplos);
    final dias = calc.resumirPeriodo(inicio: hoje.somarDias(-45), fim: hoje.somarDias(-1), jornadas: jornadas, agora: hoje);
    final alertas = dias.expand((d) => d.alertas).toList();

    expect(alertas.whereType<ExtrasAcimaDoLimite>(), isNotEmpty);
    expect(alertas.whereType<IntervaloInsuficiente>(), isNotEmpty);
    expect(dias.where((d) => d.noturnoReal > 0), isNotEmpty, reason: 'turno até 22h48');
    expect(dias.where((d) => d.extras100 > 0), isNotEmpty, reason: 'domingo trabalhado');
    expect(dias.where((d) => d.saldo < 0 && d.temBatidas), isNotEmpty, reason: 'saída antecipada');
    expect(dias.where((d) => d.extras50 > 0).length, greaterThan(3));
    expect(exemplos.where((b) => b.origem == OrigemBatida.inclusaoManual), hasLength(1));
    expect(exemplos.where((b) => b.desconsiderada), hasLength(1));
    expect(exemplos.where((b) => b.foiAjustada && !b.desconsiderada), hasLength(1));
    expect(exemplos.where((b) => b.origem == OrigemBatida.semVerificacao), isNotEmpty);
    // Nenhum dia útil ficou sem batidas (não pode aparecer "falta" no exemplo).
    expect(dias.where((d) => d.previsto > 0 && !d.temBatidas), isEmpty);
    // Todas as jornadas fecham (número par de batidas válidas).
    expect(jornadas.every((j) => j.fim != null), isTrue);
  });
}
