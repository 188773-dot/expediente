import 'package:flutter/foundation.dart';

import 'package:expediente/dados/repositorios.dart';
import 'package:expediente/dominio/rosto.dart';

/// O modelo do rosto cadastrado. Só números (uma "assinatura" geométrica), nunca imagens.
final class RostoController extends ChangeNotifier {
  RostoController(this._repositorio, this._modelo);

  final RepositorioRosto _repositorio;
  ModeloRosto? _modelo;

  ModeloRosto? get modelo => _modelo;

  bool get cadastrado => _modelo != null;

  Future<void> cadastrar(List<List<double>> amostras, DateTime agora) async {
    final modelo = ModeloRosto.dasAmostras(amostras, agora);
    await _repositorio.salvar(modelo);
    _modelo = modelo;
    notifyListeners();
  }

  /// "Apagar minha biometria": remove o modelo do armazenamento seguro.
  Future<void> apagar() async {
    await _repositorio.apagar();
    _modelo = null;
    notifyListeners();
  }
}
