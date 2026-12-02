import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:expediente/core/rotas.dart';
import 'package:expediente/core/tema.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/formatos.dart';
import 'package:expediente/dominio/jornada.dart';
import 'package:expediente/estado/ponto_controller.dart';
import 'package:expediente/estado/relogio.dart';
import 'package:expediente/telas/estrutura.dart';
import 'package:expediente/widgets/comuns.dart';
import 'package:expediente/widgets/visuais.dart';

enum _Visao { lista, calendario }

/// Histórico do mês, em lista ou calendário. Tocar num dia abre o detalhe.
class TelaHistorico extends StatefulWidget {
  const TelaHistorico({super.key});

  @override
  State<TelaHistorico> createState() => _TelaHistoricoState();
}

class _TelaHistoricoState extends State<TelaHistorico> {
  late DateTime _mes = context.read<Relogio>().agora().inicioDoMes;
  var _visao = _Visao.lista;

  @override
  Widget build(BuildContext context) {
    final ponto = context.watch<PontoController>();
    final agora = context.read<Relogio>().agora();
    final fimDoMes = DateTime(_mes.year, _mes.month, _mes.diasNoMes);
    final ultimoDia = fimDoMes.isAfter(agora) ? agora.somenteData : fimDoMes;
    final primeiroRegistro = ponto.inicioDosRegistros(agora);
    final dias = ponto.resumosEntre(_mes, fimDoMes, agora);
    final passados = dias.where((d) => !d.data.isAfter(ultimoDia) && !d.data.isBefore(primeiroRegistro)).toList();
    final saldoDoMes = passados.fold(0, (s, d) => s + d.saldo);
    final podeAvancar = _mes.isBefore(agora.inicioDoMes);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Histórico'),
        actions: [
          IconButton(
            tooltip: 'Relatórios (espelho de ponto)',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => context.push(Rotas.relatorios),
          ),
          const BotaoAjustes(),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: null,
        tooltip: 'Incluir batida esquecida',
        onPressed: () => context.push(Rotas.incluirBatida(agora)),
        child: const Icon(Icons.add_alarm),
      ),
      body: LarguraDeLeitura(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Espaco.m),
              child: SeletorMes(
                titulo: formatarMesAno(_mes),
                cor: AbaApp.historico.cor,
                subtitulo: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('Saldo do mês: '),
                    PilulaSaldo(formatarSaldo(saldoDoMes), cor: Theme.of(context).colorScheme.doSaldo(saldoDoMes)),
                  ],
                ),
                aoVoltar: () => setState(() => _mes = _mes.somarMeses(-1)),
                aoAvancar: podeAvancar ? () => setState(() => _mes = _mes.somarMeses(1)) : null,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Espaco.m, vertical: Espaco.p),
              child: SegmentedButton<_Visao>(
                segments: const [
                  ButtonSegment(value: _Visao.lista, icon: Icon(Icons.view_list), label: Text('Lista')),
                  ButtonSegment(
                    value: _Visao.calendario,
                    icon: Icon(Icons.calendar_view_month),
                    label: Text('Calendário'),
                  ),
                ],
                selected: {_visao},
                onSelectionChanged: (v) => setState(() => _visao = v.single),
              ),
            ),
            Expanded(
              child: switch (_visao) {
                _Visao.lista =>
                  passados.isEmpty
                      ? const EstadoVazio(icone: Icons.event_busy, titulo: 'Nenhum dia registrado neste mês')
                      : _Lista(dias: passados.reversed.toList()),
                _Visao.calendario => _Calendario(mes: _mes, dias: dias, primeiroRegistro: primeiroRegistro),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Lista extends StatelessWidget {
  const _Lista({required this.dias});

  final List<ResumoDia> dias;

  @override
  Widget build(BuildContext context) => ListView.separated(
    padding: const EdgeInsets.only(bottom: 88),
    itemCount: dias.length,
    separatorBuilder: (_, _) => const Divider(height: 1),
    itemBuilder: (context, i) {
      final dia = dias[i];
      final horarios = dia.batidas.map((b) => formatarHorario(b.momento)).join(' · ');
      final ajustado = dia.batidas.any((b) => b.foiAjustada || !b.verificada);
      return ListTile(
        onTap: () => context.go(Rotas.dia(dia.data)),
        leading: CircleAvatar(
          backgroundColor: AbaApp.historico.cor.withValues(alpha: dia.previsto == 0 ? 0.06 : 0.14),
          child: Text(
            '${dia.data.day}',
            style: TextStyle(color: AbaApp.historico.cor, fontWeight: FontWeight.w700),
          ),
        ),
        title: Text(
          '${nomesDiasSemana[dia.data.weekday]}${dia.feriado ? ' · feriado' : ''}'
          '${dia.situacao == SituacaoDia.presumido ? ' · antes do app' : ''}',
        ),
        subtitle: Text(switch (dia) {
          ResumoDia(temBatidas: true) => horarios,
          ResumoDia(situacao: SituacaoDia.presumido) => 'Considerado cumprido',
          ResumoDia(previsto: 0) => 'Folga',
          _ => 'Sem batidas (falta)',
        }),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(formatarDuracao(dia.trabalhado), style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dia.alertas.isNotEmpty)
                  Icon(Icons.warning_amber_rounded, size: 16, color: Theme.of(context).colorScheme.atencao),
                if (ajustado) const Icon(Icons.edit_note, size: 16),
                const SizedBox(width: 2),
                PilulaSaldo(formatarSaldo(dia.saldo), cor: Theme.of(context).colorScheme.doSaldo(dia.saldo)),
              ],
            ),
          ],
        ),
      );
    },
  );
}

class _Calendario extends StatelessWidget {
  const _Calendario({required this.mes, required this.dias, required this.primeiroRegistro});

  final DateTime mes;
  final List<ResumoDia> dias;
  final DateTime primeiroRegistro;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final vazios = mes.weekday - 1; // a grade começa na segunda
    return ListView(
      padding: const EdgeInsets.fromLTRB(Espaco.m, 0, Espaco.m, 88),
      children: [
        Row(
          children: [
            for (final d in ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'])
              Expanded(
                child: Center(child: Text(d, style: tema.textTheme.labelSmall)),
              ),
          ],
        ),
        const SizedBox(height: 4),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          children: [
            for (var i = 0; i < vazios; i++) const SizedBox.shrink(),
            for (final dia in dias) _CelulaDia(dia: dia, antesDoApp: dia.data.isBefore(primeiroRegistro)),
          ],
        ),
        const SizedBox(height: Espaco.m),
        Wrap(
          spacing: Espaco.m,
          runSpacing: 4,
          children: [
            _Legenda(cor: tema.colorScheme.positivo, texto: 'Saldo positivo'),
            _Legenda(cor: tema.colorScheme.negativo, texto: 'Saldo negativo'),
            _Legenda(cor: tema.colorScheme.outline, texto: 'Em dia / folga'),
          ],
        ),
      ],
    );
  }
}

class _CelulaDia extends StatelessWidget {
  const _CelulaDia({required this.dia, required this.antesDoApp});

  final ResumoDia dia;
  final bool antesDoApp;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final futuro = dia.situacao == SituacaoDia.futuro;
    final cor = futuro || antesDoApp ? Colors.transparent : cores.doSaldo(dia.saldo).withValues(alpha: 0.25);
    return Material(
      color: dia.previsto == 0 ? cores.surfaceContainerHighest : cores.surfaceContainerLow,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: futuro ? null : () => context.go(Rotas.dia(dia.data)),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: cor,
            border: dia.feriado ? Border.all(color: cores.tertiary) : null,
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('${dia.data.day}', style: TextStyle(color: futuro ? cores.outline : null)),
              if (dia.temBatidas)
                Text(formatarDuracao(dia.trabalhado), style: const TextStyle(fontSize: 9), maxLines: 1),
            ],
          ),
        ),
      ),
    );
  }
}

class _Legenda extends StatelessWidget {
  const _Legenda({required this.cor, required this.texto});

  final Color cor;
  final String texto;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
      ),
      const SizedBox(width: 4),
      Text(texto, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
