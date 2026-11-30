import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/tabelas_tributarias.dart';

// ---------------------------------------------------------------------------------------------
// Períodos de férias (CLT, arts. 130, 134 e 137)
// ---------------------------------------------------------------------------------------------

/// Em que pé está um período aquisitivo.
sealed class SituacaoFerias {
  const SituacaoFerias();
}

/// Ainda acumulando: faltam [dias] para completar 12 meses.
final class EmAquisicao extends SituacaoFerias {
  const EmAquisicao(this.dias);
  final int dias;
}

/// Pode tirar. Precisa começar até [limite] (faltam [dias]) para terminar dentro do prazo.
final class Disponivel extends SituacaoFerias {
  const Disponivel({required this.limite, required this.dias});
  final DateTime limite;
  final int dias;
}

/// Ainda dá para começar, mas 30 dias já não cabem até o fim do [prazo]: os dias que passarem dele
/// são pagos em dobro (art. 137 e Súmula 81 do TST). Faltam [dias] para o prazo acabar.
final class PrazoEstourando extends SituacaoFerias {
  const PrazoEstourando({required this.prazo, required this.dias});
  final DateTime prazo;
  final int dias;
}

/// O período concessivo acabou em [prazo] sem as férias: devidas em dobro (art. 137).
final class Vencida extends SituacaoFerias {
  const Vencida(this.prazo);
  final DateTime prazo;
}

final class Gozada extends SituacaoFerias {
  const Gozada();
}

@immutable
final class PeriodoFerias {
  const PeriodoFerias({
    required this.indice,
    required this.inicioAquisitivo,
    required this.fimAquisitivo,
    required this.fimConcessivo,
    required this.gozado,
  });

  final int indice;
  final DateTime inicioAquisitivo;
  final DateTime fimAquisitivo;

  /// Fim do período concessivo: 12 meses depois do aquisitivo para o empregador conceder.
  final DateTime fimConcessivo;

  final bool gozado;

  /// Último dia para começar 30 dias de férias e terminar dentro do período concessivo.
  DateTime get limiteParaIniciar => fimConcessivo.somarDias(-29);

  SituacaoFerias situacao(DateTime hoje) {
    final dia = hoje.somenteData;
    if (gozado) return const Gozada();
    if (!dia.isAfter(fimAquisitivo)) return EmAquisicao(dia.diasAte(fimAquisitivo) + 1);
    if (dia.isAfter(fimConcessivo)) return Vencida(fimConcessivo);
    if (dia.isAfter(limiteParaIniciar)) return PrazoEstourando(prazo: fimConcessivo, dias: dia.diasAte(fimConcessivo));
    return Disponivel(limite: limiteParaIniciar, dias: dia.diasAte(limiteParaIniciar));
  }
}

/// Períodos aquisitivos desde a [admissao] até o que está em curso hoje.
List<PeriodoFerias> periodosDeFerias({required DateTime admissao, required DateTime hoje, Set<int> gozadas = const {}}) {
  final inicio = admissao.somenteData;
  final periodos = <PeriodoFerias>[];
  for (var k = 0;; k++) {
    final inicioAquisitivo = inicio.somarMeses(12 * k);
    if (inicioAquisitivo.isAfter(hoje)) break;
    periodos.add(PeriodoFerias(
      indice: k,
      inicioAquisitivo: inicioAquisitivo,
      fimAquisitivo: inicio.somarMeses(12 * (k + 1)).somarDias(-1),
      fimConcessivo: inicio.somarMeses(12 * (k + 2)).somarDias(-1),
      gozado: gozadas.contains(k),
    ));
  }
  return periodos;
}

// ---------------------------------------------------------------------------------------------
// Simulador de férias
// ---------------------------------------------------------------------------------------------

typedef SimulacaoFerias = ({
  int diasDeGozo,
  int valorFerias,
  int tercoConstitucional,
  int abonoPecuniario,
  int tercoDoAbono,
  int inss,
  int irrf,
  int liquido,
});

/// Férias com 1/3 (art. 7º, XVII, CF) e, se [venderDezDias], abono pecuniário de 10 dias com o seu
/// 1/3 (art. 143), que não tem INSS nem IRRF. [mediaVariaveis] é a média mensal de extras e
/// adicionais, que integra a remuneração das férias.
SimulacaoFerias simularFerias({
  required int salario,
  int mediaVariaveis = 0,
  int dias = 30,
  bool venderDezDias = false,
  required TabelaInss inss,
  required TabelaIrrf irrf,
  int dependentes = 0,
}) {
  final remuneracao = salario + mediaVariaveis;
  final diasDeGozo = venderDezDias ? math.min(dias, 20) : dias;
  final valorFerias = (remuneracao / 30 * diasDeGozo).round();
  final terco = (valorFerias / 3).round();
  final abono = venderDezDias ? (remuneracao / 30 * 10).round() : 0;
  final tercoAbono = (abono / 3).round();

  final tributavel = valorFerias + terco;
  final descontoInss = inss.calcular(tributavel);
  final descontoIrrf = irrf.calcular(rendimento: tributavel, inss: descontoInss, dependentes: dependentes).imposto;

  return (
    diasDeGozo: diasDeGozo,
    valorFerias: valorFerias,
    tercoConstitucional: terco,
    abonoPecuniario: abono,
    tercoDoAbono: tercoAbono,
    inss: descontoInss,
    irrf: descontoIrrf,
    liquido: tributavel + abono + tercoAbono - descontoInss - descontoIrrf,
  );
}

// ---------------------------------------------------------------------------------------------
// Simulador de 13º (Leis 4.090/62 e 4.749/65)
// ---------------------------------------------------------------------------------------------

/// Meses que contam para o 13º no [ano]: cada mês com 15 dias ou mais de contrato vale 1/12.
/// Os meses ainda por vir contam (é uma projeção até dezembro).
int mesesParaDecimoTerceiro({required DateTime admissao, required int ano}) {
  var meses = 0;
  for (var mes = 1; mes <= 12; mes++) {
    final inicioMes = DateTime(ano, mes);
    final fimMes = DateTime(ano, mes, inicioMes.diasNoMes);
    if (admissao.isAfter(fimMes)) continue;
    final inicio = admissao.isAfter(inicioMes) ? admissao.somenteData : inicioMes;
    if (inicio.diasAte(fimMes) + 1 >= 15) meses++;
  }
  return meses;
}

typedef SimulacaoDecimoTerceiro = ({
  int meses,
  int valorTotal,
  int primeiraParcela,
  int inss,
  int irrf,
  int segundaParcela,
  int liquidoTotal,
});

/// A 1ª parcela (até 30/11) é metade do valor, sem descontos. A 2ª (até 20/12) desconta INSS e IRRF
/// sobre o valor total (tributação exclusiva) e o que já foi adiantado.
SimulacaoDecimoTerceiro simularDecimoTerceiro({
  required int salario,
  required int meses,
  int mediaVariaveis = 0,
  required TabelaInss inss,
  required TabelaIrrf irrf,
  int dependentes = 0,
}) {
  final total = ((salario + mediaVariaveis) * meses / 12).round();
  final primeira = (total / 2).round();
  final descontoInss = inss.calcular(total);
  final descontoIrrf = irrf.calcular(rendimento: total, inss: descontoInss, dependentes: dependentes).imposto;
  final segunda = total - primeira - descontoInss - descontoIrrf;
  return (
    meses: meses,
    valorTotal: total,
    primeiraParcela: primeira,
    inss: descontoInss,
    irrf: descontoIrrf,
    segundaParcela: segunda,
    liquidoTotal: primeira + segunda,
  );
}
