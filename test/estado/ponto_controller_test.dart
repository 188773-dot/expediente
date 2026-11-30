import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:expediente/dados/cliente_http.dart';
import 'package:expediente/dados/repositorios.dart';
import 'package:expediente/dados/servicos_publicos.dart';
import 'package:expediente/dominio/batida.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/lembretes.dart';
import 'package:expediente/estado/feriados_controller.dart';
import 'package:expediente/estado/perfil_controller.dart';
import 'package:expediente/estado/ponto_controller.dart';
import 'package:expediente/estado/relogio.dart';
import 'package:expediente/estado/sincronizador.dart';
import 'package:expediente/servicos/notificacoes.dart';
import 'package:expediente/servicos/widget_tela_inicial.dart';

import '../apoio.dart';

/// Feriados sem internet (o serviço cai no cálculo local na hora).
FeriadosController feriadosOffline() => FeriadosController(
      ServicoFeriados(ClienteHttp(
        cliente: MockClient((_) async => http.Response('', 503)),
        tentativas: 1,
        espera: Duration.zero,
      )),
    );

void main() {
  late RepositorioBatidasMemoria repositorio;
  late PerfilController perfil;
  late PontoController ponto;

  setUp(() {
    repositorio = RepositorioBatidasMemoria();
    perfil = PerfilController(RepositorioPerfilMemoria(), perfilConfigurado());
    var n = 0;
    ponto = PontoController(
      repositorio: repositorio,
      perfil: perfil,
      feriados: feriadosOffline(),
      batidas: const [],
      gerarId: () => 'id${n++}',
    );
  });

  test('registrar deduz o tipo da batida e grava no repositório', () async {
    final entrada = await ponto.registrar(origem: OrigemBatida.rostoVerificado, agora: quinta.noHorario(8 * 60));
    expect(entrada.tipo, TipoBatida.entrada);
    final intervalo = await ponto.registrar(origem: OrigemBatida.rostoVerificado, agora: quinta.noHorario(12 * 60));
    expect(intervalo.tipo, TipoBatida.saidaIntervalo);
    expect(await repositorio.todas(), hasLength(2));
    expect(ponto.resumoAtual(quinta.noHorario(12 * 60 + 20)).emIntervalo, isTrue);
  });

  test('toque duplo não cria batida repetida', () async {
    await ponto.registrar(origem: OrigemBatida.semVerificacao, agora: quinta.noHorario(8 * 60));
    expect(
      () => ponto.registrar(origem: OrigemBatida.semVerificacao, agora: quinta.noHorario(8 * 60).add(const Duration(seconds: 20))),
      throwsA(isA<BatidaRepetida>()),
    );
  });

  test('ajuste exige justificativa e mantém o original', () async {
    final (:batida, tipo: _) = await ponto.registrar(origem: OrigemBatida.rostoVerificado, agora: quinta.noHorario(8 * 60 + 9));
    expect(
      () => ponto.ajustarHorario(id: batida.id, novoMomento: quinta.noHorario(8 * 60), justificativa: ' ', agora: quinta.noHorario(9 * 60)),
      throwsArgumentError,
    );
    await ponto.ajustarHorario(
      id: batida.id,
      novoMomento: quinta.noHorario(8 * 60),
      justificativa: 'Fila no relógio de ponto',
      agora: quinta.noHorario(9 * 60),
    );
    final ajustada = ponto.encontrar(batida.id)!;
    expect(ajustada.momento, quinta.noHorario(8 * 60));
    expect(ajustada.registradaEm, quinta.noHorario(8 * 60 + 9));
  });

  test('não inclui batida no futuro', () {
    expect(
      () => ponto.incluir(momento: quinta.noHorario(20 * 60), justificativa: 'Esqueci de bater', agora: quinta.noHorario(10 * 60)),
      throwsArgumentError,
    );
  });

  test('mudar o perfil avisa quem escuta o ponto', () async {
    var avisos = 0;
    ponto.addListener(() => avisos++);
    await perfil.atualizar((p) => p.copyWith(nome: 'Bia'));
    expect(avisos, 1);
  });

  test('exemplos entram e saem sem mexer nas batidas reais', () async {
    final real = await ponto.registrar(origem: OrigemBatida.rostoVerificado, agora: quinta.noHorario(8 * 60));
    final criadas = await ponto.carregarDemonstracao(quinta.noHorario(9 * 60));
    expect(criadas, greaterThan(100));
    expect(ponto.quantidadeDeExemplos, criadas);
    expect(perfil.perfil.inicioDoControle!.isBefore(DateTime(2026, 10, 15)), isTrue);

    // Carregar de novo troca os exemplos, sem duplicar.
    await ponto.carregarDemonstracao(quinta.noHorario(9 * 60));
    expect(ponto.quantidadeDeExemplos, criadas);

    await ponto.removerDemonstracao(quinta.noHorario(9 * 60));
    expect(ponto.batidas.single.id, real.batida.id);
    expect(perfil.perfil.inicioDoControle, quinta, reason: 'os dias de exemplo não viram faltas');
  });

  test('sincronizador agenda lembretes e atualiza o widget', () async {
    final relogio = RelogioFixo(quinta.noHorario(9 * 60));
    final notificacoes = NotificacoesEmMemoria();
    final widget = WidgetEmMemoria();
    final sincronizador = Sincronizador(
      ponto: ponto,
      perfil: perfil,
      relogio: relogio,
      notificacoes: notificacoes,
      widget: widget,
    );
    await ponto.registrar(origem: OrigemBatida.rostoVerificado, agora: quinta.noHorario(8 * 60));
    await sincronizador.sincronizar();
    expect(notificacoes.agendados.map((l) => l.tipo), contains(TipoLembrete.jornadaFechando));
    expect(widget.ultimo?.titulo, 'Trabalhando');
    sincronizador.dispose();
    relogio.dispose();
  });
}
