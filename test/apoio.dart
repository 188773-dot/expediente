import 'package:expediente/dominio/batida.dart';
import 'package:expediente/dominio/jornada.dart';
import 'package:expediente/dominio/perfil.dart';

/// Ajudantes dos testes. 19/11/2026 é uma quinta-feira.
final quinta = DateTime(2026, 11, 19);

var _seq = 0;

Batida batida(DateTime momento, {OrigemBatida origem = OrigemBatida.rostoVerificado}) =>
    Batida(id: 'b${_seq++}', registradaEm: momento, origem: origem);

/// Batidas de um dia nos horários "8:00", "12:00"…
List<Batida> batidasNoDia(DateTime dia, List<String> horarios) => [
      for (final h in horarios)
        batida(DateTime(dia.year, dia.month, dia.day, int.parse(h.split(':')[0]), int.parse(h.split(':')[1]))),
    ];

const configPadrao = ConfiguracaoJornada(); // 5x2, 8h48, 1h de intervalo, tolerância 10 min

CalculadoraJornada calculadora({ConfiguracaoJornada config = configPadrao, Iterable<DateTime> feriados = const []}) =>
    CalculadoraJornada(CalendarioTrabalho(config: config, feriados: feriados));

Perfil perfilConfigurado({int salario = 500000, bool banco = false}) => Perfil(
      contrato: Contrato(salario: salario, admissao: DateTime(2024, 3, 1), bancoDeHoras: banco),
      nome: 'Ana',
      configurado: true,
      inicioDoControle: DateTime(2026, 11, 1),
    );
