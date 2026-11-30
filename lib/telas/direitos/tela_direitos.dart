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
import 'package:expediente/widgets/visuais.dart';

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

    final listaFeriados = [...feriados.doAno(hoje.year), ...feriados.doAno(hoje.year + 1)];
    final periodos = periodosDeFerias(admissao: perfil.contrato.admissao, hoje: hoje, gozadas: perfil.feriasGozadas);

    return Scaffold(
      appBar: AppBar(title: const Text('Direitos'), actions: const [BotaoAjustes()]),
      body: ListaDeCartoes(
        rodape: Espaco.g,
        children: [
          _ResumoDireitos(
            proximoFeriado: listaFeriados.where((f) => !f.data.isBefore(hoje)).firstOrNull,
            ferias: _maisUrgente(periodos, hoje),
            ponto: ponto,
            agora: agora,
          ),
          _CartaoFeriados(feriados: listaFeriados, hoje: hoje),
          _CartaoFerias(periodos: periodos, hoje: hoje),
          if (perfil.contrato.bancoDeHoras) _CartaoBanco(ponto: ponto, agora: agora),
          const _CartaoRegras(),
        ],
      ),
    );
  }

  /// A situação de férias que mais pede atenção: vencida > prazo estourando > disponível > em aquisição.
  static SituacaoFerias? _maisUrgente(List<PeriodoFerias> periodos, DateTime hoje) {
    final situacoes = periodos.map((p) => p.situacao(hoje)).where((s) => s is! Gozada).toList();
    int prioridade(SituacaoFerias s) => switch (s) {
          Vencida() => 0,
          PrazoEstourando() => 1,
          Disponivel() => 2,
          EmAquisicao() => 3,
          Gozada() => 4,
        };
    situacoes.sort((a, b) => prioridade(a).compareTo(prioridade(b)));
    return situacoes.firstOrNull;
  }
}

/// Três números no topo: próximo feriado, férias e banco de horas.
class _ResumoDireitos extends StatelessWidget {
  const _ResumoDireitos({
    required this.proximoFeriado,
    required this.ferias,
    required this.ponto,
    required this.agora,
  });

  final Feriado? proximoFeriado;
  final SituacaoFerias? ferias;
  final PontoController ponto;
  final DateTime agora;

  @override
  Widget build(BuildContext context) {
    final hoje = agora.somenteData;
    final feriado = proximoFeriado;
    final bancoAtivo = ponto.perfil.contrato.bancoDeHoras;
    return LinhaDeIndicadores(
      children: [
        IndicadorResumo(
          icone: Icons.celebration_outlined,
          rotulo: 'Próximo feriado',
          valor: switch (feriado == null ? null : hoje.diasAte(feriado.data)) {
            null => '—',
            0 => 'Hoje',
            1 => 'Amanhã',
            final n => 'Em $n dias',
          },
          detalhe: feriado?.nome,
          cor: Marca.areia,
        ),
        IndicadorResumo(
          icone: Icons.beach_access_outlined,
          rotulo: 'Férias',
          valor: switch (ferias) {
            Vencida() => 'Vencidas',
            PrazoEstourando() => 'Tire já',
            Disponivel(:final limite) => 'Até ${formatarDiaMes(limite)}',
            EmAquisicao(:final dias) => 'Em $dias dias',
            Gozada() || null => 'Em dia',
          },
          detalhe: switch (ferias) {
            Vencida() => 'Pagas em dobro',
            PrazoEstourando() => 'Prazo acabando',
            Disponivel() => 'Prazo para começar',
            EmAquisicao() => 'Para ter direito',
            Gozada() || null => null,
          },
          cor: Marca.azul,
        ),
        IndicadorResumo(
          icone: Icons.savings_outlined,
          rotulo: 'Banco de horas',
          valor: bancoAtivo ? formatarSaldo(ponto.banco(agora).saldo) : 'Não usa',
          detalhe: bancoAtivo ? null : 'Extras pagas',
          cor: Marca.verdeAgua,
          aoTocar: bancoAtivo ? null : () => context.push(Rotas.ajustesSecao(.contrato)),
        ),
      ],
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
        cor: Marca.verdeAgua,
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
      cor: Marca.verdeAgua,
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
    final proximos = feriados.where((f) => !f.data.isBefore(hoje)).take(6).toList();
    final tema = Theme.of(context);
    final proximo = proximos.firstOrNull;
    return CartaoSecao(
      titulo: 'Próximos feriados',
      icone: Icons.celebration_outlined,
      cor: Marca.areia,
      acao: TextButton(
        onPressed: () => context.push(Rotas.ajustesSecao(.feriados)),
        child: const Text('Locais'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // A contagem de dias já está no resumo do topo; aqui só o aviso de hoje e amanhã.
          if (proximo != null && hoje.diasAte(proximo.data) <= 1) ...[
            Text(
              hoje.diasAte(proximo.data) == 0
                  ? 'Hoje é feriado: ${proximo.nome}!'
                  : 'Amanhã é feriado: ${proximo.nome}',
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: Espaco.p),
          ],
          for (final f in proximos)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: CircleAvatar(
                // Feriado colado no fim de semana ganha a cor de destaque.
                backgroundColor: (f.pertoDoFimDeSemana ? Marca.terracota : Marca.areia).withValues(alpha: 0.18),
                child: Text(
                  '${f.data.day}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: f.pertoDoFimDeSemana ? Marca.terracotaForte : const Color(0xFF9A6511),
                  ),
                ),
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
      cor: Marca.azul,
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
        cor: Marca.lavanda,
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
