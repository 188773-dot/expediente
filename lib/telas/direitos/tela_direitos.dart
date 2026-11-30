import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:expediente/core/rotas.dart';
import 'package:expediente/core/tema.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/feriado.dart';
import 'package:expediente/dominio/ferias_e_13.dart';
import 'package:expediente/dominio/formatos.dart';
import 'package:expediente/estado/feriados_controller.dart';
import 'package:expediente/estado/ponto_controller.dart';
import 'package:expediente/estado/relogio.dart';
import 'package:expediente/telas/estrutura.dart';
import 'package:expediente/widgets/comuns.dart';

/// Regras e direitos: banco de horas com vencimentos, feriados do ano e situação das férias.
class TelaDireitos extends StatelessWidget {
  const TelaDireitos({super.key});

  @override
  Widget build(BuildContext context) {
    final ponto = context.watch<PontoController>();
    final feriados = context.watch<FeriadosController>();
    final agora = context.read<Relogio>().agora();
    final hoje = agora.somenteData;
    final perfil = ponto.perfil;

    return Scaffold(
      appBar: AppBar(title: const Text('Direitos'), actions: const [BotaoAjustes()]),
      body: ListaDeCartoes(
        rodape: Espaco.g,
        children: [
          _CartaoBanco(ponto: ponto, agora: agora),
          _CartaoFeriados(
            feriados: [...feriados.doAno(hoje.year), ...feriados.doAno(hoje.year + 1)],
            hoje: hoje,
          ),
          _CartaoFerias(periodos: periodosDeFerias(
            admissao: perfil.contrato.admissao,
            hoje: hoje,
            gozadas: perfil.feriasGozadas,
          ), hoje: hoje),
          const _CartaoRegras(),
        ],
      ),
    );
  }
}

class _CartaoBanco extends StatelessWidget {
  const _CartaoBanco({required this.ponto, required this.agora});

  final PontoController ponto;
  final DateTime agora;

  @override
  Widget build(BuildContext context) {
    final contrato = ponto.perfil.contrato;
    if (!contrato.bancoDeHoras) {
      return CartaoSecao(
        titulo: 'Banco de horas',
        icone: Icons.savings_outlined,
        aoTocar: () => context.push(Rotas.ajustesSecao(.contrato)),
        child: const Text('Seu contrato está como "extras pagas". Se a empresa usa banco de horas, ative em '
            'Ajustes > Contrato para ver créditos e vencimentos.'),
      );
    }
    final banco = ponto.banco(agora);
    final hoje = agora.somenteData;
    final tema = Theme.of(context);
    return CartaoSecao(
      titulo: 'Banco de horas',
      icone: Icons.savings_outlined,
      acao: TextoSaldo(banco.saldo, estilo: tema.textTheme.titleMedium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Validade de ${contar(contrato.validadeBancoMeses, 'mês', 'meses')} (CLT, art. 59, §5º). '
              'As horas mais antigas são usadas primeiro.', style: tema.textTheme.bodySmall),
          if (banco.vencidos > 0)
            Aviso('${formatarDuracao(banco.vencidos)} venceram sem compensação. Devem ser pagas como extras.'),
          if (banco.debito > 0) Aviso('Débito de ${formatarDuracao(banco.debito)} a compensar.', icone: Icons.info_outline),
          const SizedBox(height: Espaco.p),
          if (banco.creditosAtivos.isEmpty)
            const Text('Nenhum crédito ativo.')
          else
            for (final c in banco.creditosAtivos.take(8))
              LinhaValor(
                'Feito em ${formatarData(c.data)}',
                formatarDuracao(c.restante),
                detalhe: 'Vence em ${formatarData(c.vencimento)} (${contar(c.diasParaVencer(hoje), 'dia', 'dias')})',
                cor: c.diasParaVencer(hoje) <= ponto.perfil.lembretes.diasAvisoBanco ? tema.colorScheme.negativo : null,
              ),
          if (banco.creditosAtivos.length > 8) Text('e mais ${banco.creditosAtivos.length - 8}…'),
        ],
      ),
    );
  }
}

class _CartaoFeriados extends StatelessWidget {
  const _CartaoFeriados({required this.feriados, required this.hoje});

  final List<Feriado> feriados;
  final DateTime hoje;

  @override
  Widget build(BuildContext context) {
    final proximos = feriados.where((f) => !f.data.isBefore(hoje)).take(10).toList();
    final tema = Theme.of(context);
    final proximo = proximos.firstOrNull;
    return CartaoSecao(
      titulo: 'Próximos feriados',
      icone: Icons.celebration_outlined,
      acao: TextButton(
        onPressed: () => context.push(Rotas.ajustesSecao(.feriados)),
        child: const Text('Locais'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (proximo != null)
            Text(
              switch (hoje.diasAte(proximo.data)) {
                0 => 'Hoje é feriado: ${proximo.nome}!',
                1 => 'Amanhã é feriado: ${proximo.nome}',
                final n => 'Faltam $n dias para ${proximo.nome}',
              },
              style: tema.textTheme.titleMedium,
            ),
          const SizedBox(height: Espaco.p),
          for (final f in proximos)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: CircleAvatar(
                backgroundColor: f.pertoDoFimDeSemana ? tema.colorScheme.tertiaryContainer : null,
                child: Text('${f.data.day}'),
              ),
              title: Text(f.nome),
              subtitle: Text([
                '${nomesDiasSemana[f.data.weekday]}, ${formatarData(f.data)}',
                if (f.abrangencia == AbrangenciaFeriado.local) 'local',
                ?f.destaque,
              ].join(' · ')),
            ),
          Text(
            'Feriados nacionais pela BrasilAPI (ou calculados, sem internet). Carnaval e Corpus Christi são ponto '
            'facultativo: se a sua cidade ou convenção der folga, inclua em Locais.',
            style: tema.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _CartaoFerias extends StatelessWidget {
  const _CartaoFerias({required this.periodos, required this.hoje});

  final List<PeriodoFerias> periodos;
  final DateTime hoje;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final relevantes = periodos.where((p) => p.situacao(hoje) is! Gozada).toList();
    return CartaoSecao(
      titulo: 'Férias',
      icone: Icons.beach_access_outlined,
      acao: TextButton(onPressed: () => context.go(Rotas.ferias), child: const Text('Simular')),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (relevantes.isEmpty) const Text('Todas as férias até agora foram tiradas.'),
          for (final p in relevantes)
            Padding(
              padding: const EdgeInsets.only(bottom: Espaco.p),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Período ${p.indice + 1}: ${formatarData(p.inicioAquisitivo)} a ${formatarData(p.fimAquisitivo)}',
                      style: tema.textTheme.titleSmall),
                  switch (p.situacao(hoje)) {
                    EmAquisicao(:final dias) =>
                      Text('Em aquisição: faltam ${contar(dias, 'dia', 'dias')} para ter direito a 30 dias.'),
                    Disponivel(:final limite, :final dias) => Text(
                        'Disponível. Precisa começar até ${formatarData(limite)} (${contar(dias, 'dia', 'dias')}).',
                        style: TextStyle(color: dias <= 60 ? tema.colorScheme.negativo : null),
                      ),
                    PrazoEstourando(:final prazo, :final dias) => Aviso(
                        'Tire já: o prazo acaba em ${formatarData(prazo)} (${contar(dias, 'dia', 'dias')}). '
                        'Os dias de férias depois dessa data são pagos em dobro (CLT, art. 137).'),
                    Vencida(:final prazo) => Aviso(
                        'Vencidas: o prazo acabou em ${formatarData(prazo)}. Devem ser pagas em dobro (CLT, art. 137).'),
                    Gozada() => const Text('Tiradas.'),
                  },
                ],
              ),
            ),
          Text('Marque as férias já tiradas em Ajustes > Contrato.', style: tema.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _CartaoRegras extends StatelessWidget {
  const _CartaoRegras();

  static const _regras = [
    ('Jornada', 'Até 8h por dia e 44h por semana (CF, art. 7º, XIII). Variações de até 5 min por batida, '
        'no máximo 10 min no dia, não contam (CLT, art. 58, §1º).'),
    ('Horas extras', 'No máximo 2h por dia (art. 59), com adicional mínimo de 50%. Em domingos e feriados, '
        'o usual é 100%.'),
    ('Intervalo', 'Acima de 6h de jornada: 1h a 2h de intervalo. Entre 4h e 6h: 15 min (art. 71).'),
    ('Entre jornadas', 'Pelo menos 11h de descanso entre um dia de trabalho e o próximo (art. 66).'),
    ('Trabalho noturno', 'Das 22h às 5h. A hora vale 52min30s e tem adicional de pelo menos 20% (art. 73).'),
    ('DSR', 'Extras e adicional noturno habituais aumentam o descanso semanal remunerado (Lei 605/49).'),
    ('Férias', '30 dias após cada 12 meses, com 1/3 a mais. Pode vender 10 dias (art. 143). Pagamento até '
        '2 dias antes (art. 145).'),
    ('13º salário', '1/12 por mês com 15 dias ou mais de trabalho. 1ª parcela até 30/11, 2ª até 20/12.'),
    ('FGTS', '8% do salário bruto depositados todo mês pela empresa.'),
  ];

  @override
  Widget build(BuildContext context) => CartaoSecao(
        titulo: 'Regras da CLT, resumidas',
        icone: Icons.menu_book_outlined,
        child: Column(
          children: [
            for (final (titulo, texto) in _regras)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(titulo),
                childrenPadding: const EdgeInsets.only(bottom: Espaco.p),
                expandedAlignment: Alignment.centerLeft,
                children: [Text(texto)],
              ),
            Text('Informativo. Acordos e convenções coletivas podem ter regras próprias.',
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      );
}
