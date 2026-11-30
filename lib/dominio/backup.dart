import 'dart:convert';

import 'package:expediente/dominio/batida.dart';
import 'package:expediente/dominio/perfil.dart';

/// Formato do arquivo de backup: perfil + batidas (com todos os ajustes) em JSON.
/// O modelo do rosto nunca entra no backup (dado biométrico fica só no aparelho).
typedef ConteudoBackup = ({Perfil perfil, List<Batida> batidas});

const _formato = 'expediente-backup';
const _versao = 1;

String gerarBackup({required Perfil perfil, required List<Batida> batidas, required DateTime agora}) =>
    const JsonEncoder.withIndent('  ').convert({
      'formato': _formato,
      'versao': _versao,
      'geradoEm': agora.toIso8601String(),
      'perfil': perfil.toJson(),
      'batidas': [for (final b in batidas) b.toJson()],
    });

/// Lê um backup. Lança [FormatException] se o arquivo não for um backup do Expediente.
ConteudoBackup lerBackup(String texto) {
  final Object? json;
  try {
    json = jsonDecode(texto);
  } on FormatException {
    throw const FormatException('O arquivo não é um JSON válido.');
  }
  if (json case {
    'formato': _formato,
    'versao': final int versao,
    'perfil': final Map<String, Object?> perfil,
    'batidas': final List<Object?> batidas,
  }) {
    if (versao > _versao) throw const FormatException('Backup de uma versão mais nova do app.');
    return (
      perfil: Perfil.fromJson(perfil),
      batidas: [
        for (final b in batidas)
          if (b is Map<String, Object?>) Batida.fromJson(b),
      ],
    );
  }
  throw const FormatException('Este arquivo não é um backup do Expediente.');
}
