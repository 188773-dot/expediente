import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:expediente/core/dependencias.dart';
import 'package:expediente/core/rotas.dart';
import 'package:expediente/core/tema.dart';
import 'package:expediente/dominio/perfil.dart';
import 'package:expediente/estado/perfil_controller.dart';
import 'package:expediente/estado/relogio.dart';
import 'package:expediente/estado/rosto_controller.dart';
import 'package:expediente/telas/ajustes/formularios.dart';
import 'package:expediente/widgets/comuns.dart';
import 'package:expediente/widgets/visuais.dart';
import 'package:expediente/widgets/consentimento.dart';

/// Primeiro uso: contrato → jornada/escala → endereços → consentimento (LGPD) → rosto.
/// Cada passo é gravado ao avançar, então fechar o app no meio não perde o que foi preenchido.
class TelaBoasVindas extends StatefulWidget {
  const TelaBoasVindas({super.key});

  @override
  State<TelaBoasVindas> createState() => _TelaBoasVindasState();
}

class _TelaBoasVindasState extends State<TelaBoasVindas> {
  late Perfil _rascunho = context.read<PerfilController>().perfil;
  var _passo = 0;
  var _aceitouBiometria = false;

  static const _ultimo = 4;

  bool get _passoValido => switch (_passo) {
    0 => _rascunho.contrato.salario > 0,
    _ => true,
  };

  Future<void> _avancar() async {
    final perfil = context.read<PerfilController>();
    if (_passo == 3 && _aceitouBiometria && _rascunho.consentimentoBiometriaEm == null) {
      _rascunho = _rascunho.copyWith(consentimentoBiometriaEm: () => context.read<Relogio>().agora());
    }
    await perfil.salvar(_rascunho);
    if (_passo < _ultimo) {
      setState(() => _passo++);
    } else {
      await _concluir();
    }
  }

  Future<void> _concluir() async {
    final perfil = context.read<PerfilController>();
    final dependencias = context.read<Dependencias>();
    final hoje = context.read<Relogio>().agora();
    // Pede a permissão de notificação no fim, quando o usuário já entende para que serve.
    unawaited(dependencias.notificacoes.pedirPermissao());
    await perfil.atualizar(
      (p) => p.copyWith(
        configurado: true,
        inicioDoControle: () => p.inicioDoControle ?? DateTime(hoje.year, hoje.month, hoje.day),
      ),
    );
    // O redirecionamento das rotas leva para Hoje.
  }

  Future<void> _cadastrarRosto() async {
    await context.read<PerfilController>().salvar(_rascunho);
    if (!mounted) return;
    await context.push<bool>(Rotas.cadastroRosto);
    if (mounted) setState(() => _rascunho = context.read<PerfilController>().perfil);
  }

  @override
  Widget build(BuildContext context) {
    final rostoCadastrado = context.watch<RostoController>().cadastrado;
    void mudar(Perfil p) => setState(() => _rascunho = p);
    StepState estado(int i) => i < _passo ? StepState.complete : StepState.indexed;

    return Scaffold(
      appBar: AppBar(title: const Text('Bem-vindo ao Expediente')),
      body: LarguraDeLeitura(
        child: Stepper(
          currentStep: _passo,
          onStepTapped: (i) => i < _passo ? setState(() => _passo = i) : null,
          onStepContinue: _passoValido ? _avancar : null,
          onStepCancel: _passo == 0 ? null : () => setState(() => _passo--),
          controlsBuilder: (context, detalhes) => Padding(
            padding: const EdgeInsets.only(top: Espaco.m),
            child: Row(
              children: [
                FilledButton(
                  onPressed: detalhes.onStepContinue,
                  child: Text(switch (_passo) {
                    _ultimo => 'Começar a usar',
                    2 when _rascunho.casa == null => 'Pular',
                    _ => 'Continuar',
                  }),
                ),
                const SizedBox(width: Espaco.p),
                if (detalhes.onStepCancel != null)
                  TextButton(onPressed: detalhes.onStepCancel, child: const Text('Voltar')),
              ],
            ),
          ),
          steps: [
            Step(
              title: const Text('Contrato'),
              subtitle: const Text('Salário, admissão e regras de extras'),
              state: estado(0),
              isActive: _passo >= 0,
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Tudo fica só neste celular. Não há login nem servidor.'),
                  const SizedBox(height: Espaco.m),
                  FormContrato(perfil: _rascunho, aoMudar: mudar),
                  if (!_passoValido) const Aviso('Informe o salário para continuar.', icone: Icons.info_outline),
                ],
              ),
            ),
            Step(
              title: const Text('Jornada e escala'),
              state: estado(1),
              isActive: _passo >= 1,
              content: FormJornada(perfil: _rascunho, aoMudar: mudar),
            ),
            Step(
              title: const Text('Endereços'),
              subtitle: const Text('Opcional: clima e trajeto'),
              state: estado(2),
              isActive: _passo >= 2,
              content: FormEnderecos(perfil: _rascunho, aoMudar: mudar),
            ),
            Step(
              title: const Text('Privacidade'),
              subtitle: const Text('Consentimento para usar o rosto'),
              state: estado(3),
              isActive: _passo >= 3,
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TermoBiometria(
                    aceito: _aceitouBiometria || _rascunho.consentimentoBiometriaEm != null,
                    aoMudar: (v) => setState(() {
                      _aceitouBiometria = v;
                      if (!v) _rascunho = _rascunho.copyWith(consentimentoBiometriaEm: () => null);
                    }),
                  ),
                  const Text('Sem o consentimento, o ponto funciona normalmente, registrado como "sem verificação".'),
                ],
              ),
            ),
            Step(
              title: const Text('Seu rosto'),
              state: rostoCadastrado ? StepState.complete : estado(4),
              isActive: _passo >= 4,
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (rostoCadastrado)
                    const Text('Rosto cadastrado. Você já pode registrar o ponto com verificação.')
                  else if (_rascunho.consentimentoBiometriaEm == null)
                    const Text(
                      'Você não deu o consentimento: o rosto não será cadastrado. Dá para mudar depois em Ajustes.',
                    )
                  else ...[
                    const Text('Olhe para a câmera com boa iluminação. Leva uns 5 segundos.'),
                    const SizedBox(height: Espaco.p),
                    OutlinedButton.icon(
                      onPressed: _cadastrarRosto,
                      icon: const Icon(Icons.face),
                      label: const Text('Cadastrar meu rosto'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
