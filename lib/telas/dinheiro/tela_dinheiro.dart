import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:expediente/core/rotas.dart';
import 'package:expediente/core/tema.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/dinheiro.dart';
import 'package:expediente/dominio/formatos.dart';
import 'package:expediente/estado/ponto_controller.dart';
import 'package:expediente/estado/relogio.dart';
import 'package:expediente/telas/estrutura.dart';
import 'package:expediente/widgets/comuns.dart';
import 'package:expediente/widgets/visuais.dart';

/// Dinheiro do mês: o ganho até agora em destaque, três números-resumo (bruto, descontos,
/// líquido) e o detalhamento (extras, noturno, DSR, INSS, IRRF) num bloco que abre e fecha.
class TelaDinheiro extends StatefulWidget {
  const TelaDinheiro({super.key});

  @override
  State<TelaDinheiro> createState() => _TelaDinheiroState();
}

class _TelaDinheiroState extends State<TelaDinheiro> {
  late DateTime _mes = context.read<Relogio>().agora().inicioDoMes;

  static const _cor = Marca.verde;

  @override
  Widget build(BuildContext context) {
    final ponto = context.watch<PontoController>();
    final agora = context.read<Relogio>().agora();
    final contrato = ponto.perfil.contrato;
    final atual = _mes == agora.inicioDoMes;

    if (contrato.salario == 0) {
      return Scaffold(
        appBar: AppBar(title: const Text('Dinheiro'), actions: const [BotaoAjustes()]),
        body: EstadoVazio(
          icone: Icons.payments_outlined,
          titulo: 'Informe seu salário',
          texto: 'Com o salário, o app estima quanto você já ganhou, extras, descontos e o líquido.',
          acao: FilledButton(
            onPressed: () => context.push(Rotas.ajustesSecao(.contrato)),
            child: const Text('Ir para Contrato'),
          ),
        ),
      );
    }

    final r = ponto.financeiro(_mes, agora);
    final descontos = r.inss + r.irrf.imposto + r.descontoFaltas;
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Dinheiro'), actions: const [BotaoAjustes()]),
      body: ListaDeCartoes(
        rodape: Espaco.g,
        children: [
          SeletorMes(
            titulo: formatarMesAno(_mes),
            cor: _cor,
            aoVoltar: _mes.isAfter(contrato.admissao) ? () => setState(() => _mes = _mes.somarMeses(-1)) : null,
            aoAvancar: atual ? null : () => setState(() => _mes = _mes.somarMeses(1)),
          ),
          PainelDestaque(
            cor: _cor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(atual ? 'Ganho até agora' : 'Salário do mês', style: const TextStyle(fontSize: 15)),
                const SizedBox(height: 4),
                Text(formatarMoeda(r.ganhoAteAgora),
                    style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: r.progressoDoMes.clamp(0, 1),
                    minHeight: 8,
                    color: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    PilulaInfo(
                      '${formatarDuracao(r.minutosCumpridos)} de ${formatarDuracao(r.minutosPrevistosNoMes)}',
                      icone: Icons.timelapse,
                    ),
                    PilulaInfo('Hora: ${formatarMoeda(r.salarioHora.round())}', icone: Icons.schedule),
                  ],
                ),
              ],
            ),
          ),
          LinhaDeIndicadores(
            children: [
              IndicadorResumo(
                icone: Icons.add_card_outlined,
                rotulo: 'Bruto',
                valor: formatarMoeda(r.brutoProjetado),
                cor: Marca.azul,
              ),
              IndicadorResumo(
                icone: Icons.remove_circle_outline,
                rotulo: 'Descontos',
                valor: formatarMoeda(descontos),
                cor: Marca.terracota,
              ),
              IndicadorResumo(
                icone: Icons.account_balance_wallet_outlined,
                rotulo: 'Líquido estimado',
                valor: formatarMoeda(r.liquidoProjetado),
                cor: _cor,
              ),
            ],
          ),
          Card(
            child: Column(
              children: [
                ExpansionTile(
                  leading: const IconeColorido(Icons.trending_up, cor: _cor, tamanho: 30),
                  title: const Text('Ganhos do mês'),
                  subtitle: Text(formatarMoeda(r.brutoProjetado)),
                  childrenPadding: const EdgeInsets.fromLTRB(Espaco.m, 0, Espaco.m, Espaco.m),
                  children: [
                    LinhaValor('Salário base', formatarMoeda(r.salarioBase)),
                    if (r.bancoDeHoras)
                      const Aviso('Com banco de horas, as extras viram folga e não entram no pagamento.',
                          icone: Icons.info_outline)
                    else ...[
                      if (r.minutosExtras50 > 0)
                        LinhaValor('Horas extras ${contrato.percentualExtraDiaUtil}%', formatarMoeda(r.valorExtras50),
                            detalhe: formatarDuracao(r.minutosExtras50)),
                      if (r.minutosExtras100 > 0)
                        LinhaValor('Horas extras ${contrato.percentualExtraDescanso}%',
                            formatarMoeda(r.valorExtras100), detalhe: formatarDuracao(r.minutosExtras100)),
                    ],
                    if (r.minutosNoturnos > 0)
                      LinhaValor('Adicional noturno (${contrato.percentualNoturno}%)', formatarMoeda(r.valorNoturno),
                          detalhe: '${formatarDuracao(r.minutosNoturnos)} em hora noturna'),
                    if (r.valorDsr > 0)
                      LinhaValor('DSR sobre variáveis', formatarMoeda(r.valorDsr), detalhe: 'Lei 605/49'),
                  ],
                ),
                const Divider(height: 1),
                ExpansionTile(
                  leading: const IconeColorido(Icons.trending_down, cor: Marca.terracota, tamanho: 30),
                  title: const Text('Descontos'),
                  subtitle: Text(formatarMoeda(descontos)),
                  childrenPadding: const EdgeInsets.fromLTRB(Espaco.m, 0, Espaco.m, Espaco.m),
                  children: [
                    if (r.descontoFaltas > 0)
                      LinhaValor('Faltas e atrasos', '−${formatarMoeda(r.descontoFaltas)}',
                          detalhe: formatarDuracao(r.minutosFaltantes), cor: tema.colorScheme.negativo),
                    LinhaValor('INSS', '−${formatarMoeda(r.inss)}', detalhe: 'Tabela ${ponto.perfil.tabelaInss.vigencia}'),
                    LinhaValor(
                      'IRRF',
                      '−${formatarMoeda(r.irrf.imposto)}',
                      detalhe: [
                        'base ${formatarMoeda(r.irrf.base)}',
                        if (r.irrf.usouDescontoSimplificado) 'desconto simplificado',
                        if (r.irrf.reducao > 0) 'redução de ${formatarMoeda(r.irrf.reducao)} (Lei 15.270/2025)',
                      ].join(' · '),
                    ),
                  ],
                ),
              ],
            ),
          ),
          LinhaDeIndicadores(
            children: [
              IndicadorResumo(
                icone: Icons.savings_outlined,
                rotulo: 'FGTS deste mês (8%)',
                valor: formatarMoeda(r.fgtsDoMes),
                cor: Marca.verdeAgua,
              ),
              IndicadorResumo(
                icone: Icons.account_balance_outlined,
                rotulo: 'FGTS acumulado',
                valor: formatarMoeda(fgtsAcumulado(contrato: contrato, agora: agora)),
                detalhe: 'Sem correção e saques',
                cor: Marca.verdeAgua,
              ),
            ],
          ),
          LinhaDeIndicadores(
            children: [
              IndicadorResumo(
                icone: Icons.beach_access_outlined,
                rotulo: 'Simulador',
                valor: 'Férias',
                detalhe: '1/3 e venda de 10 dias',
                cor: Marca.lavanda,
                aoTocar: () => context.go(Rotas.ferias),
              ),
              IndicadorResumo(
                icone: Icons.card_giftcard_outlined,
                rotulo: 'Simulador',
                valor: '13º salário',
                detalhe: '1ª e 2ª parcela',
                cor: Marca.areia,
                aoTocar: () => context.go(Rotas.decimoTerceiro),
              ),
            ],
          ),
          Text(
            'Estimativa a partir das suas batidas e das tabelas de INSS e IRRF. O holerite pode ter outros itens.',
            style: tema.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
