import 'dart:math';

import 'package:flutter/foundation.dart';

import 'package:expediente/dados/repositorios.dart';
import 'package:expediente/dominio/banco_de_horas.dart';
import 'package:expediente/dominio/batida.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/demonstracao.dart';
import 'package:expediente/dominio/dinheiro.dart';
import 'package:expediente/dominio/jornada.dart';
import 'package:expediente/dominio/perfil.dart';
import 'package:expediente/estado/feriados_controller.dart';
import 'package:expediente/estado/perfil_controller.dart';

/// Tentativa de bater o ponto de novo logo em seguida (toque duplo, por exemplo).
final class BatidaRepetida implements Exception {
  const BatidaRepetida(this.ultima);
  final Batida ultima;

  @override
  String toString() => 'Já existe uma batida há menos de 1 minuto.';
}

/// O resultado de registrar o ponto: a batida gravada e o papel que ela teve na jornada.
typedef BatidaRegistrada = ({Batida batida, TipoBatida tipo});

/// Dono das batidas. Grava no repositório e entrega os cálculos (jornadas, resumos do dia,
/// mês financeiro, banco de horas) já com o perfil e os feriados atuais.
final class PontoController extends ChangeNotifier {
  PontoController({
    required this._repositorio,
    required this._perfil,
    required this._feriados,
    required List<Batida> batidas,
    String Function()? gerarId,
  })  : _batidas = List.of(batidas),
        _gerarId = gerarId ?? _idAleatorio {
    _ordenar();
    _perfil.addListener(_dependenciaMudou);
    _feriados.addListener(_dependenciaMudou);
  }

  final RepositorioBatidas _repositorio;
  final PerfilController _perfil;
  final FeriadosController _feriados;
  final String Function() _gerarId;
  List<Batida> _batidas;

  static final _aleatorio = Random();
  static String _idAleatorio() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${_aleatorio.nextInt(1 << 32).toRadixString(36)}';

  // ------------------------------------------------------------------------------------------
  // Leitura
  // ------------------------------------------------------------------------------------------

  Perfil get perfil => _perfil.perfil;

  /// Todas as batidas, inclusive as desconsideradas, em ordem do horário que vale.
  List<Batida> get batidas => List.unmodifiable(_batidas);

  List<Jornada>? _jornadas;

  /// Batidas válidas agrupadas em jornadas (uma jornada noturna pode atravessar a meia-noite).
  List<Jornada> get jornadas => _jornadas ??= agruparEmJornadas(_batidas);

  CalendarioTrabalho? _calendario;

  /// Calendário com a escala do perfil e os feriados do ano passado ao próximo (e dos anos com
  /// batidas).
  CalendarioTrabalho get calendario {
    if (_calendario case final c?) return c;
    final anoAtual = DateTime.now().year;
    final primeiro = [
      anoAtual - 1,
      if (_batidas.firstOrNull case final b?) b.momento.year,
      if (perfil.inicioDoControle case final i?) i.year,
    ].reduce(min);
    final anos = [for (var a = primeiro; a <= anoAtual + 1; a++) a];
    return _calendario = CalendarioTrabalho(config: perfil.jornada, feriados: _feriados.datas(anos));
  }

  CalculadoraJornada get calculadora => CalculadoraJornada(calendario);

  Batida? encontrar(String id) => _batidas.where((b) => b.id == id).firstOrNull;

  /// A jornada que está acontecendo agora, ou a de hoje se já terminou. Uma jornada aberta de
  /// ontem (turno noturno) continua sendo a atual até fechar ou passar do limite de 16h.
  Jornada? jornadaAtual(DateTime agora) {
    final ultima = jornadas.lastOrNull;
    if (ultima == null) return null;
    final aberta = ultima.fim == null && agora.difference(ultima.inicio) < duracaoMaximaJornada;
    if (aberta || ultima.data.mesmoDia(agora)) return ultima;
    return null;
  }

  Jornada? _anteriorA(Jornada jornada) {
    Jornada? anterior;
    for (final j in jornadas) {
      if (!j.inicio.isBefore(jornada.inicio)) break;
      anterior = j;
    }
    return anterior;
  }

  /// Resumo do dia de trabalho atual (o da jornada aberta, se houver; senão, o de hoje).
  ResumoDia resumoAtual(DateTime agora) {
    final jornada = jornadaAtual(agora);
    return calculadora.resumir(
      dia: jornada?.data ?? agora,
      agora: agora,
      jornada: jornada,
      anterior: jornada == null ? jornadas.lastOrNull : _anteriorA(jornada),
    );
  }

  /// O que o botão "Registrar ponto" vai gravar agora.
  TipoBatida proximaBatidaAgora(DateTime agora) {
    final atual = resumoAtual(agora);
    return proximaBatida(atual.temBatidas ? atual : null, perfil.jornada);
  }

  Jornada? jornadaDoDia(DateTime dia) {
    final data = dia.somenteData;
    return jornadas.where((j) => j.data == data).firstOrNull;
  }

  ResumoDia resumoDoDia(DateTime dia, DateTime agora) =>
      resumosEntre(dia.somenteData, dia.somenteData, agora).single;

  /// Um resumo por dia de [inicio] a [fim], inclusive.
  List<ResumoDia> resumosEntre(DateTime inicio, DateTime fim, DateTime agora) => calculadora.resumirPeriodo(
        inicio: inicio.somenteData,
        fim: fim.somenteData,
        jornadas: jornadas,
        agora: agora,
        inicioDoControle: perfil.inicioDoControle,
      );

  /// Dinheiro do mês de [mes].
  ResumoFinanceiro financeiro(DateTime mes, DateTime agora) {
    final inicio = mes.inicioDoMes;
    final fim = DateTime(inicio.year, inicio.month, inicio.diasNoMes);
    return calcularMes(perfil: perfil, calendario: calendario, dias: resumosEntre(inicio, fim, agora), agora: agora);
  }

  /// Primeiro dia que entra nas contas de banco de horas e histórico.
  DateTime inicioDosRegistros(DateTime agora) {
    final candidatos = [
      if (perfil.inicioDoControle case final i?) i.somenteData,
      if (_batidas.firstOrNull case final b?) b.momento.somenteData,
    ];
    return candidatos.isEmpty ? agora.somenteData : candidatos.reduce((a, b) => a.isBefore(b) ? a : b);
  }

  SituacaoBanco banco(DateTime agora) => calcularBanco(
        dias: resumosEntre(inicioDosRegistros(agora), agora, agora),
        validadeMeses: perfil.contrato.validadeBancoMeses,
        hoje: agora,
      );

  /// Horário habitual de entrada (mediana das últimas entradas; sem histórico, o da escala).
  int get entradaHabitualMinutos => entradaHabitual(jornadas, perfil.jornada);

  // ------------------------------------------------------------------------------------------
  // Escrita: a batida original nunca é apagada nem alterada; correções viram ajustes.
  // ------------------------------------------------------------------------------------------

  /// Registra o ponto agora. Lança [BatidaRepetida] se já houver batida no último minuto.
  Future<BatidaRegistrada> registrar({required OrigemBatida origem, required DateTime agora}) async {
    final validas = _batidas.where((b) => !b.desconsiderada);
    if (validas.lastOrNull case final ultima? when agora.difference(ultima.momento).inSeconds.abs() < 60) {
      throw BatidaRepetida(ultima);
    }
    final tipo = proximaBatidaAgora(agora);
    final batida = Batida(id: _gerarId(), registradaEm: agora, origem: origem);
    await _repositorio.inserir(batida);
    _batidas.add(batida);
    _mudou();
    return (batida: batida, tipo: tipo);
  }

  /// Inclui uma batida esquecida, com justificativa obrigatória.
  Future<Batida> incluir({required DateTime momento, required String justificativa, required DateTime agora}) async {
    _exigirJustificativa(justificativa);
    if (momento.isAfter(agora)) throw ArgumentError('Não é possível incluir uma batida no futuro.');
    final batida = Batida(
      id: _gerarId(),
      registradaEm: momento,
      origem: OrigemBatida.inclusaoManual,
      justificativaInclusao: justificativa.trim(),
    );
    await _repositorio.inserir(batida);
    _batidas.add(batida);
    _mudou();
    return batida;
  }

  /// Corrige o horário de uma batida. O horário original continua guardado.
  Future<void> ajustarHorario({
    required String id,
    required DateTime novoMomento,
    required String justificativa,
    required DateTime agora,
  }) {
    if (novoMomento.isAfter(agora)) throw ArgumentError('O horário corrigido não pode estar no futuro.');
    return _ajustar(id, AjusteBatida(feitoEm: agora, justificativa: justificativa.trim(), novoMomento: novoMomento));
  }

  /// Desconsidera (ou volta a considerar) uma batida. Ela continua no histórico.
  Future<void> desconsiderar({
    required String id,
    required String justificativa,
    required DateTime agora,
    bool desconsiderar = true,
  }) =>
      _ajustar(id, AjusteBatida(feitoEm: agora, justificativa: justificativa.trim(), desconsiderar: desconsiderar));

  Future<void> _ajustar(String id, AjusteBatida ajuste) async {
    _exigirJustificativa(ajuste.justificativa);
    final indice = _batidas.indexWhere((b) => b.id == id);
    if (indice < 0) throw ArgumentError('Batida não encontrada: $id');
    await _repositorio.ajustar(id, ajuste);
    _batidas[indice] = _batidas[indice].comAjuste(ajuste);
    _mudou();
  }

  static void _exigirJustificativa(String justificativa) {
    if (justificativa.trim().length < 5) {
      throw ArgumentError('A justificativa é obrigatória (pelo menos 5 letras).');
    }
  }

  /// Troca todas as batidas (restaurar backup ou apagar tudo).
  Future<void> substituirTudo(List<Batida> batidas) async {
    await _repositorio.substituirTudo(batidas);
    _batidas = List.of(batidas);
    _mudou();
  }

  // ------------------------------------------------------------------------------------------
  // Demonstração (apresentação do trabalho): batidas de exemplo, marcadas pelo id.
  // ------------------------------------------------------------------------------------------

  int get quantidadeDeExemplos => _batidas.where(ehDemonstracao).length;

  /// Preenche as últimas semanas com batidas de exemplo (hoje fica livre). As batidas reais não
  /// mudam; exemplos carregados antes são trocados pelos novos. Devolve quantas foram criadas.
  Future<int> carregarDemonstracao(DateTime agora) async {
    final exemplos = gerarBatidasDeDemonstracao(hoje: agora, calendario: calendario);
    await substituirTudo([..._batidas.where((b) => !ehDemonstracao(b)), ...exemplos]);
    // O controle passa a começar no primeiro dia de exemplo, para esses dias entrarem nas contas.
    if (exemplos.firstOrNull?.momento.somenteData case final primeiro?) {
      await _perfil.atualizar((p) => p.copyWith(
            inicioDoControle: () => switch (p.inicioDoControle) {
              final atual? when atual.isBefore(primeiro) => atual,
              _ => primeiro,
            },
          ));
    }
    return exemplos.length;
  }

  /// Remove só as batidas de exemplo. O controle volta a começar na primeira batida real (ou hoje),
  /// para os dias de exemplo não virarem "faltas".
  Future<void> removerDemonstracao(DateTime agora) async {
    final reais = _batidas.where((b) => !ehDemonstracao(b)).toList();
    await substituirTudo(reais);
    final inicio = reais.firstOrNull?.momento.somenteData ?? agora.somenteData;
    await _perfil.atualizar((p) => p.copyWith(inicioDoControle: () => inicio));
  }

  // ------------------------------------------------------------------------------------------

  void _ordenar() => _batidas.sort((a, b) => a.momento.compareTo(b.momento));

  void _mudou() {
    _ordenar();
    _jornadas = null;
    _calendario = null;
    notifyListeners();
  }

  void _dependenciaMudou() {
    _calendario = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _perfil.removeListener(_dependenciaMudou);
    _feriados.removeListener(_dependenciaMudou);
    super.dispose();
  }
}
