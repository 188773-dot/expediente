import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import 'package:expediente/core/tema.dart';
import 'package:expediente/servicos/analisador_facial.dart';

/// Câmera frontal num círculo. Cada quadro vai para o [AnalisadorFacial] e é descartado; só a
/// leitura (números) sai daqui, por [aoLer]. Nenhuma imagem é salva ou enviada.
class VisorCamera extends StatefulWidget {
  const VisorCamera({super.key, required this.aoLer, this.ativo = true});

  final void Function(LeituraRosto leitura) aoLer;

  /// `false` pausa a análise (ex.: depois de registrar).
  final bool ativo;

  @override
  State<VisorCamera> createState() => _VisorCameraState();
}

class _VisorCameraState extends State<VisorCamera> with WidgetsBindingObserver {
  CameraController? _camera;
  final _analisador = AnalisadorFacial();
  String? _erro;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_abrir());
  }

  Future<void> _abrir() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return _falhar('Este aparelho não tem câmera.');
      final frontal = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final camera = CameraController(
        frontal,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: AnalisadorFacial.formatoDaCamera,
      );
      await camera.initialize();
      if (!mounted) {
        await camera.dispose();
        return;
      }
      await camera.startImageStream((imagem) async {
        if (!widget.ativo) return;
        final leitura = await _analisador.analisar(imagem, frontal, camera.value.deviceOrientation);
        if (leitura != null && mounted && widget.ativo) widget.aoLer(leitura);
      });
      setState(() => _camera = camera);
    } on CameraException catch (e) {
      _falhar(switch (e.code) {
        'CameraAccessDenied' || 'CameraAccessDeniedWithoutPrompt' || 'CameraAccessRestricted' =>
          'Sem permissão para usar a câmera. Libere nas configurações do aparelho.',
        _ => 'Não foi possível abrir a câmera (${e.code}).',
      });
    }
  }

  void _falhar(String mensagem) {
    if (mounted) setState(() => _erro = mensagem);
  }

  Future<void> _fechar() async {
    final camera = _camera;
    _camera = null;
    if (camera == null) return;
    if (camera.value.isStreamingImages) await camera.stopImageStream();
    await camera.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    // A câmera é liberada em segundo plano (exigência do Android/iOS) e reaberta na volta.
    if (estado == AppLifecycleState.inactive || estado == AppLifecycleState.paused) {
      unawaited(_fechar().then((_) => mounted ? setState(() {}) : null));
    } else if (estado == AppLifecycleState.resumed && _camera == null && _erro == null) {
      unawaited(_abrir());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_fechar());
    unawaited(_analisador.fechar());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final camera = _camera;
    final Widget conteudo;
    if (_erro case final erro?) {
      conteudo = Padding(
        padding: const EdgeInsets.all(Espaco.g),
        child: Text(erro, textAlign: TextAlign.center),
      );
    } else if (camera == null || !camera.value.isInitialized) {
      conteudo = const CircularProgressIndicator();
    } else {
      // A prévia vem na proporção do sensor (deitada); invertemos para retrato e recortamos.
      conteudo = FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: camera.value.previewSize?.height ?? 480,
          height: camera.value.previewSize?.width ?? 640,
          child: CameraPreview(camera),
        ),
      );
    }
    return AspectRatio(
      aspectRatio: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: cores.primary, width: 4)),
        child: ClipOval(child: ColoredBox(color: cores.surfaceContainerHighest, child: Center(child: conteudo))),
      ),
    );
  }
}
