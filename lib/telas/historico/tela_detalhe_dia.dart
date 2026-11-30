import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:expediente/core/rotas.dart';
import 'package:expediente/core/tema.dart';
import 'package:expediente/dominio/batida.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/formatos.dart';
import 'package:expediente/estado/ponto_controller.dart';
import 'package:expediente/estado/relogio.dart';
import 'package:expediente/widgets/comuns.dart';

/// Detalhe do dia: linha do tempo das batidas e o resumo das horas.
class TelaDetalheDia extends StatelessWidget {
  const TelaDetalheDia({super.key, required this.data});

  final DateTime data;

  @override
  Widget build(BuildContext context) {
    final ponto = context.watch<PontoController>();
    final agora = context.read<Relogio>().agora();
    final resumo = ponto.resumoDoDia(data, agora);
    // Desconsideradas também aparecem (riscadas): o histórico é completo.
    final desconsideradas = ponto.batidas.where((b) => b.desconsiderada && b.momento.mesmoDia(data)).toList();

    return Scaffold(
      appBar: AppBar(title: Text(formatarDataPorExtenso(data))),
      floatingActionButton: data.isAfter(agora)
          ? null
          : FloatingActionButton.extended(
              heroTag: null, // divide a pilha com o Histórico: sem animação "hero" entre os dois
              onPressed: () => context.push(Rotas.incluirBatida(data)),
              icon: const Icon(Icons.add_alarm),
              label: const Text('Incluir batida'),
            ),
      body: ListaDeCartoes(
        children: [
          CartaoSecao(
            titulo: 'Batidas',
            icone: Icons.timeline,
            child: resumo.batidas.isEmpty && desconsideradas.isEmpty
                ? Text(resumo.previsto == 0 ? 'Dia de folga, sem batidas.' : 'Nenhuma batida neste dia.')
                : Column(
                    children: [
                      for (final (i, b) in resumo.batidas.indexed)
                        _ItemLinhaDoTempo(batida: b, tipo: resumo.tipoDa(i), ultimo: i == resumo.batidas.length - 1),
                      for (final b in desconsideradas) _ItemLinhaDoTempo(batida: b, tipo: null, ultimo: true),
                    ],
                  ),
          ),
          CartaoSecao(
            titulo: 'Resumo',
            icone: Icons.summarize_outlined,
            child: Column(
              children: [
                LinhaValor('Previsto', formatarDuracao(resumo.previsto)),
                LinhaValor('Trabalhado', formatarDuracao(resumo.trabalhado)),
                if (resumo.intervalo > 0) LinhaValor('Intervalo', formatarDuracao(resumo.intervalo)),
                if (resumo.noturnoReal > 0)
                  LinhaValor(
                    'Adicional noturno',
                    formatarDuracao(resumo.noturnoComputado),
                    detalhe: '${formatarDuracao(resumo.noturnoReal)} entre 22h e 5h (hora noturna de 52min30s)',
                  ),
                if (resumo.extras50 > 0) LinhaValor('Extras 50%', formatarDuracao(resumo.extras50)),
                if (resumo.extras100 > 0) LinhaValor('Extras 100%', formatarDuracao(resumo.extras100)),
                const Divider(),
                Row(
                  children: [
                    Expanded(child: Text('Saldo', style: Theme.of(context).textTheme.titleMedium)),
                    TextoSaldo(resumo.saldo, estilo: Theme.of(context).textTheme.titleMedium),
                  ],
                ),
              ],
            ),
          ),
          if (resumo.alertas.isNotEmpty)
            CartaoSecao(
              titulo: 'Atenção',
              icone: Icons.warning_amber_rounded,
              child: Column(children: [for (final a in resumo.alertas) Aviso(a.mensagem)]),
            ),
        ],
      ),
    );
  }
}

class _ItemLinhaDoTempo extends StatelessWidget {
  const _ItemLinhaDoTempo({required this.batida, required this.tipo, required this.ultimo});

  final Batida batida;
  final TipoBatida? tipo;
  final bool ultimo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final riscado = batida.desconsiderada ? const TextStyle(decoration: TextDecoration.lineThrough) : null;
    final detalhes = [
      batida.origem.rotulo,
      if (batida.foiAjustada && batida.momento != batida.registradaEm)
        'original ${formatarHorario(batida.registradaEm)}',
      if (batida.desconsiderada) 'desconsiderada',
      if (batida.ajustes.lastOrNull case final a?) '"${a.justificativa}"'
      else if (batida.justificativaInclusao case final j?) '"$j"',
    ];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 32,
            child: Column(
              children: [
                Icon(
                  switch (batida.origem) {
                    .rostoVerificado => Icons.verified_user,
                    .semVerificacao => Icons.touch_app,
                    .inclusaoManual => Icons.edit_calendar,
                  },
                  size: 20,
                  color: batida.verificada ? tema.colorScheme.positivo : tema.colorScheme.atencao,
                ),
                if (!ultimo) Expanded(child: VerticalDivider(color: tema.colorScheme.outlineVariant)),
              ],
            ),
          ),
          Expanded(
            child: ListTile(
              contentPadding: const EdgeInsets.only(left: Espaco.p),
              title: Text('${formatarHorario(batida.momento)}  ${tipo?.rotulo ?? ''}', style: riscado),
              subtitle: Text(detalhes.join(' · ')),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => context.push(Rotas.ajustarBatida(batida.id)),
            ),
          ),
        ],
      ),
    );
  }
}
