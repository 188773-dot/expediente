import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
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

enum _Periodo { semana, mes }

/// Gráficos: horas extras (semana/mês), evolução do banco de horas e mapa de calor do ano.
class TelaGraficos extends StatefulWidget {
  const TelaGraficos({super.key});

  @override
  State<TelaGraficos> createState() => _TelaGraficosState();
}

class _TelaGraficosState extends State<TelaGraficos> {
  var _periodo = _Periodo.semana;

  @override
  Widget build(BuildContext context) {
    final ponto = context.watch<PontoController>();
    final agora = context.read<Relogio>().agora();
    final hoje = agora.somenteData;
    final (inicio, fim) = switch (_periodo) {
      .semana => (hoje.inicioDaSemana, hoje.inicioDaSemana.somarDias(6)),
      .mes => (hoje.inicioDoMes, DateTime(hoje.year, hoje.month, hoje.diasNoMes)),
    };
    final dias = ponto.resumosEntre(inicio, fim, agora);
    final banco = ponto.banco(agora);
    final inicioAno = DateTime(hoje.year - 1, hoje.month, hoje.day + 1);
    final ano = ponto.resumosEntre(inicioAno, hoje, agora);
    final primeiroRegistro = ponto.inicioDosRegistros(agora);

    return Scaffold(
      appBar: AppBar(title: const Text('Gráficos'), actions: const [BotaoAjustes()]),
      body: ListaDeCartoes(
        rodape: Espaco.g,
        children: [
          SegmentedButton<_Periodo>(
            segments: const [
              ButtonSegment(value: _Periodo.semana, label: Text('Esta semana')),
              ButtonSegment(value: _Periodo.mes, label: Text('Este mês')),
            ],
            selected: {_periodo},
            onSelectionChanged: (v) => setState(() => _periodo = v.single),
          ),
          CartaoSecao(
            titulo: 'Horas extras por dia',
            icone: Icons.more_time,
            cor: AbaApp.graficos.cor,
            child: _GraficoExtras(dias: dias, periodo: _periodo),
          ),
          CartaoSecao(
            titulo: ponto.perfil.contrato.bancoDeHoras ? 'Banco de horas' : 'Saldo de horas acumulado',
            icone: Icons.savings_outlined,
            cor: AbaApp.graficos.cor,
            acao: TextoSaldo(banco.saldo, estilo: Theme.of(context).textTheme.titleSmall),
            aoTocar: () => context.go(Rotas.direitos),
            child: banco.evolucao.length < 2
                ? const Text('O gráfico aparece depois de alguns dias com batidas.')
                : _GraficoBanco(evolucao: banco.evolucao),
          ),
          CartaoSecao(
            titulo: 'Horas trabalhadas nos últimos 12 meses',
            icone: Icons.grid_on,
            cor: AbaApp.graficos.cor,
            child: _MapaDeCalor(dias: ano, primeiroRegistro: primeiroRegistro),
          ),
        ],
      ),
    );
  }
}

/// Barras empilhadas: extras a 50% (base) e a 100% (topo). Uma escala só (horas).
class _GraficoExtras extends StatelessWidget {
  const _GraficoExtras({required this.dias, required this.periodo});

  final List<ResumoDia> dias;
  final _Periodo periodo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    const cor50 = Marca.verdeAgua;
    const cor100 = Marca.terracota;
    final total50 = dias.fold(0, (s, d) => s + d.extras50);
    final total100 = dias.fold(0, (s, d) => s + d.extras100);
    final maximo = dias.map((d) => d.extras).fold(0, math.max);
    final teto = math.max(2.0, (maximo / 60).ceilToDouble());
    final largura = periodo == _Periodo.semana ? 16.0 : 6.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Total: ${formatarDuracao(total50 + total100)}', style: tema.textTheme.headlineSmall),
        const SizedBox(height: Espaco.p),
        Wrap(
          spacing: Espaco.m,
          children: [
            _ItemLegenda(cor: cor50, texto: 'Dia útil (50%) · ${formatarDuracao(total50)}'),
            _ItemLegenda(cor: cor100, texto: 'Descanso/feriado (100%) · ${formatarDuracao(total100)}'),
          ],
        ),
        const SizedBox(height: Espaco.m),
        SizedBox(
          height: 180,
          child: BarChart(
            BarChartData(
              maxY: teto,
              alignment: BarChartAlignment.spaceAround,
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: 1,
                getDrawingHorizontalLine: (_) => FlLine(color: tema.colorScheme.outlineVariant, strokeWidth: 0.5),
              ),
              borderData: FlBorderData(show: false),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => tema.colorScheme.inverseSurface,
                  getTooltipItem: (grupo, _, _, _) {
                    final dia = dias[grupo.x];
                    return BarTooltipItem(
                      '${formatarDiaMes(dia.data)}\n${formatarDuracao(dia.extras)} extras',
                      TextStyle(color: tema.colorScheme.onInverseSurface, fontSize: 12),
                    );
                  },
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    interval: 1,
                    getTitlesWidget: (valor, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text('${valor.toInt()}h', style: tema.textTheme.labelSmall),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (valor, meta) {
                      final dia = dias[valor.toInt()].data;
                      final mostrar = periodo == _Periodo.semana || dia.day == 1 || dia.day % 5 == 0;
                      return SideTitleWidget(
                        meta: meta,
                        child: Text(
                          !mostrar
                              ? ''
                              : (periodo == _Periodo.semana
                                    ? nomesDiasSemana[dia.weekday]!.substring(0, 3)
                                    : '${dia.day}'),
                          style: tema.textTheme.labelSmall,
                        ),
                      );
                    },
                  ),
                ),
              ),
              barGroups: [
                for (final (i, dia) in dias.indexed)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: dia.extras / 60,
                        width: largura,
                        color: Colors.transparent,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                        rodStackItems: [
                          BarChartRodStackItem(0, dia.extras50 / 60, cor50),
                          // 2px de "respiro" entre os segmentos, na cor da superfície.
                          if (dia.extras100 > 0 && dia.extras50 > 0)
                            BarChartRodStackItem(dia.extras50 / 60, dia.extras50 / 60 + 0.03, tema.colorScheme.surface),
                          BarChartRodStackItem(
                            dia.extras50 / 60 + (dia.extras50 > 0 ? 0.03 : 0),
                            dia.extras / 60,
                            cor100,
                          ),
                        ],
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _GraficoBanco extends StatelessWidget {
  const _GraficoBanco({required this.evolucao});

  final List<({DateTime data, int saldo})> evolucao;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final pontos = evolucao.length > 120 ? evolucao.sublist(evolucao.length - 120) : evolucao;
    final valores = pontos.map((p) => p.saldo / 60);
    // Eixo em passos "redondos" (1, 2, 5, 10, 20… horas), com no máximo 4 faixas. O mínimo e o
    // máximo caem em múltiplos do passo, para os rótulos das pontas não ficarem um sobre o outro.
    final menor = math.min(0.0, valores.reduce(math.min));
    final maior = math.max(1.0, valores.reduce(math.max));
    final passo = [
      1,
      2,
      5,
      10,
      20,
      50,
      100,
      200,
      500,
    ].firstWhere((p) => (maior - menor) / p <= 4, orElse: () => 1000).toDouble();
    final minimo = (menor / passo).floorToDouble() * passo;
    final maximo = (maior / passo).ceilToDouble() * passo;
    return SizedBox(
      height: 180,
      child: LineChart(
        LineChartData(
          minY: minimo,
          maxY: maximo,
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (v) => FlLine(
              color: v == 0 ? tema.colorScheme.outline : tema.colorScheme.outlineVariant,
              strokeWidth: v == 0 ? 1 : 0.5,
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => tema.colorScheme.inverseSurface,
              getTooltipItems: (tocados) => [
                for (final t in tocados)
                  LineTooltipItem(
                    '${formatarDiaMes(pontos[t.x.toInt()].data)}\n${formatarSaldo(pontos[t.x.toInt()].saldo)}',
                    TextStyle(color: tema.colorScheme.onInverseSurface, fontSize: 12),
                  ),
              ],
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: math.max(1, (pontos.length / 4).floorToDouble()),
                maxIncluded: false, // a última data colava na anterior
                getTitlesWidget: (v, meta) => SideTitleWidget(
                  meta: meta,
                  child: Text(formatarDiaMes(pontos[v.toInt()].data), style: tema.textTheme.labelSmall),
                ),
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 44,
                interval: passo,
                getTitlesWidget: (v, meta) => SideTitleWidget(
                  meta: meta,
                  child: Text('${v.toInt()}h', style: tema.textTheme.labelSmall, maxLines: 1, softWrap: false),
                ),
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [for (final (i, p) in pontos.indexed) FlSpot(i.toDouble(), p.saldo / 60)],
              color: Marca.azul,
              barWidth: 2,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(show: true, color: Marca.azul.withValues(alpha: 0.14)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mapa de calor estilo "contribuições": colunas = semanas, linhas = dias da semana. Uma só cor,
/// mais escura quanto mais horas.
class _MapaDeCalor extends StatelessWidget {
  const _MapaDeCalor({required this.dias, required this.primeiroRegistro});

  final List<ResumoDia> dias;
  final DateTime primeiroRegistro;

  static const _celula = 12.0;
  static const _espaco = 2.0;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final semanas = (dias.first.data.weekday - 1 + dias.length + 6) ~/ 7;
    final largura = semanas * (_celula + _espaco);
    final total = dias.where((d) => !d.data.isBefore(primeiroRegistro)).fold(0, (s, d) => s + d.trabalhado);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${formatarDuracao(total)} registradas', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: Espaco.p),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true, // começa mostrando as semanas mais recentes
          child: Tooltip(
            message: 'Cada quadrado é um dia; quanto mais escuro, mais horas trabalhadas',
            child: CustomPaint(
              size: Size(largura, 7 * (_celula + _espaco)),
              painter: _PintorMapa(
                dias: dias,
                primeiroRegistro: primeiroRegistro,
                vazio: cores.surfaceContainerHighest,
                cor: Marca.verdeAgua,
              ),
            ),
          ),
        ),
        const SizedBox(height: Espaco.p),
        Row(
          children: [
            Text('Menos', style: Theme.of(context).textTheme.labelSmall),
            for (final n in [0.0, 0.25, 0.5, 0.75, 1.0])
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                width: _celula,
                height: _celula,
                decoration: BoxDecoration(
                  color: n == 0
                      ? cores.surfaceContainerHighest
                      : Color.lerp(cores.surfaceContainerHighest, Marca.verdeAgua, n),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            Text('Mais', style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ],
    );
  }
}

class _PintorMapa extends CustomPainter {
  _PintorMapa({required this.dias, required this.primeiroRegistro, required this.vazio, required this.cor});

  final List<ResumoDia> dias;
  final DateTime primeiroRegistro;
  final Color vazio;
  final Color cor;

  @override
  void paint(Canvas canvas, Size size) {
    const passo = _MapaDeCalor._celula + _MapaDeCalor._espaco;
    final deslocamento = dias.first.data.weekday - 1;
    final tinta = Paint();
    for (final (i, dia) in dias.indexed) {
      final posicao = i + deslocamento;
      final coluna = posicao ~/ 7;
      final linha = posicao % 7;
      final horas = dia.data.isBefore(primeiroRegistro) ? 0 : dia.trabalhado / 60;
      // 4 degraus: até 4h, 8h, 10h, mais.
      final nivel = switch (horas) {
        <= 0 => 0.0,
        < 4 => 0.25,
        < 8 => 0.5,
        < 10 => 0.75,
        _ => 1.0,
      };
      tinta.color = nivel == 0 ? vazio : Color.lerp(vazio, cor, nivel)!;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(coluna * passo, linha * passo, _MapaDeCalor._celula, _MapaDeCalor._celula),
          const Radius.circular(2),
        ),
        tinta,
      );
    }
  }

  @override
  bool shouldRepaint(_PintorMapa antigo) =>
      antigo.dias != dias || antigo.cor != cor || antigo.vazio != vazio || antigo.primeiroRegistro != primeiroRegistro;
}

class _ItemLegenda extends StatelessWidget {
  const _ItemLegenda({required this.cor, required this.texto});

  final Color cor;
  final String texto;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(2)),
      ),
      const SizedBox(width: 4),
      Flexible(child: Text(texto, style: Theme.of(context).textTheme.bodySmall)),
    ],
  );
}
