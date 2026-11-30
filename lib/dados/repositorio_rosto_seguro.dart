import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:expediente/dados/repositorios.dart';
import 'package:expediente/dominio/rosto.dart';

/// Guarda o modelo do rosto no Keystore (Android) / Keychain (iOS), cifrado pelo sistema.
final class RepositorioRostoSeguro implements RepositorioRosto {
  RepositorioRostoSeguro([this._armazenamento = const FlutterSecureStorage()]);

  static const _chave = 'expediente.rosto.v1';
  final FlutterSecureStorage _armazenamento;

  @override
  Future<ModeloRosto?> carregar() async {
    final texto = await _armazenamento.read(key: _chave);
    if (texto == null) return null;
    return switch (jsonDecode(texto)) {
      final Map<String, Object?> json => ModeloRosto.fromJson(json),
      _ => null,
    };
  }

  @override
  Future<void> salvar(ModeloRosto modelo) => _armazenamento.write(key: _chave, value: jsonEncode(modelo.toJson()));

  @override
  Future<void> apagar() => _armazenamento.delete(key: _chave);
}
