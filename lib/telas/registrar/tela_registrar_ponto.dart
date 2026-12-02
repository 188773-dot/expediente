import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:expediente/core/dependencias.dart';
import 'package:expediente/core/rotas.dart';
import 'package:expediente/core/tema.dart';
import 'package:expediente/dominio/batida.dart';
import 'package:expediente/dominio/formatos.dart';
import 'package:expediente/dominio/verificacao_facial.dart';
import 'package:expediente/estado/ponto_controller.dart';
import 'package:expediente/estado/relogio.dart';
import 'package:expediente/estado/rosto_controller.dart';
import 'package:expediente/servicos/analisador_facial.dart';
import 'package:expediente/telas/hoje/tela_hoje.dart';
import 'package:expediente/telas/rosto/visor_camera.dart';
import 'package:expediente/widgets/visuais.dart';

/// Registrar ponto: confere o rosto (no aparelho) e grava a batida. O tipo (entrada, intervalo,
/// retorno, saída) é deduzido. Após 3 falhas, permite registrar "sem verificação".
class TelaRegistrarPonto extends StatefulWidget {
  const TelaRegistrarPonto({super.key});

  @override
  State<TelaRegistrarPonto> createState() => _TelaRegistrarPontoState();
}

class _TelaRegistrarPontoState extends State<TelaRegistrarPonto> {
  VerificacaoFacial? _verificacao;
  String _dica = 'Posicione o rosto no círculo.';
  BatidaRegistrada? _registrada;
  bool _gravando = false;

  void _aoLer(LeituraRosto leitura) {
    final verificacao = _verificacao;
    if (verificacao == null || verificacao.terminou || _gravando) return;
    switch (leitura) {
      case RostoInadequado(:final dica):
        setState(() => _dica = dica);
      case RostoLido(:final assinatura, :final olhosAbertos):
        final etapa = verificacao.observar(assinatura, olhosAbertos);
        setState(
          () => _dica = switch (etapa) {
            .conferindo => 'Conferindo… (tentativa ${verificacao.falhas + 1} de ${verificacao.maximoDeFalhas})',
            // Feche por um instante: em aparelhos lentos, uma piscada rápida pode cair entre dois quadros.
            .pisque => 'Agora feche os olhos por um instante e abra de novo.',
            .confirmado => 'Rosto confirmado!',
            .esgotado => 'Não consegui confirmar o rosto.',
          },
        );
        if (etapa == EtapaVerificacao.confirmado) unawaited(_registrar(OrigemBatida.rostoVerificado));
    }
  }

  Future<void> _registrar(OrigemBatida origem) async {
    if (_gravando || _registrada != null) return;
    setState(() => _gravando = true);
    final ponto = context.read<PontoController>();
    final agora = context.read<Relogio>().agora();
    try {
      final registrada = await ponto.registrar(origem: origem, agora: agora);
      unawaited(HapticFeedback.mediumImpact());
      if (!mounted) return;
      setState(() => _registrada = registrada);
      // Volta sozinho depois de mostrar a confirmação.
      Timer(const Duration(seconds: 3), () {
        if (mounted && context.canPop()) context.pop();
      });
    } on BatidaRepetida catch (e) {
      if (!mounted) return;
      setState(() {
        _gravando = false;
        _dica = 'Você já registrou às ${formatarHorario(e.ultima.momento)}. Aguarde 1 minuto para registrar de novo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final ponto = context.watch<PontoController>();
    final agora = context.read<Relogio>().agora();
    final cameraDisponivel = context.read<Dependencias>().cameraDisponivel;
    // Se o rosto for cadastrado a partir desta tela, a verificação passa a valer na volta.
    if (context.watch<RostoController>().modelo case final modelo? when _verificacao?.modelo != modelo) {
      _verificacao = VerificacaoFacial(modelo);
    }
    final verificacao = _verificacao;
    final tipo = ponto.proximaBatidaAgora(agora);

    if (_registrada case (:final batida, tipo: final tipoRegistrado)) {
      return Scaffold(
        appBar: AppBar(),
        body: LarguraDeLeitura(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.check_circle, size: 96, color: tema.colorScheme.positivo),
                const SizedBox(height: Espaco.m),
                Text(
                  '${tipoRegistrado.rotulo} registrada às ${formatarHorario(batida.momento)}',
                  style: tema.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: Espaco.p),
                Text(batida.origem.rotulo, style: tema.textTheme.bodyMedium),
                const SizedBox(height: Espaco.g),
                FilledButton(onPressed: () => context.pop(), child: const Text('Concluir')),
              ],
            ),
          ),
        ),
      );
    }

    final semVerificacaoLiberado =
        verificacao == null || !cameraDisponivel || verificacao.etapa == EtapaVerificacao.esgotado;

    return Scaffold(
      appBar: AppBar(title: Text(tipo.verbo)),
      body: LarguraDeLeitura(
        child: ListView(
          padding: const EdgeInsets.all(Espaco.g),
          children: [
            ListenableBuilder(
              listenable: context.read<Relogio>(),
              builder: (context, _) => Text(
                formatarRelogio(context.read<Relogio>().agora()),
                style: tema.textTheme.displaySmall?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                textAlign: TextAlign.center,
              ),
            ),
            Text('Será registrada: ${tipo.rotulo}', textAlign: TextAlign.center, style: tema.textTheme.titleMedium),
            const SizedBox(height: Espaco.g),
            if (verificacao != null && cameraDisponivel && verificacao.etapa != EtapaVerificacao.esgotado) ...[
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 280),
                  child: VisorCamera(aoLer: _aoLer, ativo: !_gravando),
                ),
              ),
              const SizedBox(height: Espaco.m),
              Text(_dica, textAlign: TextAlign.center, style: tema.textTheme.titleSmall),
            ] else if (verificacao == null)
              _SemRostoCadastrado()
            else if (verificacao.etapa == EtapaVerificacao.esgotado)
              Text(
                'Não foi possível confirmar o rosto em ${verificacao.maximoDeFalhas} tentativas. '
                'Você pode registrar mesmo assim; a batida fica marcada como "sem verificação".',
                textAlign: TextAlign.center,
              )
            else
              const Text('Câmera indisponível. Registre sem verificação.', textAlign: TextAlign.center),
            const SizedBox(height: Espaco.g),
            if (semVerificacaoLiberado)
              FilledButton.icon(
                onPressed: _gravando ? null : () => _registrar(OrigemBatida.semVerificacao),
                icon: const Icon(Icons.touch_app_outlined),
                label: Text('${tipo.verbo} sem verificação'),
              ),
            const SizedBox(height: Espaco.m),
            const Text(
              'A imagem da câmera é analisada no aparelho e descartada. Nada é salvo nem enviado.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _SemRostoCadastrado extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Icon(Icons.face_retouching_off, size: 64),
      const SizedBox(height: Espaco.p),
      const Text('Nenhum rosto cadastrado. O ponto será registrado sem verificação.', textAlign: TextAlign.center),
      TextButton(onPressed: () => context.push(Rotas.cadastroRosto), child: const Text('Cadastrar meu rosto')),
    ],
  );
}
