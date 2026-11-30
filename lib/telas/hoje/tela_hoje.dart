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

/// Aba Hoje: cronômetro, fechamento da jornada, intervalo, saldo, fim do expediente, amanhã e o
/// ganho do mês. O botão "Registrar" abre a câmera.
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
        final nome = ponto.perfil.nome.trim();
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nome.isEmpty ? _saudacao(agora) : '${_saudacao(agora)}, $nome'),
                Text(formatarDataPorExtenso(agora), style: Theme.of(context).textTheme.bodySmall),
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
                _CartaoCronometro(resumo: resumo),
                _CartaoFimDoExpediente(resumo: resumo, agora: agora),
                _CartaoAmanha(agora: agora),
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

class _CartaoCronometro extends StatelessWidget {
  const _CartaoCronometro({required this.resumo});

  final ResumoDia resumo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final config = context.read<PontoController>().perfil.jornada;
    final exigido = config.intervaloExigido(resumo.previsto);
    final (status, icone) = switch (resumo) {
      ResumoDia(temBatidas: false, previsto: 0, feriado: true) => ('Feriado', Icons.celebration_outlined),
      ResumoDia(temBatidas: false, previsto: 0) => ('Folga', Icons.weekend_outlined),
      ResumoDia(temBatidas: false) => ('Ainda sem batidas', Icons.schedule),
      ResumoDia(emIntervalo: true) => ('No intervalo', Icons.restaurant),
      ResumoDia(emAndamento: true) => ('Trabalhando', Icons.work_outline),
      _ => ('Expediente encerrado', Icons.check_circle_outline),
    };

    return CartaoSecao(
      titulo: status,
      icone: icone,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Só o cronômetro redesenha a cada segundo.
          ListenableBuilder(
            listenable: context.read<Relogio>(),
            builder: (context, _) => Text(
              formatarCronometro(tempoTrabalhado(resumo.batidas, context.read<Relogio>().agora())),
              style: tema.textTheme.displayMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
          Text(
            resumo.previsto == 0 ? 'Sem jornada prevista hoje' : 'de ${formatarDuracao(resumo.previsto)} previstas',
            style: tema.textTheme.bodySmall,
          ),
          const SizedBox(height: Espaco.m),
          if (resumo.fechamentoPrevisto case final fechamento? when !resumo.encerrado)
            Text('Sua jornada fecha às ${formatarHorario(fechamento)}', style: tema.textTheme.titleMedium)
          else if (!resumo.temBatidas && resumo.previsto > 0)
            _PrevisaoSemBatida(previsto: resumo.previsto, intervalo: exigido),
          const SizedBox(height: Espaco.p),
          _LinhaIntervalo(resumo: resumo, exigido: exigido),
          if (resumo.temBatidas)
            Row(
              children: [
                Text('Saldo do dia: ', style: tema.textTheme.bodyMedium),
                TextoSaldo(resumo.saldo, estilo: tema.textTheme.titleSmall),
              ],
            ),
          if (resumo.temBatidas) ...[
            const SizedBox(height: Espaco.p),
            Wrap(
              spacing: Espaco.p,
              runSpacing: 4,
              children: [
                for (final (i, b) in resumo.batidas.indexed)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    avatar: Icon(b.verificada ? Icons.verified_user_outlined : Icons.edit_note, size: 16),
                    label: Text('${resumo.tipoDa(i).rotulo} ${formatarHorario(b.momento)}'),
                  ),
              ],
            ),
          ],
          for (final alerta in resumo.alertas) Aviso(alerta.mensagem),
        ],
      ),
    );
  }
}

class _PrevisaoSemBatida extends StatelessWidget {
  const _PrevisaoSemBatida({required this.previsto, required this.intervalo});

  final int previsto;
  final int intervalo;

  @override
  Widget build(BuildContext context) {
    final entrada = context.read<PontoController>().entradaHabitualMinutos;
    return Text(
      'Entrando às ${formatarMinutosDoDia(entrada)}, sua jornada fecha às '
      '${formatarMinutosDoDia(entrada + previsto + intervalo)}',
      style: Theme.of(context).textTheme.titleMedium,
    );
  }
}

class _LinhaIntervalo extends StatelessWidget {
  const _LinhaIntervalo({required this.resumo, required this.exigido});

  final ResumoDia resumo;
  final int exigido;

  @override
  Widget build(BuildContext context) {
    if (exigido == 0 || !resumo.temBatidas) return const SizedBox.shrink();
    final texto = switch (resumo) {
      ResumoDia(emIntervalo: true, :final batidas) =>
        'Intervalo desde ${formatarHorario(batidas.last.momento)}; retorno a partir de '
            '${formatarHorario(batidas.last.momento.add(Duration(minutes: exigido)))}',
      ResumoDia(intervalo: 0, emAndamento: true) => 'Intervalo de ${formatarDuracao(exigido)} ainda não feito',
      ResumoDia(:final intervalo) when intervalo >= exigido => 'Intervalo cumprido (${formatarDuracao(intervalo)})',
      ResumoDia(:final intervalo) => 'Intervalo de ${formatarDuracao(intervalo)} (mínimo ${formatarDuracao(exigido)})',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          const Icon(Icons.restaurant, size: 16),
          const SizedBox(width: Espaco.p),
          Expanded(child: Text(texto)),
        ],
      ),
    );
  }
}

/// Clima em casa na hora de chegar + tempo de trajeto.
class _CartaoFimDoExpediente extends StatelessWidget {
  const _CartaoFimDoExpediente({required this.resumo, required this.agora});

  final ResumoDia resumo;
  final DateTime agora;

  @override
  Widget build(BuildContext context) {
    final ponto = context.read<PontoController>();
    final perfil = ponto.perfil;
    final contexto = context.read<ContextoDiaController>();
    if (perfil.casa == null) return const SizedBox.shrink();

    // Quando o expediente termina (ou terminou). Sem horário de fim conhecido, o card não aparece.
    final DateTime? fechamento = switch (resumo) {
      ResumoDia(:final fechamentoPrevisto?) => fechamentoPrevisto,
      ResumoDia(temBatidas: true, encerrado: true, :final batidas) => batidas.last.momento,
      // Dia de trabalho que ainda não começou: estima pela entrada habitual.
      ResumoDia(temBatidas: false, :final previsto) when previsto > 0 => agora.somenteData.noHorario(
          ponto.entradaHabitualMinutos + previsto + perfil.jornada.intervaloExigido(previsto),
        ),
      // Trabalhando em folga ou feriado (sem jornada prevista): não há hora de fim para prever.
      _ => null,
    };
    if (fechamento == null) return const SizedBox.shrink();
    final jaPassou = resumo.encerrado ? agora.difference(fechamento).inHours >= 2 : fechamento.isBefore(agora);
    if (jaPassou) return const SizedBox.shrink(); // o card some depois do expediente
    final volta = contexto.volta;
    final chegada = volta == null ? fechamento : fechamento.add(Duration(minutes: volta.minutos));
    final previsao = previsaoMaisProxima(contexto.previsaoCasa, chegada);

    return CartaoSecao(
      titulo: 'Fim do expediente',
      icone: Icons.home_outlined,
      acao: contexto.carregando ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (volta != null)
            Text('${perfil.transporte.rotulo}: ${formatarDuracao(volta.minutos)} até em casa '
                '(${volta.quilometros.toStringAsFixed(1).replaceAll('.', ',')} km). '
                'Chegada por volta de ${formatarHorario(chegada)}.'),
          if (previsao != null) ...[
            const SizedBox(height: 4),
            Text(fraseDoTempo(previsao, onde: 'em casa')),
          ],
          if (volta == null && previsao == null)
            Text(contexto.erro ?? (contexto.carregando ? 'Consultando clima e trajeto…' : 'Sem previsão no momento.'),
                style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _CartaoAmanha extends StatelessWidget {
  const _CartaoAmanha({required this.agora});

  final DateTime agora;

  @override
  Widget build(BuildContext context) {
    final ponto = context.read<PontoController>();
    final perfil = ponto.perfil;
    final contexto = context.read<ContextoDiaController>();
    final amanha = agora.somenteData.somarDias(1);
    final previsto = ponto.calendario.minutosPrevistos(amanha);
    final feriado =
        context.watch<FeriadosController>().doAno(amanha.year).where((f) => f.data == amanha).firstOrNull;
    final titulo = 'Amanhã, ${formatarDataPorExtenso(amanha)}';

    if (previsto == 0) {
      return CartaoSecao(
        titulo: titulo,
        icone: Icons.event_outlined,
        child: Text(feriado != null ? 'Feriado: ${feriado.nome}. Sem jornada prevista.' : 'Folga pela sua escala.'),
      );
    }
    final entrada = ponto.entradaHabitualMinutos;
    final ida = contexto.ida;
    final saidaDeCasa = perfil.saidaDeCasa ?? (ida == null ? null : entrada - ida.minutos - 10);
    final previsao = saidaDeCasa == null ? null : previsaoMaisProxima(contexto.previsaoCasa, amanha.noHorario(saidaDeCasa));
    final fecha = entrada + previsto + perfil.jornada.intervaloExigido(previsto);

    return CartaoSecao(
      titulo: titulo,
      icone: Icons.event_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (feriado != null) Text('Feriado: ${feriado.nome} (sua escala prevê trabalho).'),
          Text('Entrada habitual às ${formatarMinutosDoDia(entrada)}; jornada fecha às ${formatarMinutosDoDia(fecha)}.'),
          if (saidaDeCasa != null) Text('Saia de casa às ${formatarMinutosDoDia(saidaDeCasa)}.'),
          if (previsao != null) Text(fraseDoTempo(previsao, onde: 'na saída')),
        ],
      ),
    );
  }
}

class _CartaoGanhoDoMes extends StatelessWidget {
  const _CartaoGanhoDoMes({required this.agora});

  final DateTime agora;

  @override
  Widget build(BuildContext context) {
    final ponto = context.read<PontoController>();
    if (ponto.perfil.contrato.salario == 0) {
      return CartaoSecao(
        titulo: 'Ganho do mês',
        icone: Icons.payments_outlined,
        aoTocar: () => context.push(Rotas.ajustesSecao(.contrato)),
        child: const Text('Informe o salário nos Ajustes para ver quanto já ganhou no mês.'),
      );
    }
    final mes = ponto.financeiro(agora, agora);
    return CartaoSecao(
      titulo: 'Ganho em ${nomeDoMes(agora.month)}',
      icone: Icons.payments_outlined,
      aoTocar: () => context.go(Rotas.dinheiro),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(formatarMoeda(mes.ganhoAteAgora), style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          LinearProgressIndicator(value: mes.progressoDoMes.clamp(0, 1)),
          const SizedBox(height: 4),
          Text('Bruto projetado ${formatarMoeda(mes.brutoProjetado)} · líquido ${formatarMoeda(mes.liquidoProjetado)}',
              style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// Usado pelo botão e pela tela de registro.
extension RotuloBotao on TipoBatida {
  String get verbo => switch (this) {
        .entrada => 'Registrar entrada',
        .saidaIntervalo => 'Sair para o intervalo',
        .retornoIntervalo => 'Voltar do intervalo',
        .saida => 'Registrar saída',
      };
}
