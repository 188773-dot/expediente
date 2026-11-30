import 'package:flutter/foundation.dart';

import 'package:expediente/dominio/formatos.dart';

/// Previsão para uma hora cheia, num lugar.
@immutable
final class PrevisaoHora {
  const PrevisaoHora({
    required this.hora,
    required this.temperatura,
    required this.probabilidadeChuva,
    required this.codigoTempo,
  });

  final DateTime hora;
  final double temperatura;

  /// 0 a 100.
  final int probabilidadeChuva;

  /// Código da Organização Meteorológica Mundial (WMO), usado pelo Open-Meteo.
  final int codigoTempo;

  CondicaoTempo get condicao => CondicaoTempo.doCodigo(codigoTempo);

  bool get chuvaProvavel => probabilidadeChuva >= 50 || condicao.molhado;
}

enum CondicaoTempo {
  limpo('Céu limpo', false),
  nublado('Nublado', false),
  neblina('Neblina', false),
  garoa('Garoa', true),
  chuva('Chuva', true),
  pancadas('Pancadas de chuva', true),
  neve('Neve', true),
  tempestade('Tempestade', true);

  const CondicaoTempo(this.rotulo, this.molhado);
  final String rotulo;
  final bool molhado;

  static CondicaoTempo doCodigo(int codigo) => switch (codigo) {
        0 => limpo,
        >= 1 && <= 3 => nublado,
        45 || 48 => neblina,
        >= 51 && <= 57 => garoa,
        >= 61 && <= 67 => chuva,
        >= 71 && <= 77 || 85 || 86 => neve,
        >= 80 && <= 82 => pancadas,
        >= 95 && <= 99 => tempestade,
        _ => nublado,
      };
}

/// Duração e distância de um trajeto.
typedef Trajeto = ({int minutos, double quilometros});

/// "70% de chance de chuva às 18h em casa: leve guarda-chuva" / "Céu limpo, 24°C às 18h em casa".
String fraseDoTempo(PrevisaoHora previsao, {required String onde}) {
  final hora = formatarHorario(previsao.hora);
  final temperatura = '${previsao.temperatura.round()}°C';
  return switch (previsao) {
    PrevisaoHora(:final probabilidadeChuva) when probabilidadeChuva >= 50 =>
      '$probabilidadeChuva% de chance de chuva às $hora $onde: leve guarda-chuva',
    // O código do tempo indica chuva, mas a chance é baixa: avisa pela condição, sem a porcentagem.
    PrevisaoHora(:final condicao) when condicao.molhado =>
      'Previsão de ${condicao.rotulo.toLowerCase()} às $hora $onde, $temperatura: leve guarda-chuva',
    PrevisaoHora(:final probabilidadeChuva) when probabilidadeChuva >= 25 =>
      'Pode chover ($probabilidadeChuva%) às $hora $onde, $temperatura',
    PrevisaoHora(:final condicao) => '${condicao.rotulo}, $temperatura às $hora $onde',
  };
}

/// A previsão mais próxima de [momento] (as previsões são de hora em hora).
PrevisaoHora? previsaoMaisProxima(List<PrevisaoHora> previsoes, DateTime momento) {
  PrevisaoHora? melhor;
  Duration? menor;
  for (final p in previsoes) {
    final distancia = p.hora.difference(momento).abs();
    if (menor == null || distancia < menor) {
      melhor = p;
      menor = distancia;
    }
  }
  return menor != null && menor <= const Duration(hours: 1) ? melhor : null;
}
