import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:expediente/core/dependencias.dart';
import 'package:expediente/core/rotas.dart';
import 'package:expediente/core/tema.dart';
import 'package:expediente/dominio/backup.dart';
import 'package:expediente/dominio/formatos.dart';
import 'package:expediente/dominio/perfil.dart';
import 'package:expediente/dominio/tabelas_tributarias.dart';
import 'package:expediente/estado/perfil_controller.dart';
import 'package:expediente/estado/ponto_controller.dart';
import 'package:expediente/estado/relogio.dart';
import 'package:expediente/estado/rosto_controller.dart';
import 'package:expediente/telas/ajustes/formularios.dart';
import 'package:expediente/widgets/comuns.dart';
import 'package:expediente/widgets/visuais.dart';

enum SecaoAjustes {
  contrato('Contrato', Icons.badge_outlined),
  jornada('Jornada e escala', Icons.schedule),
  enderecos('Endereços e trajeto', Icons.place_outlined),
  feriados('Feriados locais', Icons.celebration_outlined),
  lembretes('Lembretes', Icons.notifications_outlined),
  tabelas('Tabelas INSS e IRRF', Icons.table_chart_outlined),
  rosto('Rosto', Icons.face_outlined),
  backup('Backup', Icons.backup_outlined),
  demonstracao('Demonstração', Icons.science_outlined);

  const SecaoAjustes(this.titulo, this.icone);
  final String titulo;
  final IconData icone;
}

/// Cada seção dos Ajustes. As mudanças são gravadas na hora.
class TelaSecaoAjustes extends StatelessWidget {
  const TelaSecaoAjustes({super.key, required this.secao});

  final SecaoAjustes secao;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PerfilController>();
    final perfil = controller.perfil;
    void salvar(Perfil p) => controller.salvar(p);

    return Scaffold(
      appBar: AppBar(title: Text(secao.titulo)),
      body: LarguraDeLeitura(
        child: ListView(
          padding: const EdgeInsets.all(Espaco.m),
          children: [
            switch (secao) {
              .contrato => FormContrato(perfil: perfil, aoMudar: salvar, mostrarFerias: true),
              .jornada => FormJornada(perfil: perfil, aoMudar: salvar),
              .enderecos => FormEnderecos(perfil: perfil, aoMudar: salvar),
              .feriados => _FeriadosLocais(perfil: perfil, aoMudar: salvar),
              .lembretes => _Lembretes(perfil: perfil, aoMudar: salvar),
              .tabelas => _Tabelas(perfil: perfil, aoMudar: salvar),
              .rosto => const _Rosto(),
              .backup => const _Backup(),
              .demonstracao => const _Demonstracao(),
            },
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------

class _FeriadosLocais extends StatelessWidget {
  const _FeriadosLocais({required this.perfil, required this.aoMudar});

  final Perfil perfil;
  final AoMudarPerfil aoMudar;

  Future<void> _adicionar(BuildContext context) async {
    final novo = await showDialog<FeriadoLocal>(context: context, builder: (_) => const _DialogoFeriado());
    if (novo != null) aoMudar(perfil.copyWith(feriadosLocais: [...perfil.feriadosLocais, novo]));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'Os feriados nacionais entram sozinhos. Inclua aqui os do seu estado e da sua cidade '
        '(ex.: aniversário da cidade, padroeiro).',
      ),
      const SizedBox(height: Espaco.m),
      if (perfil.feriadosLocais.isEmpty) const Text('Nenhum feriado local.'),
      for (final (i, f) in perfil.feriadosLocais.indexed)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.event),
          title: Text(f.nome),
          subtitle: Text(
            '${f.dia.toString().padLeft(2, '0')}/${f.mes.toString().padLeft(2, '0')}'
            '${f.ano == null ? ' · todo ano' : '/${f.ano} · só neste ano'}',
          ),
          trailing: IconButton(
            tooltip: 'Remover',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => aoMudar(perfil.copyWith(feriadosLocais: [...perfil.feriadosLocais]..removeAt(i))),
          ),
        ),
      const SizedBox(height: Espaco.m),
      FilledButton.tonalIcon(
        onPressed: () => _adicionar(context),
        icon: const Icon(Icons.add),
        label: const Text('Adicionar feriado'),
      ),
    ],
  );
}

class _DialogoFeriado extends StatefulWidget {
  const _DialogoFeriado();

  @override
  State<_DialogoFeriado> createState() => _DialogoFeriadoState();
}

class _DialogoFeriadoState extends State<_DialogoFeriado> {
  final _nome = TextEditingController();
  DateTime _data = DateTime.now();
  bool _todoAno = true;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Feriado local'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _nome,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Nome'),
          onChanged: (_) => setState(() {}),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Data'),
          trailing: Text(formatarData(_data)),
          onTap: () async {
            final d = await showDatePicker(
              context: context,
              initialDate: _data,
              firstDate: DateTime(_data.year - 1),
              lastDate: DateTime(_data.year + 2),
            );
            if (d != null) setState(() => _data = d);
          },
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Repete todo ano'),
          value: _todoAno,
          onChanged: (v) => setState(() => _todoAno = v ?? true),
        ),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(
        onPressed: _nome.text.trim().isEmpty
            ? null
            : () => Navigator.pop(
                context,
                FeriadoLocal(
                  dia: _data.day,
                  mes: _data.month,
                  ano: _todoAno ? null : _data.year,
                  nome: _nome.text.trim(),
                ),
              ),
        child: const Text('Adicionar'),
      ),
    ],
  );
}

// ---------------------------------------------------------------------------------------------

class _Lembretes extends StatelessWidget {
  const _Lembretes({required this.perfil, required this.aoMudar});

  final Perfil perfil;
  final AoMudarPerfil aoMudar;

  @override
  Widget build(BuildContext context) {
    final l = perfil.lembretes;
    void mudar(Lembretes novo) => aoMudar(perfil.copyWith(lembretes: novo));
    Widget minutos(int valor, ValueChanged<int> aoEscolher, {List<int> opcoes = const [5, 10, 15, 30, 60]}) =>
        DropdownButton<int>(
          value: valor,
          items: [
            for (final o in {...opcoes, valor}.toList()..sort()) DropdownMenuItem(value: o, child: Text('$o min')),
          ],
          onChanged: (v) => v == null ? null : aoEscolher(v),
        );
    final plano = context.read<Dependencias>().sincronizador.planejar(context.read<Relogio>().agora());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Os avisos usam só o horário, nunca a localização.'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Entrada esquecida'),
          subtitle: Text(
            'Depois do horário habitual de entrada (${formatarMinutosDoDia(context.read<PontoController>().entradaHabitualMinutos)})',
          ),
          value: l.entradaEsquecida,
          onChanged: (v) => mudar(l.copyWith(entradaEsquecida: v)),
        ),
        if (l.entradaEsquecida)
          ListTile(
            contentPadding: const EdgeInsets.only(left: Espaco.m),
            title: const Text('Avisar depois de'),
            trailing: minutos(l.minutosEntradaEsquecida, (v) => mudar(l.copyWith(minutosEntradaEsquecida: v))),
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Hora do almoço'),
          subtitle: Text('Às ${formatarMinutosDoDia(perfil.jornada.inicioAlmoco)}'),
          value: l.almoco,
          onChanged: (v) => mudar(l.copyWith(almoco: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Fim do intervalo'),
          subtitle: const Text('5 min antes de completar o intervalo mínimo'),
          value: l.fimIntervalo,
          onChanged: (v) => mudar(l.copyWith(fimIntervalo: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Jornada fechando'),
          subtitle: const Text('15 min antes'),
          value: l.jornadaFechando,
          onChanged: (v) => mudar(l.copyWith(jornadaFechando: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Saída esquecida'),
          value: l.saidaEsquecida,
          onChanged: (v) => mudar(l.copyWith(saidaEsquecida: v)),
        ),
        if (l.saidaEsquecida)
          ListTile(
            contentPadding: const EdgeInsets.only(left: Espaco.m),
            title: const Text('Avisar depois de'),
            trailing: minutos(l.minutosSaidaEsquecida, (v) => mudar(l.copyWith(minutosSaidaEsquecida: v))),
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Limite de horas extras'),
          subtitle: const Text('Perto de 2h extras no dia'),
          value: l.limiteExtras,
          onChanged: (v) => mudar(l.copyWith(limiteExtras: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Banco de horas vencendo'),
          subtitle: Text('${l.diasAvisoBanco} dias antes'),
          value: l.bancoVencendo,
          onChanged: (v) => mudar(l.copyWith(bancoVencendo: v)),
        ),
        const Divider(),
        Text('Próximos avisos', style: Theme.of(context).textTheme.titleSmall),
        if (plano.isEmpty) const Text('Nenhum aviso agendado agora.'),
        for (final lembrete in plano.take(6))
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.alarm),
            title: Text(lembrete.titulo),
            subtitle: Text('${formatarData(lembrete.quando)} às ${formatarHorario(lembrete.quando)}'),
          ),
        const SizedBox(height: Espaco.p),
        FilledButton.tonalIcon(
          onPressed: () => _testar(context),
          icon: const Icon(Icons.notifications_active_outlined),
          label: const Text('Testar notificação (chega em 10 segundos)'),
        ),
      ],
    );
  }

  Future<void> _testar(BuildContext context) async {
    final notificacoes = context.read<Dependencias>().notificacoes;
    final permitido = await notificacoes.pedirPermissao();
    if (!context.mounted) return;
    if (!permitido) {
      return mostrarMensagem(context, 'Notificações bloqueadas. Libere em Configurações > Apps > Expediente.');
    }
    await notificacoes.testar();
    if (context.mounted) mostrarMensagem(context, 'Aviso de teste em 10 segundos. Pode sair do app.');
  }
}

// ---------------------------------------------------------------------------------------------

class _Demonstracao extends StatelessWidget {
  const _Demonstracao();

  Future<void> _carregar(BuildContext context) async {
    final ponto = context.read<PontoController>();
    final agora = context.read<Relogio>().agora();
    final quantidade = await ponto.carregarDemonstracao(agora);
    if (context.mounted) {
      mostrarMensagem(context, '$quantidade batidas de exemplo criadas. Veja o Histórico, os Gráficos e o Dinheiro.');
    }
  }

  Future<void> _remover(BuildContext context) async {
    final ok = await confirmar(
      context,
      titulo: 'Remover os exemplos?',
      texto: 'Só as batidas de exemplo serão apagadas. As batidas que você registrou continuam.',
      confirmar: 'Remover',
    );
    if (!ok || !context.mounted) return;
    await context.read<PontoController>().removerDemonstracao(context.read<Relogio>().agora());
    if (context.mounted) mostrarMensagem(context, 'Batidas de exemplo removidas.');
  }

  @override
  Widget build(BuildContext context) {
    final exemplos = context.watch<PontoController>().quantidadeDeExemplos;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Para apresentar o app: preenche as últimas seis semanas com batidas de exemplo. O dia de hoje fica '
          'livre para registrar ao vivo.',
        ),
        const SizedBox(height: Espaco.p),
        const Text(
          'O exemplo tem dias normais, horas extras, um dia com mais de 2h extras, um almoço curto, uma saída '
          'antecipada, um turno até 22h48 (adicional noturno), um domingo trabalhado, batidas sem verificação, '
          'uma batida esquecida incluída à mão, um horário corrigido e uma batida duplicada desconsiderada.',
        ),
        const SizedBox(height: Espaco.m),
        if (exemplos > 0) Aviso('Há $exemplos batidas de exemplo no app.', icone: Icons.science_outlined),
        const SizedBox(height: Espaco.p),
        FilledButton.icon(
          onPressed: () => _carregar(context),
          icon: const Icon(Icons.auto_awesome),
          label: Text(exemplos > 0 ? 'Gerar os exemplos de novo' : 'Carregar dados de exemplo'),
        ),
        if (exemplos > 0) ...[
          const SizedBox(height: Espaco.p),
          OutlinedButton.icon(
            onPressed: () => _remover(context),
            icon: const Icon(Icons.delete_sweep_outlined),
            label: const Text('Remover os exemplos'),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------

class _Tabelas extends StatefulWidget {
  const _Tabelas({required this.perfil, required this.aoMudar});

  final Perfil perfil;
  final AoMudarPerfil aoMudar;

  @override
  State<_Tabelas> createState() => _TabelasState();
}

class _TabelasState extends State<_Tabelas> {
  late List<(TextEditingController, TextEditingController)> _inss;
  late List<(TextEditingController, TextEditingController, TextEditingController)> _irrf;
  late TextEditingController _vigencia;
  late TextEditingController _dependente;
  late TextEditingController _simplificado;

  @override
  void initState() {
    super.initState();
    _carregar(widget.perfil.tabelaInss, widget.perfil.tabelaIrrf);
  }

  static String _reais(int centavos) => formatarMoeda(centavos).replaceAll('R\$ ', '');
  static String _pct(double v) => v.toString().replaceAll('.', ',');

  void _carregar(TabelaInss inss, TabelaIrrf irrf) {
    _vigencia = TextEditingController(text: inss.vigencia);
    _inss = [
      for (final f in inss.faixas)
        (TextEditingController(text: _reais(f.ate)), TextEditingController(text: _pct(f.aliquota))),
    ];
    _irrf = [
      for (final f in irrf.faixas)
        (
          TextEditingController(text: f.ate == null ? '' : _reais(f.ate!)),
          TextEditingController(text: _pct(f.aliquota)),
          TextEditingController(text: _reais(f.parcelaADeduzir)),
        ),
    ];
    _dependente = TextEditingController(text: _reais(irrf.deducaoPorDependente));
    _simplificado = TextEditingController(text: _reais(irrf.descontoSimplificado));
  }

  void _descartar() {
    for (final (a, b) in _inss) {
      a.dispose();
      b.dispose();
    }
    for (final (a, b, c) in _irrf) {
      a.dispose();
      b.dispose();
      c.dispose();
    }
    _vigencia.dispose();
    _dependente.dispose();
    _simplificado.dispose();
  }

  @override
  void dispose() {
    _descartar();
    super.dispose();
  }

  double? _lerPct(String s) => double.tryParse(s.replaceAll(',', '.'));

  void _salvar() {
    final faixasInss = <FaixaInss>[];
    for (final (ate, aliquota) in _inss) {
      final a = lerMoeda(ate.text);
      final p = _lerPct(aliquota.text);
      if (a == null || p == null) return mostrarMensagem(context, 'Confira os valores do INSS.');
      faixasInss.add(FaixaInss(ate: a, aliquota: p));
    }
    final faixasIrrf = <FaixaIrrf>[];
    for (final (i, (ate, aliquota, parcela)) in _irrf.indexed) {
      final ultima = i == _irrf.length - 1;
      final a = ultima ? null : lerMoeda(ate.text);
      final p = _lerPct(aliquota.text);
      final d = lerMoeda(parcela.text);
      if ((!ultima && a == null) || p == null || d == null) {
        return mostrarMensagem(context, 'Confira os valores do IRRF.');
      }
      faixasIrrf.add(FaixaIrrf(ate: a, aliquota: p, parcelaADeduzir: d));
    }
    final dependente = lerMoeda(_dependente.text);
    final simplificado = lerMoeda(_simplificado.text);
    if (dependente == null || simplificado == null) return mostrarMensagem(context, 'Confira as deduções.');
    widget.aoMudar(
      widget.perfil.copyWith(
        tabelaInss: TabelaInss(vigencia: _vigencia.text.trim(), faixas: faixasInss),
        tabelaIrrf: widget.perfil.tabelaIrrf.copyWith(
          vigencia: _vigencia.text.trim(),
          faixas: faixasIrrf,
          deducaoPorDependente: dependente,
          descontoSimplificado: simplificado,
        ),
      ),
    );
    mostrarMensagem(context, 'Tabelas salvas.');
  }

  void _restaurar() {
    setState(() {
      _descartar();
      _carregar(TabelaInss.padrao2026, TabelaIrrf.padrao2026);
    });
    widget.aoMudar(widget.perfil.copyWith(tabelaInss: TabelaInss.padrao2026, tabelaIrrf: TabelaIrrf.padrao2026));
  }

  Widget _campo(TextEditingController c, String rotulo, {bool habilitado = true}) => Expanded(
    child: Padding(
      padding: const EdgeInsets.only(right: Espaco.p, bottom: Espaco.p),
      child: TextField(
        controller: c,
        enabled: habilitado,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        decoration: InputDecoration(labelText: rotulo, isDense: true),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final titulo = Theme.of(context).textTheme.titleSmall;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Os valores mudam todo ano. Quando sair a tabela nova, atualize aqui; os cálculos passam a usá-la.'),
        const SizedBox(height: Espaco.m),
        TextField(
          controller: _vigencia,
          decoration: const InputDecoration(labelText: 'Vigência'),
        ),
        const SizedBox(height: Espaco.m),
        Text('INSS (progressivo)', style: titulo),
        const SizedBox(height: Espaco.p),
        for (final (ate, aliquota) in _inss) Row(children: [_campo(ate, 'Até R\$'), _campo(aliquota, 'Alíquota %')]),
        const SizedBox(height: Espaco.m),
        Text('IRRF (mensal)', style: titulo),
        const SizedBox(height: Espaco.p),
        for (final (i, (ate, aliquota, parcela)) in _irrf.indexed)
          Row(
            children: [
              _campo(ate, i == _irrf.length - 1 ? 'Acima' : 'Até R\$', habilitado: i != _irrf.length - 1),
              _campo(aliquota, '%'),
              _campo(parcela, 'Deduzir R\$'),
            ],
          ),
        Row(children: [_campo(_dependente, 'Por dependente R\$'), _campo(_simplificado, 'Simplificado R\$')]),
        Text(
          'Redução da Lei 15.270/2025: isenção até ${formatarMoeda(widget.perfil.tabelaIrrf.limiteIsencao)} e redução '
          'parcial até ${formatarMoeda(widget.perfil.tabelaIrrf.limiteReducao)}.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: Espaco.m),
        FilledButton(onPressed: _salvar, child: const Text('Salvar tabelas')),
        TextButton(onPressed: _restaurar, child: const Text('Restaurar tabelas de 2026')),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------

class _Rosto extends StatelessWidget {
  const _Rosto();

  Future<void> _apagar(BuildContext context) async {
    final ok = await confirmar(
      context,
      titulo: 'Apagar biometria?',
      texto:
          'O modelo do seu rosto será apagado e o consentimento, retirado. As batidas já feitas continuam. '
          'As próximas serão "sem verificação" até você cadastrar de novo.',
      confirmar: 'Apagar',
      perigoso: true,
    );
    if (!ok || !context.mounted) return;
    final perfil = context.read<PerfilController>();
    await context.read<RostoController>().apagar();
    await perfil.atualizar((p) => p.copyWith(consentimentoBiometriaEm: () => null));
    if (context.mounted) mostrarMensagem(context, 'Biometria apagada deste celular.');
  }

  @override
  Widget build(BuildContext context) {
    final rosto = context.watch<RostoController>();
    final consentimento = context.watch<PerfilController>().perfil.consentimentoBiometriaEm;
    final modelo = rosto.modelo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(modelo == null ? Icons.face_retouching_off : Icons.verified_user),
          title: Text(modelo == null ? 'Nenhum rosto cadastrado' : 'Rosto cadastrado'),
          subtitle: Text(
            [
              if (modelo != null) 'Em ${formatarData(modelo.cadastradoEm)} · ${modelo.amostras} amostras',
              if (consentimento != null) 'Consentimento em ${formatarData(consentimento)}',
            ].join('\n'),
          ),
        ),
        const Text('Guardamos só medidas numéricas (cifradas pelo sistema). Nenhuma foto é salva ou enviada.'),
        const SizedBox(height: Espaco.m),
        FilledButton.icon(
          onPressed: () => context.push(Rotas.cadastroRosto),
          icon: const Icon(Icons.face),
          label: Text(modelo == null ? 'Cadastrar rosto' : 'Cadastrar de novo'),
        ),
        if (modelo != null || consentimento != null)
          TextButton.icon(
            onPressed: () => _apagar(context),
            icon: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
            label: Text('Apagar minha biometria', style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------

class _Backup extends StatelessWidget {
  const _Backup();

  Future<void> _exportar(BuildContext context) async {
    final ponto = context.read<PontoController>();
    final agora = context.read<Relogio>().agora();
    final texto = gerarBackup(perfil: ponto.perfil, batidas: ponto.batidas, agora: agora);
    final nome =
        'expediente-backup-${agora.year}-${agora.month.toString().padLeft(2, '0')}-'
        '${agora.day.toString().padLeft(2, '0')}.json';
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(Uint8List.fromList(utf8.encode(texto)), mimeType: 'application/json', name: nome)],
        fileNameOverrides: [nome],
        subject: 'Backup do Expediente',
      ),
    );
  }

  Future<void> _importar(BuildContext context) async {
    final arquivo = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['json']);
    if (arquivo == null || !context.mounted) return;
    final ConteudoBackup conteudo;
    try {
      conteudo = lerBackup(await arquivo.xFile.readAsString());
    } on FormatException catch (e) {
      if (context.mounted) mostrarMensagem(context, e.message);
      return;
    }
    if (!context.mounted) return;
    final ok = await confirmar(
      context,
      titulo: 'Restaurar backup?',
      texto: '${conteudo.batidas.length} batidas e o perfil do arquivo vão substituir os dados atuais deste celular.',
      confirmar: 'Restaurar',
      perigoso: true,
    );
    if (!ok || !context.mounted) return;
    final ponto = context.read<PontoController>();
    final perfil = context.read<PerfilController>();
    await ponto.substituirTudo(conteudo.batidas);
    // O perfil do backup não traz o consentimento de biometria deste aparelho: mantém o atual.
    await perfil.salvar(
      conteudo.perfil.copyWith(
        configurado: true,
        consentimentoBiometriaEm: () => perfil.perfil.consentimentoBiometriaEm,
      ),
    );
    if (context.mounted) mostrarMensagem(context, 'Backup restaurado.');
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'Seus dados ficam só neste celular. Faça backup de vez em quando e guarde o arquivo onde quiser '
        '(e-mail, nuvem, computador). O rosto não entra no backup.',
      ),
      const SizedBox(height: Espaco.m),
      FilledButton.icon(
        onPressed: () => _exportar(context),
        icon: const Icon(Icons.upload_file),
        label: const Text('Exportar backup'),
      ),
      const SizedBox(height: Espaco.p),
      OutlinedButton.icon(
        onPressed: () => _importar(context),
        icon: const Icon(Icons.download),
        label: const Text('Importar backup'),
      ),
    ],
  );
}
