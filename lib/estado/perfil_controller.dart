import 'package:flutter/foundation.dart';

import 'package:expediente/dados/repositorios.dart';
import 'package:expediente/dominio/perfil.dart';

/// Guarda o perfil (contrato, escala, endereços, preferências) e avisa quem depende dele.
final class PerfilController extends ChangeNotifier {
  PerfilController(this._repositorio, this._perfil);

  final RepositorioPerfil _repositorio;
  Perfil _perfil;

  Perfil get perfil => _perfil;

  /// Troca o perfil e grava. Só notifica se algo mudou de fato.
  Future<void> salvar(Perfil novo) async {
    if (novo == _perfil) return;
    _perfil = novo;
    notifyListeners();
    await _repositorio.salvar(novo);
  }

  /// Atalho: `perfil.atualizar((p) => p.copyWith(tema: .escuro))`.
  Future<void> atualizar(Perfil Function(Perfil atual) mudanca) => salvar(mudanca(_perfil));

  /// Volta ao estado de primeiro uso (usado em "Apagar todos os dados").
  Future<void> recomecar(DateTime hoje) async {
    _perfil = Perfil.inicial(hoje);
    notifyListeners();
    await _repositorio.apagar();
  }
}
