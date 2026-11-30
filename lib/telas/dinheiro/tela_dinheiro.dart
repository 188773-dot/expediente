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

/// Dinheiro do mês: salário até agora, projeção, extras, noturno, DSR, descontos, líquido e FGTS.
class TelaDinheiro extends StatefulWidget {
  const TelaDinheiro({super.key});

  @override
  State<TelaDinheiro> createState() => _TelaDinheiroState();
}

class _TelaDinheiroState extends State<TelaDinheiro> {
  late DateTime _mes = context.read<Relogio>().agora().inicioDoMes;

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
    final fgtsTotal = fgtsAcumulado(contrato: contrato, agora: agora);
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Dinheiro'), actions: const [BotaoAjustes()]),
      body: ListaDeCartoes(
        rodape: Espaco.g,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Mês anterior',
                onPressed: _mes.isAfter(contrato.admissao) ? () => setState(() => _mes = _mes.somarMeses(-1)) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(formatarMesAno(_mes), textAlign: TextAlign.center, style: tema.textTheme.titleMedium),
              ),
              IconButton(
                tooltip: 'Próximo mês',
                onPressed: atual ? null : () => setState(() => _mes = _mes.somarMeses(1)),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          CartaoSecao(
            titulo: atual ? 'Ganho até agora' : 'Salário do mês',
            icone: Icons.trending_up,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(formatarMoeda(r.ganhoAteAgora), style: tema.textTheme.headlineMedium),
                const SizedBox(height: 4),
                LinearProgressIndicator(value: r.progressoDoMes.clamp(0, 1)),
                const SizedBox(height: 4),
                Text(
                  '${formatarDuracao(r.minutosCumpridos)} de ${formatarDuracao(r.minutosPrevistosNoMes)} previstas · '
                  'hora de trabalho: ${formatarMoeda(r.salarioHora.round())}',
                  style: tema.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          CartaoSecao(
            titulo: atual ? 'Projeção do mês' : 'Resumo do mês',
            icone: Icons.receipt_long_outlined,
            child: Column(
              children: [
                LinhaValor('Salário base', formatarMoeda(r.salarioBase)),
                if (r.bancoDeHoras)
                  const Aviso('Com banco de horas, as extras viram folga e não entram no pagamento.',
                      icone: Icons.info_outline)
                else ...[
                  if (r.minutosExtras50 > 0)
                    LinhaValor('Horas extras ${contratoPct(ponto, false)}', formatarMoeda(r.valorExtras50),
                        detalhe: formatarDuracao(r.minutosExtras50)),
                  if (r.minutosExtras100 > 0)
                    LinhaValor('Horas extras ${contratoPct(ponto, true)}', formatarMoeda(r.valorExtras100),
                        detalhe: formatarDuracao(r.minutosExtras100)),
                ],
                if (r.minutosNoturnos > 0)
                  LinhaValor('Adicional noturno (${contrato.percentualNoturno}%)', formatarMoeda(r.valorNoturno),
                      detalhe: '${formatarDuracao(r.minutosNoturnos)} em hora noturna'),
                if (r.valorDsr > 0)
                  LinhaValor('DSR sobre variáveis', formatarMoeda(r.valorDsr), detalhe: 'Lei 605/49'),
                if (r.descontoFaltas > 0)
                  LinhaValor('Faltas e atrasos', '−${formatarMoeda(r.descontoFaltas)}',
                      detalhe: formatarDuracao(r.minutosFaltantes), cor: tema.colorScheme.negativo),
                const Divider(),
                LinhaValor('Bruto', formatarMoeda(r.brutoProjetado), destaque: true),
                LinhaValor('INSS', '−${formatarMoeda(r.inss)}', detalhe: ponto.perfil.tabelaInss.vigencia),
                LinhaValor(
                  'IRRF',
                  '−${formatarMoeda(r.irrf.imposto)}',
                  detalhe: [
                    'base ${formatarMoeda(r.irrf.base)}',
                    if (r.irrf.usouDescontoSimplificado) 'desconto simplificado',
                    if (r.irrf.reducao > 0) 'redução de ${formatarMoeda(r.irrf.reducao)} (Lei 15.270/2025)',
                  ].join(' · '),
                ),
                const Divider(),
                LinhaValor('Líquido estimado', formatarMoeda(r.liquidoProjetado), destaque: true,
                    cor: tema.colorScheme.primary),
              ],
            ),
          ),
          CartaoSecao(
            titulo: 'FGTS',
            icone: Icons.account_balance_outlined,
            child: Column(
              children: [
                LinhaValor('Depósito deste mês (8%)', formatarMoeda(r.fgtsDoMes)),
                LinhaValor('Acumulado desde a admissão', formatarMoeda(fgtsTotal),
                    detalhe: 'Estimativa sem correção e sem saques'),
              ],
            ),
          ),
          CartaoSecao(
            titulo: 'Simuladores',
            icone: Icons.calculate_outlined,
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.beach_access_outlined),
                  title: const Text('Férias'),
                  subtitle: const Text('Com 1/3, venda de 10 dias e média das extras'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go(Rotas.ferias),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.card_giftcard_outlined),
                  title: const Text('13º salário'),
                  subtitle: const Text('1ª e 2ª parcela'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go(Rotas.decimoTerceiro),
                ),
              ],
            ),
          ),
          Text(
            'Valores estimados a partir das suas batidas e das tabelas de INSS e IRRF configuradas. '
            'O holerite da empresa pode ter outros itens (vale-transporte, benefícios, pensão…).',
            style: tema.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  static String contratoPct(PontoController ponto, bool descanso) =>
      '${descanso ? ponto.perfil.contrato.percentualExtraDescanso : ponto.perfil.contrato.percentualExtraDiaUtil}%';
}
