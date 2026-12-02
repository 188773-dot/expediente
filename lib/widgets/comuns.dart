import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:expediente/core/tema.dart';
import 'package:expediente/dominio/formatos.dart';
import 'package:expediente/widgets/visuais.dart';

/// Cartão com título e conteúdo, usado em todas as telas. [cor] é a cor da aba (no ícone).
class CartaoSecao extends StatelessWidget {
  const CartaoSecao({super.key, this.titulo, this.icone, this.acao, required this.child, this.aoTocar, this.cor});

  final String? titulo;
  final IconData? icone;
  final Widget? acao;
  final Widget child;
  final VoidCallback? aoTocar;
  final Color? cor;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      child: InkWell(
        onTap: aoTocar,
        child: Padding(
          padding: const EdgeInsets.all(Espaco.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (titulo != null) ...[
                Row(
                  children: [
                    if (icone != null) ...[
                      IconeColorido(icone!, cor: cor ?? tema.colorScheme.primary, tamanho: 30),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Text(titulo!, style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    ),
                    ?acao,
                  ],
                ),
                const SizedBox(height: 10),
              ],
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// "Rótulo ........ valor", com destaque opcional.
class LinhaValor extends StatelessWidget {
  const LinhaValor(this.rotulo, this.valor, {super.key, this.destaque = false, this.cor, this.detalhe});

  final String rotulo;
  final String valor;
  final String? detalhe;
  final bool destaque;
  final Color? cor;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).textTheme;
    final estilo = (destaque ? tema.titleMedium : tema.bodyMedium)?.copyWith(color: cor);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(rotulo, style: destaque ? tema.titleMedium : tema.bodyMedium),
                if (detalhe != null) Text(detalhe!, style: tema.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: Espaco.p),
          Text(valor, style: estilo),
        ],
      ),
    );
  }
}

/// Saldo de horas colorido: verde se positivo, vermelho se negativo.
class TextoSaldo extends StatelessWidget {
  const TextoSaldo(this.minutos, {super.key, this.estilo});

  final int minutos;
  final TextStyle? estilo;

  @override
  Widget build(BuildContext context) => Text(
    formatarSaldo(minutos),
    style: (estilo ?? DefaultTextStyle.of(context).style).copyWith(
      color: Theme.of(context).colorScheme.doSaldo(minutos),
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );
}

/// Aviso (texto com ícone) para alertas da CLT e mensagens de atenção.
class Aviso extends StatelessWidget {
  const Aviso(this.texto, {super.key, this.icone = Icons.warning_amber_rounded});

  final String texto;
  final IconData icone;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, size: 18, color: cores.atencao),
          const SizedBox(width: Espaco.p),
          Expanded(child: Text(texto, style: Theme.of(context).textTheme.bodySmall)),
        ],
      ),
    );
  }
}

/// Tela ou lista vazia.
class EstadoVazio extends StatelessWidget {
  const EstadoVazio({super.key, required this.icone, required this.titulo, this.texto, this.acao});

  final IconData icone;
  final String titulo;
  final String? texto;
  final Widget? acao;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Espaco.g),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icone, size: 48, color: tema.colorScheme.outline),
            const SizedBox(height: Espaco.m),
            Text(titulo, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
            if (texto != null) ...[
              const SizedBox(height: Espaco.p),
              Text(texto!, style: tema.textTheme.bodyMedium, textAlign: TextAlign.center),
            ],
            if (acao != null) ...[const SizedBox(height: Espaco.m), acao!],
          ],
        ),
      ),
    );
  }
}

/// Lista padrão das telas: rolagem com espaçamento entre cartões.
class ListaDeCartoes extends StatelessWidget {
  const ListaDeCartoes({super.key, required this.children, this.rodape = 88});

  final List<Widget> children;

  /// Espaço no fim (para não ficar atrás de um botão flutuante).
  final double rodape;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, limites) {
      // Em telas largas (tablet), os cartões ficam numa coluna central; a rolagem continua na
      // tela toda. No celular, a margem é a de sempre.
      final lateral = math.max(Espaco.m, (limites.maxWidth - larguraMaximaConteudo) / 2);
      return ListView.separated(
        padding: EdgeInsets.fromLTRB(lateral, Espaco.p, lateral, rodape),
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, i) => children[i],
      );
    },
  );
}

void mostrarMensagem(BuildContext context, String texto) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(texto)));

Future<bool> confirmar(
  BuildContext context, {
  required String titulo,
  required String texto,
  String confirmar = 'Confirmar',
  bool perigoso = false,
}) async {
  final resposta = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(titulo),
      content: Text(texto),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
        FilledButton(
          style: perigoso ? FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error) : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmar),
        ),
      ],
    ),
  );
  return resposta ?? false;
}

/// Escolhe um horário (minutos desde a meia-noite) com o relógio do Material.
Future<int?> escolherHorario(BuildContext context, int atual, {String? titulo}) async {
  final escolhido = await showTimePicker(
    context: context,
    helpText: titulo,
    initialTime: TimeOfDay(hour: atual ~/ 60 % 24, minute: atual % 60),
    builder: (context, child) =>
        MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
  );
  return escolhido == null ? null : escolhido.hour * 60 + escolhido.minute;
}
