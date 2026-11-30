import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Um ponto do rosto na imagem (em pixels).
typedef Ponto = ({double x, double y});

/// O "molde" do rosto do usuário: só números (proporções entre pontos do rosto), nunca uma imagem.
///
/// Como funciona (verificação simplificada, adequada a um app pessoal, não a uso bancário):
/// 1. o ML Kit encontra os contornos do rosto (oval, olhos, sobrancelhas, nariz, boca);
/// 2. os pontos são alinhados (olhos na horizontal) e escalados pela distância entre os olhos,
///    para que a distância até a câmera e a inclinação da cabeça não importem;
/// 3. a [assinatura] é a média dessas medidas em várias amostras do cadastro;
/// 4. na verificação, a distância média até a assinatura precisa ficar abaixo do [limiar], que é
///    calibrado pela variação entre as próprias amostras do cadastro.
@immutable
final class ModeloRosto {
  const ModeloRosto({required this.assinatura, required this.limiar, required this.amostras, required this.cadastradoEm});

  /// Cria o modelo a partir de várias assinaturas da mesma pessoa.
  factory ModeloRosto.dasAmostras(List<List<double>> assinaturas, DateTime agora) {
    if (assinaturas.length < 3) throw ArgumentError('São necessárias ao menos 3 amostras.');
    final n = assinaturas.first.length;
    if (assinaturas.any((a) => a.length != n)) throw ArgumentError('Amostras com tamanhos diferentes.');
    final media = [
      for (var i = 0; i < n; i++) assinaturas.fold(0.0, (s, a) => s + a[i]) / assinaturas.length,
    ];
    final dispersao = assinaturas.map((a) => distanciaEntre(a, media)).reduce(math.max);
    return ModeloRosto(
      assinatura: media,
      limiar: (dispersao * 3).clamp(limiarMinimo, limiarMaximo),
      amostras: assinaturas.length,
      cadastradoEm: agora,
    );
  }

  static const limiarMinimo = 0.035;
  static const limiarMaximo = 0.12;

  final List<double> assinatura;
  final double limiar;
  final int amostras;
  final DateTime cadastradoEm;

  double distancia(List<double> outra) => distanciaEntre(assinatura, outra);

  bool confere(List<double> outra) => outra.length == assinatura.length && distancia(outra) <= limiar;

  Map<String, Object?> toJson() => {
        'assinatura': assinatura,
        'limiar': limiar,
        'amostras': amostras,
        'cadastradoEm': cadastradoEm.toIso8601String(),
      };

  factory ModeloRosto.fromJson(Map<String, Object?> json) {
    if (json
        case {
          'assinatura': final List<Object?> assinatura,
          'limiar': final num limiar,
          'amostras': final int amostras,
          'cadastradoEm': final String cadastradoEm,
        }) {
      return ModeloRosto(
        assinatura: [for (final v in assinatura) if (v is num) v.toDouble()],
        limiar: limiar.toDouble(),
        amostras: amostras,
        cadastradoEm: DateTime.parse(cadastradoEm),
      );
    }
    throw FormatException('Modelo de rosto inválido: $json');
  }
}

/// Distância média por coordenada (raiz do erro quadrático médio) entre duas assinaturas.
double distanciaEntre(List<double> a, List<double> b) {
  if (a.length != b.length || a.isEmpty) return double.infinity;
  var soma = 0.0;
  for (var i = 0; i < a.length; i++) {
    final d = a[i] - b[i];
    soma += d * d;
  }
  return math.sqrt(soma / a.length);
}

/// Transforma os pontos do rosto numa assinatura invariante a posição, escala e rotação no plano.
///
/// [olhoEsquerdo] e [olhoDireito] são os centros dos olhos; [pontos] são os demais pontos, sempre na
/// mesma ordem (a ordem dos contornos do ML Kit). Devolve `null` se os olhos estiverem colados.
List<double>? assinaturaDosPontos({required Ponto olhoEsquerdo, required Ponto olhoDireito, required List<Ponto> pontos}) {
  final cx = (olhoEsquerdo.x + olhoDireito.x) / 2;
  final cy = (olhoEsquerdo.y + olhoDireito.y) / 2;
  final dx = olhoDireito.x - olhoEsquerdo.x;
  final dy = olhoDireito.y - olhoEsquerdo.y;
  final distanciaOlhos = math.sqrt(dx * dx + dy * dy);
  if (distanciaOlhos < 1) return null;
  final angulo = math.atan2(dy, dx);
  final cosseno = math.cos(-angulo);
  final seno = math.sin(-angulo);
  return [
    for (final p in pontos) ...[
      ((p.x - cx) * cosseno - (p.y - cy) * seno) / distanciaOlhos,
      ((p.x - cx) * seno + (p.y - cy) * cosseno) / distanciaOlhos,
    ],
  ];
}

/// Centro de um conjunto de pontos (usado para achar o centro de cada olho no contorno).
Ponto centroDe(List<Ponto> pontos) {
  final x = pontos.fold(0.0, (s, p) => s + p.x) / pontos.length;
  final y = pontos.fold(0.0, (s, p) => s + p.y) / pontos.length;
  return (x: x, y: y);
}

/// Prova de vida simples: os olhos precisam fechar e abrir de novo (uma piscada) durante a captura.
/// Uma foto parada não pisca.
class DetectorDePiscada {
  static const _aberto = 0.6;
  static const _fechado = 0.25;

  bool _viuAberto = false;
  bool _viuFechado = false;
  bool _piscou = false;

  bool get piscou => _piscou;

  /// Recebe a probabilidade de os olhos estarem abertos (média dos dois, de 0 a 1).
  void observar(double? olhosAbertos) {
    if (olhosAbertos == null || _piscou) return;
    if (olhosAbertos >= _aberto) {
      if (_viuFechado) _piscou = true;
      _viuAberto = true;
    } else if (olhosAbertos <= _fechado && _viuAberto) {
      _viuFechado = true;
    }
  }

  void reiniciar() {
    _viuAberto = false;
    _viuFechado = false;
    _piscou = false;
  }
}
