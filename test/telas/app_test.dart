import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:expediente/app.dart';
import 'package:expediente/core/dependencias.dart';
import 'package:expediente/dados/cliente_http.dart';
import 'package:expediente/dados/repositorios.dart';
import 'package:expediente/dados/servicos_publicos.dart';
import 'package:expediente/dominio/batida.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/perfil.dart';
import 'package:expediente/estado/contexto_dia_controller.dart';
import 'package:expediente/estado/feriados_controller.dart';
import 'package:expediente/estado/perfil_controller.dart';
import 'package:expediente/estado/ponto_controller.dart';
import 'package:expediente/estado/relogio.dart';
import 'package:expediente/estado/rosto_controller.dart';
import 'package:expediente/estado/sincronizador.dart';
import 'package:expediente/servicos/notificacoes.dart';
import 'package:expediente/servicos/widget_tela_inicial.dart';
import 'package:expediente/widgets/visuais.dart';

import '../apoio.dart';

/// O app inteiro, com tudo em memória, sem internet e sem câmera.
class AppDeTeste {
  AppDeTeste({required Perfil perfil, List<Batida> batidas = const [], DateTime? agora}) {
    relogio = RelogioFixo(agora ?? quinta.noHorario(9 * 60));
    final http0 = ClienteHttp(cliente: MockClient((_) async => http.Response('', 503)), tentativas: 1, espera: Duration.zero);
    this.perfil = PerfilController(RepositorioPerfilMemoria(), perfil);
    feriados = FeriadosController(ServicoFeriados(http0));
    ponto = PontoController(
      repositorio: RepositorioBatidasMemoria(batidas),
      perfil: this.perfil,
      feriados: feriados,
      batidas: batidas,
    );
    sincronizador = Sincronizador(
      ponto: ponto,
      perfil: this.perfil,
      relogio: relogio,
      notificacoes: notificacoes,
      widget: WidgetEmMemoria(),
    );
    app = AppExpediente(
      relogio: relogio,
      perfil: this.perfil,
      feriados: feriados,
      ponto: ponto,
      contexto: ContextoDiaController(clima: ServicoClima(http0), servicoTrajeto: ServicoTrajeto(http0)),
      rosto: RostoController(RepositorioRostoMemoria(), null),
      dependencias: Dependencias(
        http: http0,
        enderecos: ServicoEnderecos(http0),
        notificacoes: notificacoes,
        widget: WidgetEmMemoria(),
        sincronizador: sincronizador,
        cameraDisponivel: false,
      ),
    );
  }

  late final RelogioFixo relogio;
  late final PerfilController perfil;
  late final FeriadosController feriados;
  late final PontoController ponto;
  late final Sincronizador sincronizador;
  final notificacoes = NotificacoesEmMemoria();
  late final AppExpediente app;

  Future<void> montar(WidgetTester tester, {Size tela = const Size(1080, 2340)}) async {
    tester.view.physicalSize = tela; // padrão: ~ 411 x 891, um celular comum
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    addTearDown(sincronizador.dispose);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('tablet: barra lateral e conteúdo centralizado', (tester) async {
    final t = AppDeTeste(perfil: perfilConfigurado());
    await t.montar(tester, tela: const Size(3360, 2100)); // ~ 1280 x 800, tablet deitado

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    // Os cartões não esticam até a borda: ficam numa coluna de no máximo 720.
    expect(tester.getSize(find.byType(PainelDestaque)).width, lessThanOrEqualTo(720));

    await tester.tap(find.text('Dinheiro'));
    await tester.pumpAndSettle();
    expect(find.text('Ganho até agora'), findsOneWidget);
  });

  testWidgets('primeiro uso abre as boas-vindas e exige o salário', (tester) async {
    final t = AppDeTeste(perfil: Perfil.inicial(quinta));
    await t.montar(tester);

    expect(find.text('Bem-vindo ao Expediente'), findsOneWidget);
    expect(find.text('Informe o salário para continuar.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Salário bruto mensal'), '3500,00');
    await tester.pump();
    expect(t.perfil.perfil.contrato.salario, 0, reason: 'só grava ao avançar');
    await tester.tap(find.widgetWithText(FilledButton, 'Continuar'));
    await tester.pumpAndSettle();
    expect(t.perfil.perfil.contrato.salario, 350000);
    expect(find.text('Escala'), findsOneWidget);
  });

  testWidgets('card "Fim do expediente" só aparece quando há hora de fim', (tester) async {
    final comCasa = perfilConfigurado().copyWith(
      casa: () => const Endereco(descricao: 'Casa', latitude: -28.26, longitude: -52.40),
    );
    final domingo = DateTime(2026, 11, 22);
    // Trabalhando num domingo (sem jornada prevista): não há como prever a hora de ir embora.
    final noDomingo = AppDeTeste(
      perfil: comCasa,
      batidas: batidasNoDia(domingo, ['23:00']),
      agora: domingo.noHorario(23 * 60 + 30),
    );
    await noDomingo.montar(tester);
    expect(find.text('Trabalhando'), findsOneWidget);
    expect(find.textContaining('Expediente termina às'), findsNothing);
    expect(find.textContaining('Em casa por volta'), findsNothing);

    // Dia útil em andamento: o card aparece.
    final naQuinta = AppDeTeste(perfil: comCasa, batidas: batidasNoDia(quinta, ['08:00']));
    await tester.pumpWidget(const SizedBox());
    await naQuinta.montar(tester);
    expect(find.textContaining('Expediente termina às'), findsOneWidget);
    await tester.pump(const Duration(seconds: 11)); // deixa terminar os temporizadores dos dois apps
  });

  testWidgets('Hoje → Registrar sem verificação → volta com a entrada', (tester) async {
    final t = AppDeTeste(perfil: perfilConfigurado());
    await t.montar(tester);

    expect(find.text('Ainda sem batidas'), findsOneWidget);
    expect(find.textContaining('Bom dia, Ana'), findsOneWidget);
    await tester.tap(find.text('Registrar entrada'));
    await tester.pumpAndSettle();

    // Sem câmera nem rosto cadastrado: só o registro sem verificação.
    expect(find.text('Registrar entrada sem verificação'), findsOneWidget);
    await tester.tap(find.text('Registrar entrada sem verificação'));
    await tester.pump();
    expect(find.text('Entrada registrada às 9h'), findsOneWidget);
    expect(find.text('Sem verificação'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3)); // volta sozinho
    await tester.pumpAndSettle();
    expect(find.text('Trabalhando'), findsOneWidget);
    expect(find.text('Fecha às 18h48'), findsOneWidget);
    expect(t.ponto.batidas.single.origem, OrigemBatida.semVerificacao);
  });

  testWidgets('as cinco abas abrem com dados do mês', (tester) async {
    final batidas = [
      for (final d in diasEntre(DateTime(2026, 11, 2), DateTime(2026, 11, 18)))
        if (d.weekday <= 5) ...batidasNoDia(d, ['08:00', '12:00', '13:00', d.day.isEven ? '18:30' : '17:48']),
    ];
    final t = AppDeTeste(perfil: perfilConfigurado(), batidas: batidas);
    await t.montar(tester);

    await tester.tap(find.text('Histórico'));
    await tester.pumpAndSettle();
    expect(find.text('novembro de 2026'), findsOneWidget);
    expect(find.textContaining('Saldo do mês'), findsOneWidget);

    await tester.tap(find.text('Calendário'));
    await tester.pumpAndSettle();
    expect(find.text('Saldo positivo'), findsOneWidget);

    await tester.tap(find.text('Gráficos'));
    await tester.pumpAndSettle();
    expect(find.text('Horas extras por dia'), findsOneWidget);

    await tester.tap(find.text('Dinheiro'));
    await tester.pumpAndSettle();
    expect(find.text('Ganho até agora'), findsOneWidget);
    expect(find.text('Líquido estimado'), findsOneWidget);

    await tester.tap(find.text('Direitos'));
    await tester.pumpAndSettle();
    expect(find.text('Próximos feriados'), findsOneWidget);
    expect(find.text('Amanhã é feriado: Dia Nacional de Zumbi e da Consciência Negra'), findsOneWidget);
  });

  testWidgets('modo demonstração preenche o histórico e o teste de notificação dispara', (tester) async {
    final t = AppDeTeste(perfil: perfilConfigurado());
    await t.montar(tester);

    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Demonstração'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demonstração'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Carregar dados de exemplo'));
    await tester.pumpAndSettle();
    expect(t.ponto.quantidadeDeExemplos, greaterThan(100));
    expect(find.textContaining('batidas de exemplo criadas'), findsOneWidget);
    expect(find.text('Remover os exemplos'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5)); // o aviso de baixo some sozinho
    await tester.pumpAndSettle();

    // Lembretes > Testar notificação
    await tester.tap(find.byTooltip('Voltar').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Lembretes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lembretes'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Testar notificação (chega em 10 segundos)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Testar notificação (chega em 10 segundos)'));
    await tester.pumpAndSettle();
    expect(t.notificacoes.testes, 1);
  });

  testWidgets('ajustar batida exige justificativa e guarda o original', (tester) async {
    final batidas = batidasNoDia(DateTime(2026, 11, 18), ['08:12', '12:00', '13:00', '17:48']);
    final t = AppDeTeste(perfil: perfilConfigurado(), batidas: batidas);
    await t.montar(tester);

    await tester.tap(find.text('Histórico'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('quarta'));
    await tester.pumpAndSettle();
    expect(find.textContaining('8h12'), findsOneWidget);

    await tester.tap(find.textContaining('8h12'));
    await tester.pumpAndSettle();
    expect(find.text('Registro original'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
    await tester.pumpAndSettle();
    expect(find.text('Explique o motivo (pelo menos 5 letras).'), findsOneWidget);

    await tester.tap(find.text('Desconsiderar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Justificativa (obrigatória)'), 'Batida duplicada');
    await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
    await tester.pumpAndSettle();

    final b = t.ponto.encontrar(batidas.first.id)!;
    expect(b.desconsiderada, isTrue);
    expect(b.registradaEm, batidas.first.registradaEm);
    expect(t.ponto.batidas, hasLength(4), reason: 'nada é apagado');
  });
}
