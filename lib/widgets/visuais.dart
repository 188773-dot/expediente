import 'package:flutter/material.dart';

import 'package:expediente/core/tema.dart';

/// Painel de destaque com gradiente (o "herói" de cada aba). Todo o texto dentro fica branco.
class PainelDestaque extends StatelessWidget {
  const PainelDestaque({super.key, required this.cor, this.corFinal, required this.child, this.aoTocar});

  final Color cor;

  /// Fim do gradiente; por padrão, a [cor] puxada para o petróleo.
  final Color? corFinal;
  final Widget child;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    final fim = corFinal ?? Color.lerp(cor, Marca.petroleo, 0.6)!;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [cor, fim]),
        boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.25), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: aoTocar,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white),
              child: IconTheme.merge(data: const IconThemeData(color: Colors.white), child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Informação curta em formato de pílula, para usar dentro do [PainelDestaque].
class PilulaInfo extends StatelessWidget {
  const PilulaInfo(this.texto, {super.key, required this.icone});

  final String texto;
  final IconData icone;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icone, size: 16, color: Colors.white),
            const SizedBox(width: 6),
            Flexible(
              child: Text(texto, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)),
            ),
          ],
        ),
      );
}

/// Número-resumo com ícone colorido: "Líquido estimado · R$ 3.191,40".
class IndicadorResumo extends StatelessWidget {
  const IndicadorResumo({
    super.key,
    required this.icone,
    required this.rotulo,
    required this.valor,
    required this.cor,
    this.detalhe,
    this.aoTocar,
  });

  final IconData icone;
  final String rotulo;
  final String valor;
  final String? detalhe;
  final Color cor;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      child: InkWell(
        onTap: aoTocar,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconeColorido(icone, cor: cor),
              const SizedBox(height: 10),
              Text(rotulo, style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(valor, style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              ),
              if (detalhe != null) ...[
                const SizedBox(height: 2),
                Text(detalhe!, style: tema.textTheme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Ícone dentro de um quadradinho arredondado na cor indicada (fundo bem claro).
class IconeColorido extends StatelessWidget {
  const IconeColorido(this.icone, {super.key, required this.cor, this.tamanho = 34});

  final IconData icone;
  final Color cor;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Container(
        width: tamanho,
        height: tamanho,
        decoration: BoxDecoration(color: cor.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
        child: Icon(icone, size: tamanho * 0.55, color: cor),
      );
}

/// Linha de informação com ícone colorido à esquerda (uma ideia por linha).
class LinhaIcone extends StatelessWidget {
  const LinhaIcone({super.key, required this.icone, required this.cor, required this.texto, this.detalhe});

  final IconData icone;
  final Color cor;
  final String texto;
  final String? detalhe;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          IconeColorido(icone, cor: cor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(texto, style: tema.textTheme.bodyMedium),
                if (detalhe != null) Text(detalhe!, style: tema.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Pílula de saldo colorida ("+1h02" verde, "−1h15" vermelho).
class PilulaSaldo extends StatelessWidget {
  const PilulaSaldo(this.texto, {super.key, required this.cor});

  final String texto;
  final Color cor;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: cor.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(999)),
        child: Text(texto, style: TextStyle(color: cor, fontWeight: FontWeight.w600, fontSize: 12)),
      );
}

/// Seletor de mês compacto: "‹  novembro de 2026  ›".
class SeletorMes extends StatelessWidget {
  const SeletorMes({
    super.key,
    required this.titulo,
    required this.cor,
    this.aoVoltar,
    this.aoAvancar,
    this.subtitulo,
  });

  final String titulo;
  final Widget? subtitulo;
  final Color cor;
  final VoidCallback? aoVoltar;
  final VoidCallback? aoAvancar;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          IconButton.filledTonal(
            tooltip: 'Mês anterior',
            onPressed: aoVoltar,
            icon: const Icon(Icons.chevron_left),
            style: IconButton.styleFrom(backgroundColor: cor.withValues(alpha: 0.12), foregroundColor: cor),
          ),
          Expanded(
            child: Column(
              children: [
                Text(titulo, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                ?subtitulo,
              ],
            ),
          ),
          IconButton.filledTonal(
            tooltip: 'Próximo mês',
            onPressed: aoAvancar,
            icon: const Icon(Icons.chevron_right),
            style: IconButton.styleFrom(backgroundColor: cor.withValues(alpha: 0.12), foregroundColor: cor),
          ),
        ],
      );
}

/// Números-resumo lado a lado, todos com a mesma altura (o rótulo de um pode quebrar em 2 linhas).
class LinhaDeIndicadores extends StatelessWidget {
  const LinhaDeIndicadores({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, filho) in children.indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: filho),
            ],
          ],
        ),
      );
}

/// A marca do app (o "E" do ícone), usada no topo da barra lateral em telas largas.
class MarcaExpediente extends StatelessWidget {
  const MarcaExpediente({super.key, this.tamanho = 44});

  final double tamanho;

  @override
  Widget build(BuildContext context) => Container(
        width: tamanho,
        height: tamanho,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(tamanho * 0.28),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Marca.verdeAgua, Marca.petroleo],
          ),
        ),
        child: Text(
          'E',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: tamanho * 0.5),
        ),
      );
}

/// Limita a largura do conteúdo em telas largas e o centraliza (no celular não muda nada).
class LarguraDeLeitura extends StatelessWidget {
  const LarguraDeLeitura({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: larguraMaximaConteudo),
          child: child,
        ),
      );
}
