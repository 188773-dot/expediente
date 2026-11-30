import 'package:flutter/foundation.dart';

import 'package:expediente/dados/servicos_publicos.dart';
import 'package:expediente/dominio/feriado.dart';
import 'package:expediente/dominio/perfil.dart';

/// Feriados por ano: nacionais (BrasilAPI, com cálculo local de reserva) + locais do usuário.
///
/// [doAno] responde na hora (com o calendário calculado) e, em segundo plano, busca a lista
/// oficial; quando ela chega, notifica.
final class FeriadosController extends ChangeNotifier {
  FeriadosController(this._servico, {this._locais = const []});

  final ServicoFeriados _servico;
  List<FeriadoLocal> _locais;
  final _nacionais = <int, List<Feriado>>{};
  final _buscando = <int>{};

  /// Feriados (nacionais + locais) do [ano], em ordem de data.
  List<Feriado> doAno(int ano) {
    final nacionais = _nacionais[ano];
    if (nacionais == null) _buscar(ano);
    return combinarFeriados(ano, nacionais ?? feriadosNacionaisCalculados(ano), _locais);
  }

  /// Datas de feriado dos [anos] (para o calendário de trabalho).
  Set<DateTime> datas(Iterable<int> anos) => {
        for (final ano in anos)
          for (final f in doAno(ano)) f.data,
      };

  void atualizarLocais(List<FeriadoLocal> locais) {
    if (listEquals(locais, _locais)) return;
    _locais = locais;
    notifyListeners();
  }

  /// Busca do serviço (que tem cache e cai no cálculo local se estiver sem internet).
  Future<void> carregar(int ano) => _buscar(ano);

  Future<void> _buscar(int ano) async {
    if (_buscando.contains(ano) || _nacionais.containsKey(ano)) return;
    _buscando.add(ano);
    try {
      final lista = await _servico.nacionais(ano);
      _nacionais[ano] = lista;
      // Notifica fora do build atual: doAno pode ter sido chamado durante um build.
      notifyListeners();
    } finally {
      _buscando.remove(ano);
    }
  }
}
