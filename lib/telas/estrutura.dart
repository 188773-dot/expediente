import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:expediente/core/rotas.dart';
import 'package:expediente/core/tema.dart';
import 'package:expediente/widgets/visuais.dart';

/// As 5 abas. No celular ficam embaixo (NavigationBar); em tablet ou tela larga, numa barra
/// lateral (NavigationRail). Ajustes fica num ícone no topo de cada aba ([BotaoAjustes]).
class EstruturaComAbas extends StatelessWidget {
  const EstruturaComAbas({super.key, required this.navegacao});

  final StatefulNavigationShell navegacao;

  // Cada aba tem a sua cor (ver [AbaApp]); o ícone selecionado e o indicador usam essa cor.
  static const _abas = [
    (icone: Icons.today_outlined, selecionado: Icons.today, rotulo: 'Hoje'),
    (icone: Icons.calendar_month_outlined, selecionado: Icons.calendar_month, rotulo: 'Histórico'),
    (icone: Icons.bar_chart_outlined, selecionado: Icons.bar_chart, rotulo: 'Gráficos'),
    (icone: Icons.payments_outlined, selecionado: Icons.payments, rotulo: 'Dinheiro'),
    (icone: Icons.gavel_outlined, selecionado: Icons.gavel, rotulo: 'Direitos'),
  ];

  /// Tocar de novo na aba atual volta para o início dela.
  void _irPara(int i) => navegacao.goBranch(i, initialLocation: i == navegacao.currentIndex);

  @override
  Widget build(BuildContext context) {
    final tamanho = MediaQuery.sizeOf(context);
    final indicador = AbaApp.values[navegacao.currentIndex].cor.withValues(alpha: 0.18);
    // Barra lateral só com altura suficiente para as 5 abas (celular deitado continua com a de baixo).
    final barraLateral = tamanho.width >= larguraTelaLarga && tamanho.height >= 480;

    if (!barraLateral) {
      return Scaffold(
        body: navegacao,
        bottomNavigationBar: NavigationBar(
          selectedIndex: navegacao.currentIndex,
          indicatorColor: indicador,
          onDestinationSelected: _irPara,
          destinations: [
            for (final (i, aba) in _abas.indexed)
              NavigationDestination(
                icon: Icon(aba.icone),
                selectedIcon: Icon(aba.selecionado, color: AbaApp.values[i].cor),
                label: aba.rotulo,
              ),
          ],
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: navegacao.currentIndex,
            indicatorColor: indicador,
            onDestinationSelected: _irPara,
            labelType: NavigationRailLabelType.all,
            leading: const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: MarcaExpediente()),
            destinations: [
              for (final (i, aba) in _abas.indexed)
                NavigationRailDestination(
                  icon: Icon(aba.icone),
                  selectedIcon: Icon(aba.selecionado, color: AbaApp.values[i].cor),
                  label: Text(aba.rotulo),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: navegacao),
        ],
      ),
    );
  }
}

/// Ícone de engrenagem que abre os Ajustes.
class BotaoAjustes extends StatelessWidget {
  const BotaoAjustes({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Ajustes',
    icon: const Icon(Icons.settings_outlined),
    onPressed: () => context.push(Rotas.ajustes),
  );
}
