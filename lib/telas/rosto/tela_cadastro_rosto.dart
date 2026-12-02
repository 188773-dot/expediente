import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:expediente/core/dependencias.dart';
import 'package:expediente/core/tema.dart';
import 'package:expediente/estado/perfil_controller.dart';
import 'package:expediente/estado/relogio.dart';
import 'package:expediente/estado/rosto_controller.dart';
import 'package:expediente/servicos/analisador_facial.dart';
import 'package:expediente/telas/rosto/visor_camera.dart';
import 'package:expediente/widgets/comuns.dart';
import 'package:expediente/widgets/visuais.dart';
import 'package:expediente/widgets/consentimento.dart';

/// Cadastro do rosto: exige o consentimento (LGPD), captura algumas amostras e guarda só a média
/// numérica, cifrada. Devolve `true` ao terminar.
class TelaCadastroRosto extends StatefulWidget {
  const TelaCadastroRosto({super.key});

  @override
  State<TelaCadastroRosto> createState() => _TelaCadastroRostoState();
}

class _TelaCadastroRostoState extends State<TelaCadastroRosto> {
  static const _amostrasNecessarias = 6;
  static const _intervaloEntreAmostras = Duration(milliseconds: 350);

  bool _aceito = false;
  bool _capturando = false;
  final _amostras = <List<double>>[];
  DateTime? _ultimaAmostra;
  String _dica = 'Posicione o rosto no círculo, com boa luz.';

  @override
  void initState() {
    super.initState();
    _aceito = context.read<PerfilController>().perfil.consentimentoBiometriaEm != null;
  }

  Future<void> _aceitar() async {
    await context.read<PerfilController>().atualizar(
      (p) => p.copyWith(consentimentoBiometriaEm: () => context.read<Relogio>().agora()),
    );
    if (mounted) setState(() => _capturando = true);
  }

  void _aoLer(LeituraRosto leitura) {
    if (_amostras.length >= _amostrasNecessarias) return;
    switch (leitura) {
      case RostoInadequado(:final dica):
        setState(() => _dica = dica);
      case RostoLido(:final assinatura, :final olhosAbertos):
        final agora = DateTime.now();
        final cedo = _ultimaAmostra != null && agora.difference(_ultimaAmostra!) < _intervaloEntreAmostras;
        // Olhos abertos nas amostras: o modelo é do rosto "normal".
        if (cedo || (olhosAbertos != null && olhosAbertos < 0.5)) return;
        _ultimaAmostra = agora;
        setState(() {
          _amostras.add(assinatura);
          _dica = _amostras.length < _amostrasNecessarias
              ? 'Ótimo! Mexa a cabeça bem pouco… (${_amostras.length}/$_amostrasNecessarias)'
              : 'Pronto!';
        });
        if (_amostras.length == _amostrasNecessarias) unawaited(_salvar());
    }
  }

  Future<void> _salvar() async {
    final rosto = context.read<RostoController>();
    try {
      await rosto.cadastrar(List.of(_amostras), context.read<Relogio>().agora());
      if (!mounted) return;
      mostrarMensagem(context, 'Rosto cadastrado. Só as medidas numéricas foram guardadas.');
      context.pop(true);
    } on ArgumentError catch (e) {
      setState(() {
        _amostras.clear();
        _dica = 'Não deu certo (${e.message}). Vamos tentar de novo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cameraDisponivel = context.read<Dependencias>().cameraDisponivel;
    return Scaffold(
      appBar: AppBar(title: const Text('Cadastrar rosto')),
      body: LarguraDeLeitura(
        child: ListView(
          padding: const EdgeInsets.all(Espaco.g),
          children: [
            if (!_capturando) ...[
              TermoBiometria(aceito: _aceito, aoMudar: (v) => setState(() => _aceito = v)),
              const SizedBox(height: Espaco.m),
              FilledButton(
                onPressed: _aceito && cameraDisponivel ? _aceitar : null,
                child: const Text('Continuar para a câmera'),
              ),
              if (!cameraDisponivel) const Aviso('Câmera indisponível neste aparelho.'),
            ] else ...[
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 280),
                  child: VisorCamera(aoLer: _aoLer, ativo: _amostras.length < _amostrasNecessarias),
                ),
              ),
              const SizedBox(height: Espaco.m),
              LinearProgressIndicator(value: _amostras.length / _amostrasNecessarias),
              const SizedBox(height: Espaco.m),
              Text(_dica, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleSmall),
            ],
          ],
        ),
      ),
    );
  }
}
