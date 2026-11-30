import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:expediente/core/tema.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/ferias_e_13.dart';
import 'package:expediente/dominio/formatos.dart';
import 'package:expediente/estado/ponto_controller.dart';
import 'package:expediente/estado/relogio.dart';
import 'package:expediente/widgets/comuns.dart';

/// Média mensal das variáveis (extras, noturno, DSR) dos últimos meses fechados, até 12.
int mediaDasVariaveis(PontoController ponto, DateTime agora) {
  final inicio = ponto.inicioDosRegistros(agora).inicioDoMes;
  final valores = <int>[];
  for (var mes = agora.inicioDoMes.somarMeses(-1); !mes.isBefore(inicio) && valores.length < 12; mes = mes.somarMeses(-1)) {
    valores.add(ponto.financeiro(mes, agora).variaveis);
  }
  return valores.isEmpty ? 0 : (valores.reduce((a, b) => a + b) / valores.length).round();
}

class TelaSimuladorFerias extends StatefulWidget {
  const TelaSimuladorFerias({super.key});

  @override
  State<TelaSimuladorFerias> createState() => _TelaSimuladorFeriasState();
}

class _TelaSimuladorFeriasState extends State<TelaSimuladorFerias> {
  var _venderDezDias = false;
  var _incluirMedia = true;

  @override
  Widget build(BuildContext context) {
    final ponto = context.watch<PontoController>();
    final agora = context.read<Relogio>().agora();
    final perfil = ponto.perfil;
    final media = mediaDasVariaveis(ponto, agora);
    final s = simularFerias(
      salario: perfil.contrato.salario,
      mediaVariaveis: _incluirMedia ? media : 0,
      venderDezDias: _venderDezDias,
      inss: perfil.tabelaInss,
      irrf: perfil.tabelaIrrf,
      dependentes: perfil.contrato.dependentes,
    );
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Simulador de férias')),
      body: ListaDeCartoes(
        rodape: Espaco.g,
        children: [
          CartaoSecao(
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Vender 10 dias (abono pecuniário)'),
                  subtitle: const Text('Tira 20 dias e recebe 10 em dinheiro, sem INSS e IR (CLT, art. 143)'),
                  value: _venderDezDias,
                  onChanged: (v) => setState(() => _venderDezDias = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Incluir média das extras'),
                  subtitle: Text('Média mensal: ${formatarMoeda(media)}'),
                  value: _incluirMedia,
                  onChanged: (v) => setState(() => _incluirMedia = v),
                ),
              ],
            ),
          ),
          CartaoSecao(
            titulo: '${s.diasDeGozo} dias de descanso',
            icone: Icons.beach_access_outlined,
            child: Column(
              children: [
                LinhaValor('Férias', formatarMoeda(s.valorFerias)),
                LinhaValor('1/3 constitucional', formatarMoeda(s.tercoConstitucional)),
                if (_venderDezDias) ...[
                  LinhaValor('Abono (10 dias)', formatarMoeda(s.abonoPecuniario), detalhe: 'Isento'),
                  LinhaValor('1/3 do abono', formatarMoeda(s.tercoDoAbono), detalhe: 'Isento'),
                ],
                LinhaValor('INSS', '−${formatarMoeda(s.inss)}'),
                LinhaValor('IRRF', '−${formatarMoeda(s.irrf)}'),
                const Divider(),
                LinhaValor('Líquido a receber', formatarMoeda(s.liquido), destaque: true, cor: tema.colorScheme.primary),
              ],
            ),
          ),
          Text(
            'O pagamento deve sair até 2 dias antes do início das férias (CLT, art. 145). '
            'Estimativa: a empresa pode calcular médias de outro jeito.',
            style: tema.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class TelaSimuladorDecimoTerceiro extends StatefulWidget {
  const TelaSimuladorDecimoTerceiro({super.key});

  @override
  State<TelaSimuladorDecimoTerceiro> createState() => _TelaSimuladorDecimoTerceiroState();
}

class _TelaSimuladorDecimoTerceiroState extends State<TelaSimuladorDecimoTerceiro> {
  var _incluirMedia = true;

  @override
  Widget build(BuildContext context) {
    final ponto = context.watch<PontoController>();
    final agora = context.read<Relogio>().agora();
    final perfil = ponto.perfil;
    final media = mediaDasVariaveis(ponto, agora);
    final meses = mesesParaDecimoTerceiro(admissao: perfil.contrato.admissao, ano: agora.year);
    final s = simularDecimoTerceiro(
      salario: perfil.contrato.salario,
      meses: meses,
      mediaVariaveis: _incluirMedia ? media : 0,
      inss: perfil.tabelaInss,
      irrf: perfil.tabelaIrrf,
      dependentes: perfil.contrato.dependentes,
    );
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text('13º salário de ${agora.year}')),
      body: ListaDeCartoes(
        rodape: Espaco.g,
        children: [
          SwitchListTile(
            title: const Text('Incluir média das extras'),
            subtitle: Text('Média mensal: ${formatarMoeda(media)}'),
            value: _incluirMedia,
            onChanged: (v) => setState(() => _incluirMedia = v),
          ),
          CartaoSecao(
            titulo: '$meses/12 avos',
            icone: Icons.card_giftcard_outlined,
            child: Column(
              children: [
                LinhaValor('Valor integral', formatarMoeda(s.valorTotal), detalhe: 'Cada mês com 15 dias ou mais conta 1/12'),
                const Divider(),
                LinhaValor('1ª parcela', formatarMoeda(s.primeiraParcela), destaque: true, detalhe: 'Até 30 de novembro, sem descontos'),
                const Divider(),
                LinhaValor('INSS', '−${formatarMoeda(s.inss)}'),
                LinhaValor('IRRF', '−${formatarMoeda(s.irrf)}', detalhe: 'Tributação exclusiva sobre o total'),
                LinhaValor('Adiantamento (1ª parcela)', '−${formatarMoeda(s.primeiraParcela)}'),
                LinhaValor('2ª parcela', formatarMoeda(s.segundaParcela), destaque: true, detalhe: 'Até 20 de dezembro'),
                const Divider(),
                LinhaValor('Total líquido', formatarMoeda(s.liquidoTotal), destaque: true, cor: tema.colorScheme.primary),
              ],
            ),
          ),
          Text('Leis 4.090/62 e 4.749/65. Estimativa.', style: tema.textTheme.bodySmall),
        ],
      ),
    );
  }
}
