import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:expediente/core/rotas.dart';
import 'package:expediente/core/tema.dart';
import 'package:expediente/dominio/batida.dart';
import 'package:expediente/dominio/clima_e_trajeto.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/formatos.dart';
import 'package:expediente/dominio/jornada.dart';
import 'package:expediente/estado/contexto_dia_controller.dart';
import 'package:expediente/estado/feriados_controller.dart';
import 'package:expediente/estado/perfil_controller.dart';
import 'package:expediente/estado/ponto_controller.dart';
import 'package:expediente/estado/relogio.dart';
import 'package:expediente/telas/estrutura.dart';
import 'package:expediente/widgets/comuns.dart';
import 'package:expediente/widgets/visuais.dart';

/// Aba Hoje: o painel da jornada (cronômetro, fechamento, saldo, intervalo), o card "Seu dia"
/// (chegada em casa, clima e amanhã) e o ganho do mês. O botão "Registrar" abre a câmera.
class TelaHoje extends StatefulWidget {
  const TelaHoje({super.key});

  @override
  State<TelaHoje> createState() => _TelaHojeState();
}

class _TelaHojeState extends State<TelaHoje> {
  @override
  void initState() {
    super.initState();
    // Clima e trajeto: busca ao abrir; o próprio controlador evita buscas repetidas.
    WidgetsBinding.instance.addPostFrameCallback((_) => _atualizarContexto());
  }

  void _atualizarContexto({bool forcar = false}) {
    if (!mounted) return;
    unawaited(context.read<ContextoDiaController>().atualizar(
          context.read<PerfilController>().perfil,
          context.read<Relogio>().agora(),
          forcar: forcar,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final relogio = context.read<Relogio>();
    final ponto = context.watch<PontoController>();
    context.watch<ContextoDiaController>();
    return ValueListenableBuilder<DateTime>(
      valueListenable: relogio.minuto,
      builder: (context, _, _) {
        final agora = relogio.agora();
        final resumo = ponto.resumoAtual(agora);
        final proxima = ponto.proximaBatidaAgora(agora);
        // Na saudação, só o primeiro nome (o completo não cabe na barra do topo).
        final nome = ponto.perfil.nome.trim().split(RegExp(r'\s+')).first;
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nome.isEmpty ? _saudacao(agora) : '${_saudacao(agora)}, $nome'),
                Text(
                  formatarDataPorExtenso(agora),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AbaApp.hoje.cor),
                ),
              ],
            ),
            actions: const [BotaoAjustes()],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => context.push(Rotas.registrar),
            icon: const Icon(Icons.fingerprint),
            label: Text(proxima.verbo),
          ),
          body: RefreshIndicator(
            onRefresh: () async => _atualizarContexto(forcar: true),
            child: ListaDeCartoes(
              children: [
                _PainelJornada(resumo: resumo),
                if (resumo.alertas.isNotEmpty) _CartaoAlertas(alertas: resumo.alertas),
                _CartaoSeuDia(resumo: resumo, agora: agora),
                _CartaoGanhoDoMes(agora: agora),
              ],
            ),
          ),
        );
      },
    );
  }

  static String _saudacao(DateTime agora) => switch (agora.hour) {
        < 5 => 'Boa noite',
        < 12 => 'Bom dia',
        < 18 => 'Boa tarde',
        _ => 'Boa noite',
      };
}

/// O "herói" da tela: situação, cronômetro e as informações-chave em pílulas.
class _PainelJornada extends StatelessWidget {
  const _PainelJornada({required this.resumo});

  final ResumoDia resumo;

  @override
  Widget build(BuildContext context) {
    final ponto = context.read<PontoController>();
    final config = ponto.perfil.jornada;
    final exigido = config.intervaloExigido(resumo.previsto);
    final (status, icone, cor) = switch (resumo) {
      ResumoDia(temBatidas: false, previsto: 0, feriado: true) => ('Feriado', Icons.celebration_outlined, Marca.lavanda),
      ResumoDia(temBatidas: false, previsto: 0) => ('Folga', Icons.weekend_outlined, Marca.lavanda),
      ResumoDia(temBatidas: false) => ('Ainda sem batidas', Icons.schedule, Marca.verdeAgua),
      ResumoDia(emIntervalo: true) => ('No intervalo', Icons.restaurant, Marca.areia),
      ResumoDia(emAndamento: true) => ('Trabalhando', Icons.work_outline, Marca.verdeAgua),
      _ => ('Expediente encerrado', Icons.check_circle_outline, Marca.azul),
    };

    final pilulas = <Widget>[
      if (resumo.fechamentoPrevisto case final fechamento? when !resumo.encerrado)
        PilulaInfo('Fecha às ${formatarHorario(fechamento)}', icone: Icons.flag_outlined)
      else if (!resumo.temBatidas && resumo.previsto > 0) ...[
        PilulaInfo('Entrada às ${formatarMinutosDoDia(ponto.entradaHabitualMinutos)}', icone: Icons.login),
        PilulaInfo(
          'Fecha às ${formatarMinutosDoDia(ponto.entradaHabitualMinutos + resumo.previsto + exigido)}',
          icone: Icons.flag_outlined,
        ),
      ],
      if (resumo.temBatidas) PilulaInfo('Saldo ${formatarSaldo(resumo.saldo)}', icone: Icons.trending_up),
      if (exigido > 0 && resumo.temBatidas)
        PilulaInfo(
          switch (resumo) {
            ResumoDia(emIntervalo: true, :final batidas) =>
              'Volta a partir de ${formatarHorario(batidas.last.momento.add(Duration(minutes: exigido)))}',
            ResumoDia(intervalo: 0, emAndamento: true) => 'Intervalo pendente',
            ResumoDia(:final intervalo) when intervalo >= exigido => 'Intervalo feito (${formatarDuracao(intervalo)})',
            ResumoDia(:final intervalo) => 'Intervalo de ${formatarDuracao(intervalo)}',
          },
          icone: Icons.restaurant,
        ),
    ];

    return PainelDestaque(
      cor: cor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icone, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(status, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              ),
              if (resumo.previsto > 0)
                Text(
                  'Jornada ${formatarDuracao(resumo.previsto)}',
                  style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.85)),
                ),
            ],
          ),
          const SizedBox(height: 4),
          // Só o cronômetro redesenha a cada segundo.
          ListenableBuilder(
            listenable: context.read<Relogio>(),
            builder: (context, _) => Text(
              formatarCronometro(tempoTrabalhado(resumo.batidas, context.read<Relogio>().agora())),
              style: const TextStyle(
                fontSize: 54,
                fontWeight: FontWeight.w700,
                height: 1.1,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (resumo.previsto == 0 && !resumo.temBatidas)
            Text('Sem jornada prevista hoje', style: TextStyle(color: Colors.white.withValues(alpha: 0.85))),
          if (pilulas.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: pilulas),
          ],
          if (resumo.temBatidas) ...[
            const SizedBox(height: 14),
            Text(
              [
                for (final (i, b) in resumo.batidas.indexed)
                  '${resumo.tipoDa(i).rotuloCurto} ${formatarHorario(b.momento)}${b.verificada ? '' : '*'}',
              ].join('   ·   '),
              style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.9)),
            ),
            if (resumo.batidas.any((b) => !b.verificada))
              Text(
                '* sem verificação facial',
                style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.75)),
              ),
          ],
        ],
      ),
    );
  }
}

class _CartaoAlertas extends StatelessWidget {
  const _CartaoAlertas({required this.alertas});

  final List<AlertaJornada> alertas;

  @override
  Widget build(BuildContext context) => Card(
        color: Marca.areia.withValues(alpha: 0.12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Espaco.m, vertical: 10),
          child: Column(children: [for (final a in alertas) Aviso(a.mensagem)]),
        ),
      );
}

/// Chegada em casa, clima e amanhã, uma ideia por linha.
class _CartaoSeuDia extends StatelessWidget {
  const _CartaoSeuDia({required this.resumo, required this.agora});

  final ResumoDia resumo;
  final DateTime agora;

  /// Quando o expediente de hoje termina (ou terminou). Sem horário de fim conhecido, `null`.
  DateTime? _fechamento(PontoController ponto) {
    final fechamento = switch (resumo) {
      ResumoDia(:final fechamentoPrevisto?) => fechamentoPrevisto,
      ResumoDia(temBatidas: true, encerrado: true, :final batidas) => batidas.last.momento,
      // Dia de trabalho que ainda não começou: estima pela entrada habitual.
      ResumoDia(temBatidas: false, :final previsto) when previsto > 0 => agora.somenteData.noHorario(
          ponto.entradaHabitualMinutos + previsto + ponto.perfil.jornada.intervaloExigido(previsto),
        ),
      // Trabalhando em folga ou feriado (sem jornada prevista): não há hora de fim para prever.
      _ => null,
    };
    if (fechamento == null) return null;
    final jaPassou = resumo.encerrado ? agora.difference(fechamento).inHours >= 2 : fechamento.isBefore(agora);
    return jaPassou ? null : fechamento;
  }

  @override
  Widget build(BuildContext context) {
    final ponto = context.read<PontoController>();
    final perfil = ponto.perfil;
    final contexto = context.read<ContextoDiaController>();
    final linhas = <Widget>[];

    // Hoje: fim do expediente, chegada em casa e o tempo na chegada.
    if (_fechamento(ponto) case final fechamento?) {
      final volta = perfil.casa == null ? null : contexto.volta;
      if (volta != null) {
        final chegada = fechamento.add(Duration(minutes: volta.minutos));
        linhas.add(LinhaIcone(
          icone: Icons.home_outlined,
          cor: Marca.azul,
          texto: 'Em casa por volta de ${formatarHorario(chegada)}',
          detalhe: '${perfil.transporte.rotulo}: ${formatarDuracao(volta.minutos)} '
              '(${volta.quilometros.toStringAsFixed(1).replaceAll('.', ',')} km)',
        ));
        if (previsaoMaisProxima(contexto.previsaoCasa, chegada) case final previsao?) {
          linhas.add(LinhaIcone(
            icone: _iconeDoTempo(previsao),
            cor: Marca.areia,
            texto: fraseDoTempo(previsao, onde: 'em casa'),
          ));
        }
      } else {
        linhas.add(LinhaIcone(
          icone: Icons.flag_outlined,
          cor: Marca.azul,
          texto: 'Expediente termina às ${formatarHorario(fechamento)}',
        ));
      }
    }

    // Amanhã.
    final amanha = agora.somenteData.somarDias(1);
    final previsto = ponto.calendario.minutosPrevistos(amanha);
    final feriado =
        context.watch<FeriadosController>().doAno(amanha.year).where((f) => f.data == amanha).firstOrNull;
    if (previsto == 0) {
      linhas.add(LinhaIcone(
        icone: Icons.event_outlined,
        cor: Marca.lavanda,
        texto: feriado != null ? 'Amanhã é feriado: ${feriado.nome}' : 'Amanhã é folga',
      ));
    } else {
      final entrada = ponto.entradaHabitualMinutos;
      final ida = perfil.casa == null ? null : contexto.ida;
      final saidaDeCasa = perfil.saidaDeCasa ?? (ida == null ? null : entrada - ida.minutos - 10);
      final previsao =
          saidaDeCasa == null ? null : previsaoMaisProxima(contexto.previsaoCasa, amanha.noHorario(saidaDeCasa));
      final fecha = entrada + previsto + perfil.jornada.intervaloExigido(previsto);
      linhas.add(LinhaIcone(
        icone: Icons.event_outlined,
        cor: Marca.lavanda,
        texto: 'Amanhã: entrada ${formatarMinutosDoDia(entrada)}, fecha às ${formatarMinutosDoDia(fecha)}',
        detalhe: [
          if (feriado != null) 'Feriado: ${feriado.nome}',
          if (saidaDeCasa != null) 'Saia de casa às ${formatarMinutosDoDia(saidaDeCasa)}',
          if (previsao != null) _resumoDoTempo(previsao),
        ].join(' · ').ifEmpty(null),
      ));
    }

    if (perfil.casa != null && contexto.carregando && linhas.length < 3) {
      linhas.add(Text('Consultando clima e trajeto…', style: Theme.of(context).textTheme.bodySmall));
    }

    return CartaoSecao(
      titulo: 'Seu dia',
      icone: Icons.wb_twilight_outlined,
      cor: AbaApp.hoje.cor,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: linhas),
    );
  }

  static IconData _iconeDoTempo(PrevisaoHora p) => switch (p.condicao) {
        _ when p.probabilidadeChuva >= 50 => Icons.umbrella_outlined,
        CondicaoTempo.limpo => Icons.wb_sunny_outlined,
        CondicaoTempo.nublado || CondicaoTempo.neblina => Icons.cloud_outlined,
        CondicaoTempo.neve => Icons.ac_unit,
        CondicaoTempo.tempestade => Icons.flash_on,
        _ => Icons.umbrella_outlined,
      };

  /// Versão curta do tempo, para caber no detalhe de "Amanhã".
  static String _resumoDoTempo(PrevisaoHora p) => switch (p) {
        PrevisaoHora(:final probabilidadeChuva) when probabilidadeChuva >= 50 => 'chuva ($probabilidadeChuva%)',
        PrevisaoHora(:final condicao) when condicao.molhado => condicao.rotulo.toLowerCase(),
        PrevisaoHora(:final condicao, :final temperatura) =>
          '${condicao.rotulo.toLowerCase()}, ${temperatura.round()}°C',
      };
}

class _CartaoGanhoDoMes extends StatelessWidget {
  const _CartaoGanhoDoMes({required this.agora});

  final DateTime agora;

  @override
  Widget build(BuildContext context) {
    final ponto = context.read<PontoController>();
    final tema = Theme.of(context);
    if (ponto.perfil.contrato.salario == 0) {
      return CartaoSecao(
        titulo: 'Ganho do mês',
        icone: Icons.payments_outlined,
        cor: AbaApp.dinheiro.cor,
        aoTocar: () => context.push(Rotas.ajustesSecao(.contrato)),
        child: const Text('Informe o salário nos Ajustes para ver quanto já ganhou no mês.'),
      );
    }
    final mes = ponto.financeiro(agora, agora);
    return CartaoSecao(
      titulo: 'Ganho em ${nomeDoMes(agora.month)}',
      icone: Icons.payments_outlined,
      cor: AbaApp.dinheiro.cor,
      acao: Icon(Icons.chevron_right, color: tema.colorScheme.onSurfaceVariant),
      aoTocar: () => context.go(Rotas.dinheiro),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            formatarMoeda(mes.ganhoAteAgora),
            style: tema.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: mes.progressoDoMes.clamp(0, 1),
              minHeight: 8,
              color: AbaApp.dinheiro.cor,
              backgroundColor: AbaApp.dinheiro.cor.withValues(alpha: 0.15),
            ),
          ),
          const SizedBox(height: 6),
          Text('Líquido estimado no mês: ${formatarMoeda(mes.liquidoProjetado)}', style: tema.textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// Textos do botão e da tela de registro.
extension RotuloBotao on TipoBatida {
  String get verbo => switch (this) {
        .entrada => 'Registrar entrada',
        .saidaIntervalo => 'Sair para o intervalo',
        .retornoIntervalo => 'Voltar do intervalo',
        .saida => 'Registrar saída',
      };

  /// Versão curta para a linha de batidas do painel.
  String get rotuloCurto => switch (this) {
        .entrada => 'Entrada',
        .saidaIntervalo => 'Intervalo',
        .retornoIntervalo => 'Retorno',
        .saida => 'Saída',
      };
}

extension on String {
  /// `''` vira [alternativa] (útil para "detalhe" opcional).
  String? ifEmpty(String? alternativa) => isEmpty ? alternativa : this;
}
