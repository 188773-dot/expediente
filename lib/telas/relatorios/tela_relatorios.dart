import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import 'package:expediente/core/tema.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/formatos.dart';
import 'package:expediente/estado/ponto_controller.dart';
import 'package:expediente/estado/relogio.dart';
import 'package:expediente/servicos/espelho_pdf.dart';
import 'package:expediente/widgets/comuns.dart';

/// Relatórios: espelho de ponto do mês em PDF, para ver, imprimir ou compartilhar.
class TelaRelatorios extends StatefulWidget {
  const TelaRelatorios({super.key});

  @override
  State<TelaRelatorios> createState() => _TelaRelatoriosState();
}

class _TelaRelatoriosState extends State<TelaRelatorios> {
  late DateTime _mes = context.read<Relogio>().agora().inicioDoMes;
  bool _incluirDinheiro = true;
  bool _gerando = false;

  Future<void> _gerar({required bool compartilhar}) async {
    final ponto = context.read<PontoController>();
    final agora = context.read<Relogio>().agora();
    setState(() => _gerando = true);
    try {
      final fim = DateTime(_mes.year, _mes.month, _mes.diasNoMes);
      final bytes = await gerarEspelhoPdf(
        perfil: ponto.perfil,
        mes: _mes,
        dias: ponto.resumosEntre(_mes, fim, agora),
        todasAsBatidas: ponto.batidas,
        financeiro: _incluirDinheiro && ponto.perfil.contrato.salario > 0 ? ponto.financeiro(_mes, agora) : null,
        geradoEm: agora,
      );
      final nome = 'espelho-de-ponto-${_mes.year}-${_mes.month.toString().padLeft(2, '0')}.pdf';
      if (compartilhar) {
        await Printing.sharePdf(bytes: bytes, filename: nome);
      } else {
        await Printing.layoutPdf(onLayout: (_) async => bytes, name: nome);
      }
    } on Object catch (e) {
      if (mounted) mostrarMensagem(context, 'Não foi possível gerar o PDF: $e');
    } finally {
      if (mounted) setState(() => _gerando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ponto = context.watch<PontoController>();
    final agora = context.read<Relogio>().agora();
    final fim = DateTime(_mes.year, _mes.month, _mes.diasNoMes);
    final dias = ponto.resumosEntre(_mes, fim, agora).where((d) => !d.data.isAfter(agora)).toList();
    final batidas = dias.fold(0, (s, d) => s + d.batidas.length);
    final ajustadas = dias.expand((d) => d.batidas).where((b) => b.foiAjustada).length;
    final saldo = dias.fold(0, (s, d) => s + d.saldo);
    final primeiroMes = ponto.inicioDosRegistros(agora).inicioDoMes;

    return Scaffold(
      appBar: AppBar(title: const Text('Relatórios')),
      body: ListaDeCartoes(
        rodape: Espaco.g,
        children: [
          CartaoSecao(
            titulo: 'Espelho de ponto',
            icone: Icons.picture_as_pdf_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Mês anterior',
                      onPressed: _mes.isAfter(primeiroMes) ? () => setState(() => _mes = _mes.somarMeses(-1)) : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(child: Text(formatarMesAno(_mes), textAlign: TextAlign.center)),
                    IconButton(
                      tooltip: 'Próximo mês',
                      onPressed: _mes.isBefore(agora.inicioDoMes) ? () => setState(() => _mes = _mes.somarMeses(1)) : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                LinhaValor('Batidas', '$batidas'),
                LinhaValor('Ajustadas', '$ajustadas'),
                Row(children: [const Expanded(child: Text('Saldo')), TextoSaldo(saldo)]),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Incluir estimativa financeira'),
                  value: _incluirDinheiro,
                  onChanged: (v) => setState(() => _incluirDinheiro = v),
                ),
                const SizedBox(height: Espaco.p),
                FilledButton.icon(
                  onPressed: _gerando ? null : () => _gerar(compartilhar: false),
                  icon: const Icon(Icons.visibility_outlined),
                  label: const Text('Ver e imprimir'),
                ),
                const SizedBox(height: Espaco.p),
                OutlinedButton.icon(
                  onPressed: _gerando ? null : () => _gerar(compartilhar: true),
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('Compartilhar PDF'),
                ),
                if (_gerando) const Padding(padding: EdgeInsets.only(top: Espaco.p), child: LinearProgressIndicator()),
              ],
            ),
          ),
          const Text(
            'O espelho mostra cada batida, os ajustes com justificativa e os totais. Use para conferir com o '
            'espelho da empresa. O PDF é gerado no aparelho.',
          ),
        ],
      ),
    );
  }
}
