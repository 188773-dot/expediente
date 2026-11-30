import 'package:flutter/material.dart';

import 'package:expediente/core/tema.dart';

/// Termo de consentimento para o dado biométrico (LGPD, art. 11: dado sensível exige
/// consentimento específico e destacado).
class TermoBiometria extends StatelessWidget {
  const TermoBiometria({super.key, required this.aceito, required this.aoMudar});

  final bool aceito;
  final ValueChanged<bool> aoMudar;

  static const itens = [
    'O rosto é usado só para confirmar que é você quem registra o ponto.',
    'A verificação acontece neste aparelho. Nenhuma foto é salva nem enviada para a internet.',
    'O app guarda apenas medidas numéricas do rosto, cifradas pelo sistema (Keystore/Keychain).',
    'Os dados do rosto não entram no backup.',
    'Você pode apagar a biometria quando quiser em Ajustes > Rosto. O ponto continua funcionando, '
        'registrado como "sem verificação".',
  ];

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Uso do seu rosto (LGPD)', style: tema.textTheme.titleMedium),
        const SizedBox(height: Espaco.p),
        for (final item in itens)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.check, size: 18, color: tema.colorScheme.primary),
                const SizedBox(width: Espaco.p),
                Expanded(child: Text(item)),
              ],
            ),
          ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: aceito,
          onChanged: (v) => aoMudar(v ?? false),
          title: const Text('Li e concordo com o uso do meu rosto para verificar o ponto'),
          controlAffinity: ListTileControlAffinity.leading,
        ),
      ],
    );
  }
}
