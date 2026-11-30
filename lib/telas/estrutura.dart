import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:expediente/core/rotas.dart';
import 'package:expediente/core/tema.dart';

/// As 5 abas de baixo. Ajustes fica num ícone no topo de cada aba ([BotaoAjustes]).
class EstruturaComAbas extends StatelessWidget {
  const EstruturaComAbas({super.key, required this.navegacao});

  final StatefulNavigationShell navegacao;

  // Cada aba tem a sua cor (ver [AbaApp]); o ícone selecionado e o indicador usam essa cor.
  static const _destinos = [
    NavigationDestination(
        icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today, color: Marca.verdeAgua), label: 'Hoje'),
    NavigationDestination(
        icon: Icon(Icons.calendar_month_outlined),
        selectedIcon: Icon(Icons.calendar_month, color: Marca.azul),
        label: 'Histórico'),
    NavigationDestination(
        icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart, color: Marca.lavanda), label: 'Gráficos'),
    NavigationDestination(
        icon: Icon(Icons.payments_outlined), selectedIcon: Icon(Icons.payments, color: Marca.verde), label: 'Dinheiro'),
    NavigationDestination(
        icon: Icon(Icons.gavel_outlined), selectedIcon: Icon(Icons.gavel, color: Marca.areia), label: 'Direitos'),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        body: navegacao,
        bottomNavigationBar: NavigationBar(
          selectedIndex: navegacao.currentIndex,
          indicatorColor: AbaApp.values[navegacao.currentIndex].cor.withValues(alpha: 0.18),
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
