import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:expediente/core/rotas.dart';

/// As 5 abas de baixo. Ajustes fica num ícone no topo de cada aba ([BotaoAjustes]).
class EstruturaComAbas extends StatelessWidget {
  const EstruturaComAbas({super.key, required this.navegacao});

  final StatefulNavigationShell navegacao;

  static const _destinos = [
    NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today), label: 'Hoje'),
    NavigationDestination(
        icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Histórico'),
    NavigationDestination(icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart), label: 'Gráficos'),
    NavigationDestination(icon: Icon(Icons.payments_outlined), selectedIcon: Icon(Icons.payments), label: 'Dinheiro'),
    NavigationDestination(icon: Icon(Icons.gavel_outlined), selectedIcon: Icon(Icons.gavel), label: 'Direitos'),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        body: navegacao,
        bottomNavigationBar: NavigationBar(
          selectedIndex: navegacao.currentIndex,
          destinations: _destinos,
          // Tocar de novo na aba atual volta para o início dela.
          onDestinationSelected: (i) => navegacao.goBranch(i, initialLocation: i == navegacao.currentIndex),
        ),
      );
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
