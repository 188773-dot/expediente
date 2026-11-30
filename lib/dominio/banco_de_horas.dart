import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/jornada.dart';

/// Um crédito de horas gerado num dia, com prazo para ser compensado.
@immutable
final class CreditoBanco {
  const CreditoBanco({required this.data, required this.minutos, required this.restante, required this.vencimento});

  final DateTime data;
  final int minutos;

  /// O que ainda não foi compensado.
  final int restante;

  /// Último dia para compensar. Depois disso, o saldo deve ser pago como hora extra.
  final DateTime vencimento;

  CreditoBanco consumir(int quanto) =>
      CreditoBanco(data: data, minutos: minutos, restante: restante - quanto, vencimento: vencimento);

  int diasParaVencer(DateTime hoje) => hoje.diasAte(vencimento);
}

@immutable
final class SituacaoBanco {
  const SituacaoBanco({
    required this.creditosAtivos,
    required this.vencidos,
    required this.debito,
    required this.evolucao,
  });

  /// Créditos ainda dentro do prazo, do que vence primeiro ao último.
  final List<CreditoBanco> creditosAtivos;

  /// Minutos que venceram sem compensar (deveriam ter sido pagos como extra).
  final int vencidos;

  /// Horas devidas ao empregador que nenhum crédito cobriu.
  final int debito;

  /// Saldo do banco ao fim de cada dia (para o gráfico).
  final List<({DateTime data, int saldo})> evolucao;

  int get saldo => creditosAtivos.fold(0, (s, c) => s + c.restante) - debito;

  CreditoBanco? get proximoVencimento => creditosAtivos.firstOrNull;

  /// Créditos que vencem em até [dias] dias.
  List<CreditoBanco> vencendoEm(DateTime hoje, int dias) =>
      [for (final c in creditosAtivos) if (c.diasParaVencer(hoje) <= dias) c];
}

/// Calcula o banco de horas: cada saldo positivo vira um crédito com validade de [validadeMeses];
/// cada saldo negativo consome primeiro os créditos mais antigos (que vencem antes).
SituacaoBanco calcularBanco({required List<ResumoDia> dias, required int validadeMeses, required DateTime hoje}) {
  final ordenados = [...dias]..sort((a, b) => a.data.compareTo(b.data));
  var creditos = <CreditoBanco>[];
  var vencidos = 0;
  var debito = 0;
  final evolucao = <({DateTime data, int saldo})>[];

  void expirarAte(DateTime dia) {
    final restantes = <CreditoBanco>[];
    for (final c in creditos) {
      if (c.vencimento.isBefore(dia)) {
        vencidos += c.restante;
      } else {
        restantes.add(c);
      }
    }
    creditos = restantes;
  }

  for (final dia in ordenados) {
    // Só dias encerrados e registrados entram no banco: o dia de hoje ainda pode mudar.
    if (dia.situacao != SituacaoDia.registrado || !dia.encerrado || !dia.data.isBefore(hoje)) continue;
    expirarAte(dia.data);
    final saldo = dia.saldo;
    if (saldo > 0) {
      // Um crédito novo primeiro quita o débito em aberto.
      final quitado = math.min(debito, saldo);
      debito -= quitado;
      if (saldo > quitado) {
        creditos.add(CreditoBanco(
          data: dia.data,
          minutos: saldo - quitado,
          restante: saldo - quitado,
          vencimento: dia.data.somarMeses(validadeMeses),
        ));
      }
    } else if (saldo < 0) {
      var aCompensar = -saldo;
      final atualizados = <CreditoBanco>[];
      for (final c in creditos) {
        if (aCompensar == 0) {
          atualizados.add(c);
          continue;
        }
        final usado = math.min(c.restante, aCompensar);
        aCompensar -= usado;
        if (c.restante > usado) atualizados.add(c.consumir(usado));
      }
      creditos = atualizados;
      debito += aCompensar;
    }
    evolucao.add((data: dia.data, saldo: creditos.fold(0, (s, c) => s + c.restante) - debito));
  }
  expirarAte(hoje.somenteData);

  return SituacaoBanco(
    creditosAtivos: creditos..sort((a, b) => a.vencimento.compareTo(b.vencimento)),
    vencidos: vencidos,
    debito: debito,
    evolucao: evolucao,
  );
}
