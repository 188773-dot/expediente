import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import 'package:expediente/dominio/rosto.dart';

/// O resultado de analisar um quadro da câmera. Só números: o quadro é descartado em seguida.
sealed class LeituraRosto {
  const LeituraRosto();
}

/// Nenhum rosto ou rosto em posição ruim; [dica] diz o que o usuário deve fazer.
final class RostoInadequado extends LeituraRosto {
  const RostoInadequado(this.dica);
  final String dica;
}

/// Rosto bom para comparar.
final class RostoLido extends LeituraRosto {
  const RostoLido({required this.assinatura, required this.olhosAbertos});

  final List<double> assinatura;

  /// Probabilidade (0–1) de os dois olhos estarem abertos; alimenta o [DetectorDePiscada].
  final double? olhosAbertos;
}

/// Contornos usados na assinatura. Cada um tem um número fixo de pontos no ML Kit, então a
/// assinatura tem sempre o mesmo tamanho.
const _contornos = [
  FaceContourType.face,
  FaceContourType.leftEyebrowTop,
  FaceContourType.rightEyebrowTop,
  FaceContourType.noseBridge,
  FaceContourType.noseBottom,
  FaceContourType.upperLipTop,
  FaceContourType.lowerLipBottom,
];

/// Detecta o rosto no aparelho (ML Kit, sem internet) e transforma os contornos em assinatura.
///
/// Verificação simplificada para fins acadêmicos: confere a geometria do rosto e exige uma
/// piscada (para dificultar o uso de foto). Não tem a robustez de uma biometria bancária.
final class AnalisadorFacial {
  final _detector = FaceDetector(
    options: FaceDetectorOptions(
      enableContours: true,
      enableClassification: true,
      performanceMode: FaceDetectorMode.fast,
      minFaceSize: 0.3,
    ),
  );

  bool _ocupado = false;

  /// Formato de imagem que o ML Kit entende em cada plataforma.
  static ImageFormatGroup get formatoDaCamera => Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888;

  /// Analisa um quadro. Devolve `null` se ainda está ocupado com o anterior (quadro descartado).
  Future<LeituraRosto?> analisar(CameraImage imagem, CameraDescription camera, DeviceOrientation orientacao) async {
    if (_ocupado) return null;
    final entrada = _paraInputImage(imagem, camera, orientacao);
    if (entrada == null) return const RostoInadequado('Formato de câmera não suportado neste aparelho.');
    _ocupado = true;
    try {
      final rostos = await _detector.processImage(entrada);
      return _ler(rostos, imagem);
    } on PlatformException catch (e) {
      return RostoInadequado('Falha ao analisar a imagem (${e.code}).');
    } finally {
      _ocupado = false;
    }
  }

  LeituraRosto _ler(List<Face> rostos, CameraImage imagem) {
    if (rostos.isEmpty) return const RostoInadequado('Posicione o rosto no círculo.');
    if (rostos.length > 1) return const RostoInadequado('Só uma pessoa por vez.');
    final rosto = rostos.single;
    final menorLado = imagem.width < imagem.height ? imagem.width : imagem.height;
    if (rosto.boundingBox.width < menorLado * 0.3) return const RostoInadequado('Aproxime o rosto.');
    // Tolerâncias pensadas para webcam de notebook, que quase nunca fica bem de frente para o rosto.
    if ((rosto.headEulerAngleY ?? 0).abs() > 18) return const RostoInadequado('Olhe de frente para a câmera.');
    if ((rosto.headEulerAngleZ ?? 0).abs() > 15) return const RostoInadequado('Endireite a cabeça.');
    if ((rosto.headEulerAngleX ?? 0).abs() > 22) return const RostoInadequado('Deixe a câmera na altura do rosto.');

    List<Ponto>? pontosDe(FaceContourType tipo) => rosto.contours[tipo]?.points
        .map((p) => (x: p.x.toDouble(), y: p.y.toDouble()))
        .toList();

    final olhoEsquerdo = pontosDe(FaceContourType.leftEye);
    final olhoDireito = pontosDe(FaceContourType.rightEye);
    if (olhoEsquerdo == null || olhoDireito == null || olhoEsquerdo.isEmpty || olhoDireito.isEmpty) {
      return const RostoInadequado('Não consegui ver os olhos. Melhore a iluminação.');
    }
    final pontos = <Ponto>[];
    for (final tipo in _contornos) {
      final p = pontosDe(tipo);
      if (p == null || p.isEmpty) return const RostoInadequado('Rosto parcialmente coberto ou fora do quadro.');
      pontos.addAll(p);
    }
    final assinatura = assinaturaDosPontos(
      olhoEsquerdo: centroDe(olhoEsquerdo),
      olhoDireito: centroDe(olhoDireito),
      pontos: pontos,
    );
    if (assinatura == null) return const RostoInadequado('Posicione o rosto no círculo.');

    final olhos = [rosto.leftEyeOpenProbability, rosto.rightEyeOpenProbability].nonNulls.toList();
    return RostoLido(
      assinatura: assinatura,
      olhosAbertos: olhos.isEmpty ? null : olhos.reduce((a, b) => a < b ? a : b),
    );
  }

  static const _graus = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  /// Converte o quadro da câmera para o ML Kit, compensando a rotação do sensor.
  InputImage? _paraInputImage(CameraImage imagem, CameraDescription camera, DeviceOrientation orientacao) {
    final sensor = camera.sensorOrientation;
    InputImageRotation? rotacao;
    if (Platform.isIOS) {
      rotacao = InputImageRotationValue.fromRawValue(sensor);
    } else if (Platform.isAndroid) {
      final graus = _graus[orientacao] ?? 0;
      final compensacao = camera.lensDirection == CameraLensDirection.front
          ? (sensor + graus) % 360
          : (sensor - graus + 360) % 360;
      rotacao = InputImageRotationValue.fromRawValue(compensacao);
    }
    if (rotacao == null) return null;

    final formato = InputImageFormatValue.fromRawValue(imagem.format.raw as int);
    final valido = switch (formato) {
      InputImageFormat.nv21 => Platform.isAndroid,
      InputImageFormat.bgra8888 => Platform.isIOS,
      _ => false,
    };
    if (formato == null || !valido || imagem.planes.length != 1) return null;
    final plano = imagem.planes.single;
    return InputImage.fromBytes(
      bytes: plano.bytes,
      metadata: InputImageMetadata(
        size: Size(imagem.width.toDouble(), imagem.height.toDouble()),
        rotation: rotacao,
        format: formato,
        bytesPerRow: plano.bytesPerRow,
      ),
    );
  }

  Future<void> fechar() => _detector.close();
}
