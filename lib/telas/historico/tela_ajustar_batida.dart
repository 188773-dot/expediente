import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:expediente/core/tema.dart';
import 'package:expediente/dominio/batida.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/formatos.dart';
import 'package:expediente/estado/ponto_controller.dart';
import 'package:expediente/estado/relogio.dart';
import 'package:expediente/widgets/comuns.dart';
import 'package:expediente/widgets/visuais.dart';

/// Ajustar uma batida (corrigir horário ou desconsiderar) ou incluir uma esquecida. A
/// justificativa é obrigatória e o registro original nunca é apagado.
class TelaAjustarBatida extends StatefulWidget {
  const TelaAjustarBatida.ajustar({super.key, required String this.id}) : data = null;

  const TelaAjustarBatida.incluir({super.key, required DateTime this.data}) : id = null;

  final String? id;
  final DateTime? data;

  @override
  State<TelaAjustarBatida> createState() => _TelaAjustarBatidaState();
}

enum _Acao { corrigir, desconsiderar }

class _TelaAjustarBatidaState extends State<TelaAjustarBatida> {
  final _form = GlobalKey<FormState>();
  final _justificativa = TextEditingController();
  late DateTime _momento;
  var _acao = _Acao.corrigir;
  bool _salvando = false;

  Batida? get _batida => widget.id == null ? null : context.read<PontoController>().encontrar(widget.id!);

  @override
  void initState() {
    super.initState();
    final agora = context.read<Relogio>().agora();
    final batida = _batida;
    if (batida != null) {
      _momento = batida.momento;
    } else {
      final dia = widget.data!.somenteData;
      // Sugere a hora atual (se for hoje) ou a entrada padrão.
      _momento = dia.mesmoDia(agora)
          ? DateTime(agora.year, agora.month, agora.day, agora.hour, agora.minute)
          : dia.noHorario(context.read<PontoController>().perfil.jornada.entradaPadrao);
    }
  }

  @override
  void dispose() {
    _justificativa.dispose();
    super.dispose();
  }

  Future<void> _escolherData() async {
    final agora = context.read<Relogio>().agora();
    final dia = await showDatePicker(
      context: context,
      initialDate: _momento,
      firstDate: DateTime(agora.year - 2),
      lastDate: agora,
    );
    if (dia != null) setState(() => _momento = dia.noHorario(_momento.minutosDoDia));
  }

  Future<void> _escolherHora() async {
    final minutos = await escolherHorario(context, _momento.minutosDoDia);
    if (minutos != null) setState(() => _momento = _momento.somenteData.noHorario(minutos));
  }

  Future<void> _salvar() async {
    if (!_form.currentState!.validate()) return;
    final ponto = context.read<PontoController>();
    final agora = context.read<Relogio>().agora();
    final justificativa = _justificativa.text;
    setState(() => _salvando = true);
    try {
      final batida = _batida;
      if (batida == null) {
        await ponto.incluir(momento: _momento, justificativa: justificativa, agora: agora);
      } else if (_acao == _Acao.desconsiderar) {
        await ponto.desconsiderar(
          id: batida.id,
          justificativa: justificativa,
          agora: agora,
          desconsiderar: !batida.desconsiderada,
        );
      } else {
        await ponto.ajustarHorario(id: batida.id, novoMomento: _momento, justificativa: justificativa, agora: agora);
      }
      if (!mounted) return;
      mostrarMensagem(context, 'Salvo. O registro original continua no histórico.');
      context.pop();
    } on ArgumentError catch (e) {
      if (!mounted) return;
      setState(() => _salvando = false);
      mostrarMensagem(context, '${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final batida = context.watch<PontoController>().encontrar(widget.id ?? '');
    final incluindo = widget.id == null;
    if (!incluindo && batida == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const LarguraDeLeitura(
          child: EstadoVazio(icone: Icons.search_off, titulo: 'Batida não encontrada'),
        ),
      );
    }
    final agora = context.read<Relogio>().agora();
    final mexeNoHorario = incluindo || _acao == _Acao.corrigir;

    return Scaffold(
      appBar: AppBar(title: Text(incluindo ? 'Incluir batida' : 'Ajustar batida')),
      body: LarguraDeLeitura(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(Espaco.m),
            children: [
              if (batida != null) ...[
                CartaoSecao(
                  titulo: 'Registro original',
                  icone: Icons.lock_outline,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${formatarData(batida.registradaEm)} às ${formatarRelogio(batida.registradaEm)}'),
                      Text(batida.origem.rotulo, style: Theme.of(context).textTheme.bodySmall),
                      if (batida.justificativaInclusao case final j?) Text('Inclusão: "$j"'),
                      for (final a in batida.ajustes)
                        Text(
                          '${formatarData(a.feitoEm)}: ${switch (a) {
                            AjusteBatida(desconsiderar: true) => 'desconsiderada',
                            AjusteBatida(:final novoMomento?) => 'horário → ${formatarHorario(novoMomento)}',
                            _ => 'voltou a valer',
                          }} — "${a.justificativa}"',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: Espaco.m),
                SegmentedButton<_Acao>(
                  segments: [
                    const ButtonSegment(
                      value: _Acao.corrigir,
                      icon: Icon(Icons.schedule),
                      label: Text('Corrigir horário'),
                    ),
                    ButtonSegment(
                      value: _Acao.desconsiderar,
                      icon: const Icon(Icons.block),
                      label: Text(batida.desconsiderada ? 'Voltar a valer' : 'Desconsiderar'),
                    ),
                  ],
                  selected: {_acao},
                  onSelectionChanged: (v) => setState(() => _acao = v.single),
                ),
                const SizedBox(height: Espaco.m),
              ],
              if (mexeNoHorario)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _escolherData,
                        icon: const Icon(Icons.event),
                        label: Text(formatarData(_momento)),
                      ),
                    ),
                    const SizedBox(width: Espaco.p),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _escolherHora,
                        icon: const Icon(Icons.schedule),
                        label: Text(formatarHorario(_momento)),
                      ),
                    ),
                  ],
                ),
              if (mexeNoHorario && _momento.isAfter(agora)) const Aviso('O horário não pode estar no futuro.'),
              const SizedBox(height: Espaco.m),
              TextFormField(
                controller: _justificativa,
                maxLines: 3,
                maxLength: 200,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Justificativa (obrigatória)',
                  hintText: 'Ex.: esqueci de bater na volta do almoço',
                ),
                validator: (texto) =>
                    (texto ?? '').trim().length < 5 ? 'Explique o motivo (pelo menos 5 letras).' : null,
              ),
              const SizedBox(height: Espaco.m),
              FilledButton.icon(
                onPressed: _salvando || (mexeNoHorario && _momento.isAfter(agora)) ? null : _salvar,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Salvar'),
              ),
              const SizedBox(height: Espaco.p),
              const Text(
                'Nada é apagado: o horário original e cada ajuste ficam guardados e aparecem no espelho de ponto.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
