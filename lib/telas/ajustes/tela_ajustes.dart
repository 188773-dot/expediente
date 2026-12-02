import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:expediente/core/dependencias.dart';
import 'package:expediente/core/rotas.dart';
import 'package:expediente/core/tema.dart';
import 'package:expediente/dominio/perfil.dart';
import 'package:expediente/estado/perfil_controller.dart';
import 'package:expediente/estado/ponto_controller.dart';
import 'package:expediente/estado/relogio.dart';
import 'package:expediente/estado/rosto_controller.dart';
import 'package:expediente/telas/ajustes/telas_secoes_ajustes.dart';
import 'package:expediente/widgets/comuns.dart';
import 'package:expediente/widgets/visuais.dart';

class TelaAjustes extends StatelessWidget {
  const TelaAjustes({super.key});

  Future<void> _apagarTudo(BuildContext context) async {
    final ok = await confirmar(
      context,
      titulo: 'Apagar todos os dados?',
      texto:
          'Batidas, ajustes, perfil e biometria serão apagados deste celular. Não dá para desfazer. '
          'Se quiser guardar, faça um backup antes.',
      confirmar: 'Apagar tudo',
      perigoso: true,
    );
    if (!ok || !context.mounted) return;
    final ponto = context.read<PontoController>();
    final perfil = context.read<PerfilController>();
    final rosto = context.read<RostoController>();
    final dependencias = context.read<Dependencias>();
    final agora = context.read<Relogio>().agora();
    await ponto.substituirTudo(const []);
    await rosto.apagar();
    await dependencias.notificacoes.cancelarTodas();
    await perfil.recomecar(agora); // as rotas levam de volta às boas-vindas
  }

  @override
  Widget build(BuildContext context) {
    final perfil = context.watch<PerfilController>().perfil;
    final rosto = context.watch<RostoController>();

    Widget item(SecaoAjustes secao, String subtitulo) => ListTile(
      leading: Icon(secao.icone),
      title: Text(secao.titulo),
      subtitle: Text(subtitulo, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push(Rotas.ajustesSecao(secao)),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: LarguraDeLeitura(
        child: ListView(
          padding: const EdgeInsets.only(bottom: Espaco.g),
          children: [
            item(.contrato, 'Salário, admissão, extras, banco de horas, férias tiradas'),
            item(
              .jornada,
              '${perfil.jornada.escala.rotulo} · ${perfil.jornada.minutosPorDia ~/ 60}h${(perfil.jornada.minutosPorDia % 60).toString().padLeft(2, '0')} por dia',
            ),
            item(.enderecos, perfil.casa == null ? 'Não informados' : 'Casa e trabalho · ${perfil.transporte.rotulo}'),
            item(.feriados, '${perfil.feriadosLocais.length} feriados locais'),
            item(.lembretes, 'Entrada, almoço, intervalo, saída, extras, banco'),
            item(.tabelas, 'INSS e IRRF ${perfil.tabelaInss.vigencia}'),
            item(.rosto, rosto.cadastrado ? 'Cadastrado' : 'Não cadastrado'),
            item(.backup, 'Exportar e importar seus dados'),
            item(.demonstracao, 'Dados de exemplo para apresentar o app'),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(Espaco.m, Espaco.p, Espaco.m, Espaco.p),
              child: Text('Tema', style: Theme.of(context).textTheme.titleSmall),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Espaco.m),
              child: SegmentedButton<PreferenciaTema>(
                segments: [
                  for (final t in PreferenciaTema.values)
                    ButtonSegment(
                      value: t,
                      label: Text(t.rotulo),
                      icon: Icon(switch (t) {
                        .sistema => Icons.brightness_auto,
                        .claro => Icons.light_mode,
                        .escuro => Icons.dark_mode,
                      }),
                    ),
                ],
                selected: {perfil.tema},
                onSelectionChanged: (v) =>
                    context.read<PerfilController>().atualizar((p) => p.copyWith(tema: v.single)),
              ),
            ),
            const SizedBox(height: Espaco.m),
            const Divider(),
            const ListTile(
              leading: Icon(Icons.privacy_tip_outlined),
              title: Text('Privacidade'),
              subtitle: Text(
                'Sem login e sem servidor: tudo fica neste celular. A internet é usada só para '
                'feriados, clima, trajeto e busca de endereço, sem dados pessoais.',
              ),
            ),
            ListTile(
              leading: Icon(Icons.delete_forever_outlined, color: Theme.of(context).colorScheme.error),
              title: Text('Apagar todos os dados', style: TextStyle(color: Theme.of(context).colorScheme.error)),
              onTap: () => _apagarTudo(context),
            ),
            const AboutListTile(
              icon: Icon(Icons.info_outline),
              applicationName: 'Expediente',
              applicationVersion: '1.0.0',
              applicationLegalese:
                  'Trabalho final de Desenvolvimento Mobile III (ADS/UPF). '
                  'Cálculos estimados; não substitui o RH nem orientação jurídica.',
            ),
          ],
        ),
      ),
    );
  }
}
