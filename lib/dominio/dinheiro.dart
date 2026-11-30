import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/jornada.dart';
import 'package:expediente/dominio/perfil.dart';
import 'package:expediente/dominio/tabelas_tributarias.dart';

/// Estimativa do mês. Valores em centavos, tempos em minutos.
@immutable
final class ResumoFinanceiro {
  const ResumoFinanceiro({
    required this.mes,
    required this.salarioBase,
    required this.salarioHora,
    required this.minutosPrevistosNoMes,
    required this.minutosCumpridos,
    required this.ganhoAteAgora,
    required this.minutosExtras50,
    required this.minutosExtras100,
    required this.minutosNoturnos,
    required this.minutosFaltantes,
    required this.valorExtras50,
    required this.valorExtras100,
    required this.valorNoturno,
    required this.valorDsr,
    required this.descontoFaltas,
    required this.brutoProjetado,
    required this.inss,
    required this.irrf,
    required this.liquidoProjetado,
    required this.fgtsDoMes,
    required this.bancoDeHoras,
  });

  final DateTime mes;
  final int salarioBase;

  /// Salário ÷ divisor mensal (ex.: 220 para 44h), em centavos (com fração).
  final double salarioHora;

  final int minutosPrevistosNoMes;
  final int minutosCumpridos;

  /// Quanto já foi "ganho" até agora: a parte do salário proporcional às horas cumpridas, mais
  /// extras, adicional noturno e DSR, menos as faltas.
  final int ganhoAteAgora;

  final int minutosExtras50;
  final int minutosExtras100;
  final int minutosNoturnos;
  final int minutosFaltantes;

  final int valorExtras50;
  final int valorExtras100;
  final int valorNoturno;

  /// Reflexo das extras e do adicional noturno no descanso semanal remunerado.
  final int valorDsr;
  final int descontoFaltas;

  /// Salário + variáveis − faltas, se o resto do mês sair como previsto.
  final int brutoProjetado;
  final int inss;
  final CalculoIrrf irrf;
  final int liquidoProjetado;
  final int fgtsDoMes;

  /// Com banco de horas, extras e faltas vão para o banco e não aparecem em dinheiro.
  final bool bancoDeHoras;

  int get valorExtras => valorExtras50 + valorExtras100;

  int get variaveis => valorExtras + valorNoturno + valorDsr;

  double get progressoDoMes => minutosPrevistosNoMes == 0 ? 0 : minutosCumpridos / minutosPrevistosNoMes;
}

/// Calcula o resumo financeiro do mês a partir dos dias já resumidos (do dia 1 ao último dia).
ResumoFinanceiro calcularMes({
  required Perfil perfil,
  required CalendarioTrabalho calendario,
  required List<ResumoDia> dias,
  required DateTime agora,
}) {
  final contrato = perfil.contrato;
  final mes = (dias.isEmpty ? agora : dias.first.data).inicioDoMes;
  final salarioHora = contrato.salario / perfil.jornada.divisorMensal;
  final hoje = agora.somenteData;
  final admissao = contrato.admissao.somenteData;

  var previstoNoMes = 0;
  var cumprido = 0;
  var extras50 = 0;
  var extras100 = 0;
  var noturnos = 0;
  var faltantes = 0;
  for (final d in dias) {
    if (d.data.isBefore(admissao)) continue;
    previstoNoMes += d.previsto;
    if (d.situacao == SituacaoDia.futuro) continue;
    cumprido += math.min(d.trabalhado, d.previsto);
    extras50 += d.extras50;
    extras100 += d.extras100;
    noturnos += d.noturnoComputado;
    // Só conta como falta o dia que já terminou.
    if (d.data.isBefore(hoje) && d.situacao == SituacaoDia.registrado) faltantes += d.faltante;
  }

  final banco = contrato.bancoDeHoras;
  double valorHoras(int minutos, int adicional) => minutos / 60 * salarioHora * (1 + adicional / 100);

  final valorExtras50 = banco ? 0 : valorHoras(extras50, contrato.percentualExtraDiaUtil).round();
  final valorExtras100 = banco ? 0 : valorHoras(extras100, contrato.percentualExtraDescanso).round();
  final valorNoturno = (noturnos / 60 * salarioHora * contrato.percentualNoturno / 100).round();
  final descontoFaltas = banco ? 0 : (faltantes / 60 * salarioHora).round();

  // DSR (Lei 605/49): variáveis ÷ dias úteis × domingos e feriados do mês.
  final diasDoMes = diasEntre(mes, DateTime(mes.year, mes.month, mes.diasNoMes)).toList();
  final descansos = diasDoMes.where(calendario.ehDescanso).length;
  final uteis = diasDoMes.length - descansos;
  final valorDsr = uteis == 0 ? 0 : ((valorExtras50 + valorExtras100 + valorNoturno) / uteis * descansos).round();

  // Mês de admissão: o salário é proporcional aos dias de contrato.
  final diasDeContrato = diasDoMes.where((d) => !d.isBefore(admissao)).length;
  final salarioDoMes = (contrato.salario * diasDeContrato / diasDoMes.length).round();

  final parteDoSalario = previstoNoMes == 0
      ? (salarioDoMes * (hoje.day / mes.diasNoMes)).round()
      : (salarioDoMes * cumprido / previstoNoMes).round();
  final variaveis = valorExtras50 + valorExtras100 + valorNoturno + valorDsr;

  final bruto = math.max(0, salarioDoMes + variaveis - descontoFaltas);
  final inss = perfil.tabelaInss.calcular(bruto);
  final irrf = perfil.tabelaIrrf.calcular(rendimento: bruto, inss: inss, dependentes: contrato.dependentes);

  return ResumoFinanceiro(
    mes: mes,
    salarioBase: contrato.salario,
    salarioHora: salarioHora,
    minutosPrevistosNoMes: previstoNoMes,
    minutosCumpridos: cumprido,
    ganhoAteAgora: math.max(0, parteDoSalario + variaveis - descontoFaltas),
    minutosExtras50: extras50,
    minutosExtras100: extras100,
    minutosNoturnos: noturnos,
    minutosFaltantes: faltantes,
    valorExtras50: valorExtras50,
    valorExtras100: valorExtras100,
    valorNoturno: valorNoturno,
    valorDsr: valorDsr,
    descontoFaltas: descontoFaltas,
    brutoProjetado: bruto,
    inss: inss,
    irrf: irrf,
    liquidoProjetado: bruto - inss - irrf.imposto,
    fgtsDoMes: (bruto * aliquotaFgts / 100).round(),
    bancoDeHoras: banco,
  );
}

/// FGTS acumulado estimado desde a admissão: 8% do bruto de cada mês. Para os meses que o app
/// conhece, usa o bruto calculado ([brutoPorMes], chave = primeiro dia do mês); para os outros, o
/// salário atual. Não inclui correção (TR + juros) nem saques.
int fgtsAcumulado({required Contrato contrato, required DateTime agora, Map<DateTime, int> brutoPorMes = const {}}) {
  final admissao = contrato.admissao.somenteData;
  var mes = admissao.inicioDoMes;
  final fim = agora.inicioDoMes;
  var total = 0.0;
  while (!mes.isAfter(fim)) {
    var bruto = (brutoPorMes[mes] ?? contrato.salario).toDouble();
    if (mes == admissao.inicioDoMes) {
      // Primeiro mês: proporcional aos dias de contrato.
      bruto = bruto * (mes.diasNoMes - admissao.day + 1) / mes.diasNoMes;
    }
    total += bruto * aliquotaFgts / 100;
    mes = DateTime(mes.year, mes.month + 1);
  }
  return total.round();
}
