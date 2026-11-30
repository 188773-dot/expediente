import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:expediente/estado/perfil_controller.dart';
import 'package:expediente/telas/ajustes/tela_ajustes.dart';
import 'package:expediente/telas/ajustes/telas_secoes_ajustes.dart';
import 'package:expediente/telas/boas_vindas/tela_boas_vindas.dart';
import 'package:expediente/telas/dinheiro/tela_dinheiro.dart';
import 'package:expediente/telas/dinheiro/tela_simuladores.dart';
import 'package:expediente/telas/direitos/tela_direitos.dart';
import 'package:expediente/telas/estrutura.dart';
import 'package:expediente/telas/graficos/tela_graficos.dart';
import 'package:expediente/telas/historico/tela_ajustar_batida.dart';
import 'package:expediente/telas/historico/tela_detalhe_dia.dart';
import 'package:expediente/telas/historico/tela_historico.dart';
import 'package:expediente/telas/hoje/tela_hoje.dart';
import 'package:expediente/telas/registrar/tela_registrar_ponto.dart';
import 'package:expediente/telas/relatorios/tela_relatorios.dart';
import 'package:expediente/telas/rosto/tela_cadastro_rosto.dart';

/// Caminhos do app num lugar só (evita "string mágica" espalhada pelas telas).
abstract final class Rotas {
  static const boasVindas = '/boas-vindas';
  static const hoje = '/hoje';
  static const historico = '/historico';
  static const graficos = '/graficos';
  static const dinheiro = '/dinheiro';
  static const direitos = '/direitos';
  static const registrar = '/registrar';
  static const cadastroRosto = '/rosto';
  static const relatorios = '/relatorios';
  static const ajustes = '/ajustes';
  static const ferias = '/dinheiro/ferias';
  static const decimoTerceiro = '/dinheiro/decimo-terceiro';

  /// `/historico/dia/2026-11-19`
  static String dia(DateTime data) => '/historico/dia/${_iso(data)}';

  /// `/batida/<id>/ajustar`
  static String ajustarBatida(String id) => '/batida/${Uri.encodeComponent(id)}/ajustar';

  /// `/batida/incluir?data=2026-11-19`
  static String incluirBatida(DateTime data) => '/batida/incluir?data=${_iso(data)}';

  static String ajustesSecao(SecaoAjustes secao) => '/ajustes/${secao.name}';

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// `2026-11-19` → data; inválida → `null`.
DateTime? lerDataDaRota(String? texto) {
  if (texto == null) return null;
  final partes = texto.split('-').map(int.tryParse).toList();
  if (partes case [final int a, final int m, final int d] when m >= 1 && m <= 12 && d >= 1 && d <= 31) {
    return DateTime(a, m, d);
  }
  return null;
}

final chaveNavegadorRaiz = GlobalKey<NavigatorState>();

/// Rotas com abas (StatefulShellRoute: cada aba guarda sua pilha e rolagem) e telas cheias por
/// cima. Quem não terminou as boas-vindas é sempre levado para lá.
GoRouter criarRotas(PerfilController perfil, {String inicial = Rotas.hoje}) => GoRouter(
      navigatorKey: chaveNavegadorRaiz,
      initialLocation: inicial,
      refreshListenable: perfil,
      redirect: (context, estado) {
        final configurado = perfil.perfil.configurado;
        final nasBoasVindas = estado.matchedLocation == Rotas.boasVindas;
        final noCadastroRosto = estado.matchedLocation == Rotas.cadastroRosto;
        if (!configurado && !nasBoasVindas && !noCadastroRosto) return Rotas.boasVindas;
        if (configurado && nasBoasVindas) return Rotas.hoje;
        return null;
      },
      errorBuilder: (context, estado) => TelaNaoEncontrada(caminho: estado.uri.toString()),
      routes: [
        GoRoute(path: '/', redirect: (_, _) => Rotas.hoje),
        GoRoute(path: Rotas.boasVindas, builder: (_, _) => const TelaBoasVindas()),
        StatefulShellRoute.indexedStack(
          builder: (context, estado, navegacao) => EstruturaComAbas(navegacao: navegacao),
          branches: [
            StatefulShellBranch(routes: [GoRoute(path: Rotas.hoje, builder: (_, _) => const TelaHoje())]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: Rotas.historico,
                builder: (_, _) => const TelaHistorico(),
                routes: [
                  GoRoute(
                    path: 'dia/:data',
                    builder: (_, estado) => switch (lerDataDaRota(estado.pathParameters['data'])) {
                      final data? => TelaDetalheDia(data: data),
                      null => TelaNaoEncontrada(caminho: estado.uri.toString()),
                    },
                  ),
                ],
              ),
            ]),
            StatefulShellBranch(routes: [GoRoute(path: Rotas.graficos, builder: (_, _) => const TelaGraficos())]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: Rotas.dinheiro,
                builder: (_, _) => const TelaDinheiro(),
                routes: [
                  GoRoute(path: 'ferias', builder: (_, _) => const TelaSimuladorFerias()),
                  GoRoute(path: 'decimo-terceiro', builder: (_, _) => const TelaSimuladorDecimoTerceiro()),
                ],
              ),
            ]),
            StatefulShellBranch(routes: [GoRoute(path: Rotas.direitos, builder: (_, _) => const TelaDireitos())]),
          ],
        ),
        GoRoute(
          path: Rotas.registrar,
          parentNavigatorKey: chaveNavegadorRaiz,
          pageBuilder: (_, estado) => MaterialPage(
            key: estado.pageKey,
            fullscreenDialog: true,
            child: const TelaRegistrarPonto(),
          ),
        ),
        GoRoute(
          path: Rotas.cadastroRosto,
          parentNavigatorKey: chaveNavegadorRaiz,
          builder: (_, _) => const TelaCadastroRosto(),
        ),
        GoRoute(
          path: '/batida/incluir',
          parentNavigatorKey: chaveNavegadorRaiz,
          builder: (_, estado) => TelaAjustarBatida.incluir(
            data: lerDataDaRota(estado.uri.queryParameters['data']) ?? DateTime.now(),
          ),
        ),
        GoRoute(
          path: '/batida/:id/ajustar',
          parentNavigatorKey: chaveNavegadorRaiz,
          builder: (_, estado) => TelaAjustarBatida.ajustar(id: estado.pathParameters['id']!),
        ),
        GoRoute(
          path: Rotas.relatorios,
          parentNavigatorKey: chaveNavegadorRaiz,
          builder: (_, _) => const TelaRelatorios(),
        ),
        GoRoute(
          path: Rotas.ajustes,
          parentNavigatorKey: chaveNavegadorRaiz,
          builder: (_, _) => const TelaAjustes(),
          routes: [
            GoRoute(
              path: ':secao',
              builder: (_, estado) => switch (SecaoAjustes.values.asNameMap()[estado.pathParameters['secao']]) {
                final secao? => TelaSecaoAjustes(secao: secao),
                null => TelaNaoEncontrada(caminho: estado.uri.toString()),
              },
            ),
          ],
        ),
      ],
    );

class TelaNaoEncontrada extends StatelessWidget {
  const TelaNaoEncontrada({super.key, required this.caminho});

  final String caminho;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Página não encontrada')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Não existe nada em "$caminho".'),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => context.go(Rotas.hoje), child: const Text('Ir para Hoje')),
            ],
          ),
        ),
      );
}
