import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:expediente/dominio/batida.dart';
import 'package:expediente/dominio/perfil.dart';
import 'package:expediente/dominio/rosto.dart';

/// Onde ficam as batidas. A interface permite trocar o SQLite por uma lista em memória nos testes.
abstract interface class RepositorioBatidas {
  Future<List<Batida>> todas();
  Future<void> inserir(Batida batida);

  /// Acrescenta um ajuste. O registro original continua intacto.
  Future<void> ajustar(String idBatida, AjusteBatida ajuste);

  /// Troca tudo (restauração de backup).
  Future<void> substituirTudo(List<Batida> batidas);
}

abstract interface class RepositorioPerfil {
  Future<Perfil?> carregar();
  Future<void> salvar(Perfil perfil);
  Future<void> apagar();
}

/// O modelo do rosto é dado biométrico (sensível pela LGPD): fica no armazenamento cifrado.
abstract interface class RepositorioRosto {
  Future<ModeloRosto?> carregar();
  Future<void> salvar(ModeloRosto modelo);
  Future<void> apagar();
}

// ---------------------------------------------------------------------------------------------
// Perfil em SharedPreferences (um JSON)
// ---------------------------------------------------------------------------------------------

final class RepositorioPerfilPreferencias implements RepositorioPerfil {
  RepositorioPerfilPreferencias(this._prefs);

  static const chave = 'expediente.perfil.v1';
  final SharedPreferences _prefs;

  @override
  Future<Perfil?> carregar() async {
    final texto = _prefs.getString(chave);
    if (texto == null) return null;
    return switch (jsonDecode(texto)) {
      final Map<String, Object?> json => Perfil.fromJson(json),
      _ => throw const FormatException('Perfil salvo corrompido'),
    };
  }

  @override
  Future<void> salvar(Perfil perfil) async {
    if (!await _prefs.setString(chave, jsonEncode(perfil.toJson()))) {
      throw StateError('Não foi possível gravar o perfil');
    }
  }

  @override
  Future<void> apagar() => _prefs.remove(chave);
}

// ---------------------------------------------------------------------------------------------
// Versões em memória (testes e modo demonstração)
// ---------------------------------------------------------------------------------------------

final class RepositorioBatidasMemoria implements RepositorioBatidas {
  RepositorioBatidasMemoria([List<Batida> iniciais = const []]) : _batidas = [...iniciais];

  List<Batida> _batidas;

  @override
  Future<List<Batida>> todas() async => List.of(_batidas);

  @override
  Future<void> inserir(Batida batida) async => _batidas.add(batida);

  @override
  Future<void> ajustar(String idBatida, AjusteBatida ajuste) async {
    _batidas = [for (final b in _batidas) b.id == idBatida ? b.comAjuste(ajuste) : b];
  }

  @override
  Future<void> substituirTudo(List<Batida> batidas) async => _batidas = List.of(batidas);
}

final class RepositorioPerfilMemoria implements RepositorioPerfil {
  RepositorioPerfilMemoria([this._perfil]);

  Perfil? _perfil;

  @override
  Future<Perfil?> carregar() async => _perfil;

  @override
  Future<void> salvar(Perfil perfil) async => _perfil = perfil;

  @override
  Future<void> apagar() async => _perfil = null;
}

final class RepositorioRostoMemoria implements RepositorioRosto {
  RepositorioRostoMemoria([this._modelo]);

  ModeloRosto? _modelo;

  @override
  Future<ModeloRosto?> carregar() async => _modelo;

  @override
  Future<void> salvar(ModeloRosto modelo) async => _modelo = modelo;

  @override
  Future<void> apagar() async => _modelo = null;
}
