import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:expediente/core/dependencias.dart';
import 'package:expediente/core/tema.dart';
import 'package:expediente/dados/cliente_http.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/ferias_e_13.dart';
import 'package:expediente/dominio/formatos.dart';
import 'package:expediente/dominio/perfil.dart';
import 'package:expediente/widgets/comuns.dart';

/// Formulários do perfil. Os mesmos widgets servem às Boas-vindas e aos Ajustes: recebem o
/// perfil atual e devolvem o perfil alterado em [aoMudar] (quem chama decide quando gravar).
typedef AoMudarPerfil = ValueChanged<Perfil>;

// ---------------------------------------------------------------------------------------------
// Contrato
// ---------------------------------------------------------------------------------------------

class FormContrato extends StatefulWidget {
  const FormContrato({super.key, required this.perfil, required this.aoMudar, this.mostrarFerias = false});

  final Perfil perfil;
  final AoMudarPerfil aoMudar;

  /// Nos Ajustes, mostra os períodos de férias para marcar os já tirados.
  final bool mostrarFerias;

  @override
  State<FormContrato> createState() => _FormContratoState();
}

class _FormContratoState extends State<FormContrato> {
  late final _nome = TextEditingController(text: widget.perfil.nome);
  late final _salario = TextEditingController(
    text: widget.perfil.contrato.salario == 0 ? '' : formatarMoeda(widget.perfil.contrato.salario).replaceAll('R\$ ', ''),
  );

  Contrato get _contrato => widget.perfil.contrato;

  void _mudarContrato(Contrato c) => widget.aoMudar(widget.perfil.copyWith(contrato: c));

  Contrato _copiar({
    int? salario,
    DateTime? admissao,
    int? dependentes,
    int? extraUtil,
    int? extraDescanso,
    int? noturno,
    bool? banco,
    int? validade,
  }) =>
      Contrato(
        salario: salario ?? _contrato.salario,
        admissao: admissao ?? _contrato.admissao,
        dependentes: dependentes ?? _contrato.dependentes,
        percentualExtraDiaUtil: extraUtil ?? _contrato.percentualExtraDiaUtil,
        percentualExtraDescanso: extraDescanso ?? _contrato.percentualExtraDescanso,
        percentualNoturno: noturno ?? _contrato.percentualNoturno,
        bancoDeHoras: banco ?? _contrato.bancoDeHoras,
        validadeBancoMeses: validade ?? _contrato.validadeBancoMeses,
      );

  @override
  void dispose() {
    _nome.dispose();
    _salario.dispose();
    super.dispose();
  }

  Future<void> _escolherAdmissao() async {
    final hoje = DateTime.now();
    final data = await showDatePicker(
      context: context,
      initialDate: _contrato.admissao.isAfter(hoje) ? hoje : _contrato.admissao,
      firstDate: DateTime(hoje.year - 50),
      lastDate: hoje,
      helpText: 'Data de admissão',
    );
    if (data != null) _mudarContrato(_copiar(admissao: data));
  }

  @override
  Widget build(BuildContext context) {
    final hoje = DateTime.now().somenteData;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _nome,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Como quer ser chamado (opcional)'),
          onChanged: (v) => widget.aoMudar(widget.perfil.copyWith(nome: v.trim())),
        ),
        const SizedBox(height: Espaco.m),
        TextField(
          controller: _salario,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          decoration: const InputDecoration(labelText: 'Salário bruto mensal', prefixText: 'R\$ '),
          onChanged: (v) => _mudarContrato(_copiar(salario: lerMoeda(v) ?? 0)),
        ),
        const SizedBox(height: Espaco.p),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.event),
          title: const Text('Data de admissão'),
          subtitle: Text(formatarData(_contrato.admissao)),
          onTap: _escolherAdmissao,
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.family_restroom),
          title: const Text('Dependentes para o IR'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Menos',
                onPressed: _contrato.dependentes == 0 ? null : () => _mudarContrato(_copiar(dependentes: _contrato.dependentes - 1)),
                icon: const Icon(Icons.remove),
              ),
              Text('${_contrato.dependentes}'),
              IconButton(
                tooltip: 'Mais',
                onPressed: () => _mudarContrato(_copiar(dependentes: _contrato.dependentes + 1)),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        _SeletorPercentual(
          rotulo: 'Extras em dia útil',
          valor: _contrato.percentualExtraDiaUtil,
          opcoes: const [50, 60, 70, 75, 80, 100],
          aoMudar: (v) => _mudarContrato(_copiar(extraUtil: v)),
        ),
        _SeletorPercentual(
          rotulo: 'Extras em descanso/feriado',
          valor: _contrato.percentualExtraDescanso,
          opcoes: const [50, 100, 150],
          aoMudar: (v) => _mudarContrato(_copiar(extraDescanso: v)),
        ),
        _SeletorPercentual(
          rotulo: 'Adicional noturno',
          valor: _contrato.percentualNoturno,
          opcoes: const [20, 25, 30, 35, 40, 50],
          aoMudar: (v) => _mudarContrato(_copiar(noturno: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('A empresa usa banco de horas'),
          subtitle: const Text('Extras viram folga em vez de pagamento'),
          value: _contrato.bancoDeHoras,
          onChanged: (v) => _mudarContrato(_copiar(banco: v)),
        ),
        if (_contrato.bancoDeHoras)
          _SeletorPercentual(
            rotulo: 'Validade das horas do banco',
            valor: _contrato.validadeBancoMeses,
            opcoes: const [1, 3, 6, 12],
            sufixo: ' meses',
            aoMudar: (v) => _mudarContrato(_copiar(validade: v)),
          ),
        if (widget.mostrarFerias) ...[
          const Divider(),
          Text('Férias já tiradas', style: Theme.of(context).textTheme.titleSmall),
          for (final p in periodosDeFerias(admissao: _contrato.admissao, hoje: hoje, gozadas: widget.perfil.feriasGozadas))
            if (!p.fimAquisitivo.isAfter(hoje))
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${formatarData(p.inicioAquisitivo)} a ${formatarData(p.fimAquisitivo)}'),
                value: p.gozado,
                onChanged: (v) {
                  final novas = {...widget.perfil.feriasGozadas};
                  v == true ? novas.add(p.indice) : novas.remove(p.indice);
                  widget.aoMudar(widget.perfil.copyWith(feriasGozadas: novas));
                },
              ),
        ],
      ],
    );
  }
}

class _SeletorPercentual extends StatelessWidget {
  const _SeletorPercentual({
    required this.rotulo,
    required this.valor,
    required this.opcoes,
    required this.aoMudar,
    this.sufixo = '%',
  });

  final String rotulo;
  final int valor;
  final List<int> opcoes;
  final ValueChanged<int> aoMudar;
  final String sufixo;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(rotulo),
        trailing: DropdownButton<int>(
          value: valor,
          items: [
            for (final o in {...opcoes, valor}.toList()..sort()) DropdownMenuItem(value: o, child: Text('$o$sufixo')),
          ],
          onChanged: (v) => v == null ? null : aoMudar(v),
        ),
      );
}

// ---------------------------------------------------------------------------------------------
// Jornada e escala
// ---------------------------------------------------------------------------------------------

class FormJornada extends StatelessWidget {
  const FormJornada({super.key, required this.perfil, required this.aoMudar});

  final Perfil perfil;
  final AoMudarPerfil aoMudar;

  ConfiguracaoJornada get _j => perfil.jornada;

  void _mudar(ConfiguracaoJornada j) => aoMudar(perfil.copyWith(jornada: j));

  @override
  Widget build(BuildContext context) {
    final doze = _j.escala == TipoEscala.dozePorTrintaESeis;
    Future<void> horario(String titulo, int atual, ConfiguracaoJornada Function(int) aplicar) async {
      final novo = await escolherHorario(context, atual, titulo: titulo);
      if (novo != null) _mudar(aplicar(novo));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Escala', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: Espaco.p),
        SegmentedButton<TipoEscala>(
          segments: [for (final e in TipoEscala.values) ButtonSegment(value: e, label: Text(e.rotulo))],
          selected: {_j.escala},
          onSelectionChanged: (v) {
            final escala = v.single;
            final s = escala.sugestao;
            _mudar(_j.copyWith(
              escala: escala,
              minutosPorDia: s.minutosPorDia,
              diasDeTrabalho: s.diasDeTrabalho,
              cargaSemanal: s.cargaSemanal,
              diaDeDescanso: escala == TipoEscala.seisPorUm ? DateTime.sunday : null,
              inicioCiclo12x36: () => escala == TipoEscala.dozePorTrintaESeis ? DateTime.now().somenteData : null,
            ));
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: Espaco.p),
          child: Text(_j.escala.descricao, style: Theme.of(context).textTheme.bodySmall),
        ),
        if (doze)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_repeat),
            title: const Text('Um dia de plantão (para calcular o ciclo)'),
            subtitle: Text(_j.inicioCiclo12x36 == null ? 'Não informado' : formatarData(_j.inicioCiclo12x36!)),
            onTap: () async {
              final hoje = DateTime.now();
              final data = await showDatePicker(
                context: context,
                initialDate: _j.inicioCiclo12x36 ?? hoje,
                firstDate: DateTime(hoje.year - 1),
                lastDate: DateTime(hoje.year + 1),
              );
              if (data != null) _mudar(_j.copyWith(inicioCiclo12x36: () => data));
            },
          )
        else ...[
          Text('Dias de trabalho', style: Theme.of(context).textTheme.titleSmall),
          Wrap(
            spacing: 4,
            children: [
              for (var d = DateTime.monday; d <= DateTime.sunday; d++)
                FilterChip(
                  label: Text(nomesDiasSemana[d]!.substring(0, 3)),
                  selected: _j.diasDeTrabalho.contains(d),
                  onSelected: (v) {
                    final dias = {..._j.diasDeTrabalho};
                    v ? dias.add(d) : dias.remove(d);
                    if (dias.isNotEmpty) _mudar(_j.copyWith(diasDeTrabalho: dias));
                  },
                ),
            ],
          ),
        ],
        const SizedBox(height: Espaco.p),
        _LinhaHorario(
          icone: Icons.timelapse,
          titulo: 'Horas por dia',
          valor: formatarDuracao(_j.minutosPorDia),
          aoTocar: () => horario('Horas de trabalho por dia', _j.minutosPorDia, (m) => _j.copyWith(minutosPorDia: m)),
        ),
        _LinhaHorario(
          icone: Icons.login,
          titulo: 'Entrada padrão',
          valor: formatarMinutosDoDia(_j.entradaPadrao),
          aoTocar: () => horario('Entrada padrão', _j.entradaPadrao, (m) => _j.copyWith(entradaPadrao: m)),
        ),
        _LinhaHorario(
          icone: Icons.restaurant,
          titulo: 'Início do almoço',
          valor: formatarMinutosDoDia(_j.inicioAlmoco),
          aoTocar: () => horario('Início do almoço', _j.inicioAlmoco, (m) => _j.copyWith(inicioAlmoco: m)),
        ),
        _LinhaHorario(
          icone: Icons.free_breakfast_outlined,
          titulo: 'Intervalo',
          valor: formatarDuracao(_j.intervaloMinimo),
          aoTocar: () => horario('Duração do intervalo', _j.intervaloMinimo, (m) => _j.copyWith(intervaloMinimo: m.clamp(60, 120))),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.tune),
          title: const Text('Tolerância diária'),
          subtitle: const Text('Diferença que não conta como extra nem atraso (art. 58)'),
          trailing: DropdownButton<int>(
            value: _j.toleranciaDiaria,
            items: [for (final t in [0, 5, 10]) DropdownMenuItem(value: t, child: Text('$t min'))],
            onChanged: (v) => v == null ? null : _mudar(_j.copyWith(toleranciaDiaria: v)),
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.date_range),
          title: const Text('Carga semanal (contrato)'),
          subtitle: Text('Divisor do salário-hora: ${_j.divisorMensal}'),
          trailing: DropdownButton<int>(
            value: _j.cargaSemanal,
            items: [
              for (final c in {30, 36, 40, 42, 44, _j.cargaSemanal}.toList()..sort())
                DropdownMenuItem(value: c, child: Text('${c}h')),
            ],
            onChanged: (v) => v == null ? null : _mudar(_j.copyWith(cargaSemanal: v)),
          ),
        ),
      ],
    );
  }
}

class _LinhaHorario extends StatelessWidget {
  const _LinhaHorario({required this.icone, required this.titulo, required this.valor, required this.aoTocar});

  final IconData icone;
  final String titulo;
  final String valor;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icone),
        title: Text(titulo),
        trailing: Text(valor, style: Theme.of(context).textTheme.titleMedium),
        onTap: aoTocar,
      );
}

// ---------------------------------------------------------------------------------------------
// Endereços e trajeto
// ---------------------------------------------------------------------------------------------

class FormEnderecos extends StatelessWidget {
  const FormEnderecos({super.key, required this.perfil, required this.aoMudar});

  final Perfil perfil;
  final AoMudarPerfil aoMudar;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Usados só para o clima em casa e o tempo de trajeto. Nenhuma localização em tempo real '
              'é coletada: o app nunca usa o GPS.'),
          const SizedBox(height: Espaco.m),
          _CampoEndereco(
            rotulo: 'Casa',
            icone: Icons.home_outlined,
            endereco: perfil.casa,
            aoMudar: (e) => aoMudar(perfil.copyWith(casa: () => e)),
          ),
          _CampoEndereco(
            rotulo: 'Trabalho',
            icone: Icons.business_outlined,
            endereco: perfil.trabalho,
            aoMudar: (e) => aoMudar(perfil.copyWith(trabalho: () => e)),
          ),
          const SizedBox(height: Espaco.m),
          Text('Como você vai ao trabalho', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: Espaco.p),
          SegmentedButton<MeioDeTransporte>(
            segments: [for (final m in MeioDeTransporte.values) ButtonSegment(value: m, label: Text(m.rotulo))],
            selected: {perfil.transporte},
            onSelectionChanged: (v) => aoMudar(perfil.copyWith(transporte: v.single)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Calcular a hora de sair de casa'),
            subtitle: Text(perfil.saidaDeCasa == null
                ? 'Entrada habitual menos o trajeto, com 10 min de folga'
                : 'Fixo às ${formatarMinutosDoDia(perfil.saidaDeCasa!)}'),
            value: perfil.saidaDeCasa == null,
            onChanged: (automatico) async {
              if (automatico) return aoMudar(perfil.copyWith(saidaDeCasa: () => null));
              final h = await escolherHorario(context, perfil.jornada.entradaPadrao - 30, titulo: 'Hora de sair de casa');
              if (h != null) aoMudar(perfil.copyWith(saidaDeCasa: () => h));
            },
          ),
        ],
      );
}

class _CampoEndereco extends StatelessWidget {
  const _CampoEndereco({required this.rotulo, required this.icone, required this.endereco, required this.aoMudar});

  final String rotulo;
  final IconData icone;
  final Endereco? endereco;
  final ValueChanged<Endereco?> aoMudar;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icone),
        title: Text(rotulo),
        subtitle: Text(endereco?.descricao ?? 'Não informado', maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: endereco == null
            ? const Icon(Icons.search)
            : IconButton(tooltip: 'Remover', icon: const Icon(Icons.clear), onPressed: () => aoMudar(null)),
        onTap: () async {
          final escolhido = await showDialog<Endereco>(context: context, builder: (_) => _BuscaEndereco(rotulo: rotulo));
          if (escolhido != null) aoMudar(escolhido);
        },
      );
}

class _BuscaEndereco extends StatefulWidget {
  const _BuscaEndereco({required this.rotulo});

  final String rotulo;

  @override
  State<_BuscaEndereco> createState() => _BuscaEnderecoState();
}

class _BuscaEnderecoState extends State<_BuscaEndereco> {
  final _texto = TextEditingController();
  List<Endereco> _resultados = const [];
  String? _erro;
  bool _buscando = false;

  Future<void> _buscar() async {
    final texto = _texto.text.trim();
    if (texto.length < 4) return setState(() => _erro = 'Digite rua, número e cidade.');
    setState(() {
      _buscando = true;
      _erro = null;
    });
    try {
      final resultados = await context.read<Dependencias>().enderecos.buscar(texto);
      if (!mounted) return;
      setState(() {
        _resultados = resultados;
        _erro = resultados.isEmpty ? 'Nada encontrado. Tente com o nome da cidade.' : null;
      });
    } on FalhaDeRede catch (e) {
      if (mounted) setState(() => _erro = e.mensagem);
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Endereço: ${widget.rotulo.toLowerCase()}'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _texto,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _buscar(),
                decoration: InputDecoration(
                  hintText: 'Ex.: Av. Brasil 100, Passo Fundo',
                  suffixIcon: IconButton(tooltip: 'Buscar', onPressed: _buscar, icon: const Icon(Icons.search)),
                ),
              ),
              if (_buscando) const Padding(padding: EdgeInsets.only(top: Espaco.p), child: LinearProgressIndicator()),
              if (_erro != null) Aviso(_erro!),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final e in _resultados)
                      ListTile(
                        dense: true,
                        title: Text(e.descricao, maxLines: 3, overflow: TextOverflow.ellipsis),
                        onTap: () => Navigator.pop(context, e),
                      ),
                  ],
                ),
              ),
              Text('Busca no OpenStreetMap. Só o texto digitado é enviado.',
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar'))],
      );
}
