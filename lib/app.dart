import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:expediente/core/dependencias.dart';
import 'package:expediente/core/rotas.dart';
import 'package:expediente/core/tema.dart';
import 'package:expediente/dominio/lembretes.dart';
import 'package:expediente/estado/contexto_dia_controller.dart';
import 'package:expediente/estado/feriados_controller.dart';
import 'package:expediente/estado/perfil_controller.dart';
import 'package:expediente/estado/ponto_controller.dart';
import 'package:expediente/estado/relogio.dart';
import 'package:expediente/estado/rosto_controller.dart';

/// Raiz do app: entrega os controladores às telas (Provider), aplica tema e idioma e trata os
/// atalhos vindos de fora (toque em notificação ou no widget).
class AppExpediente extends StatefulWidget {
  const AppExpediente({
    super.key,
    required this.relogio,
    required this.perfil,
    required this.feriados,
    required this.ponto,
    required this.contexto,
    required this.rosto,
    required this.dependencias,
    this.abrirRegistroAoIniciar = false,
  });

  final Relogio relogio;
  final PerfilController perfil;
  final FeriadosController feriados;
  final PontoController ponto;
  final ContextoDiaController contexto;
  final RostoController rosto;
  final Dependencias dependencias;

  /// Aberto pelo widget ou por um lembrete de ponto: vai direto para "Registrar".
  final bool abrirRegistroAoIniciar;

  @override
  State<AppExpediente> createState() => _AppExpedienteState();
}

class _AppExpedienteState extends State<AppExpediente> with WidgetsBindingObserver {
  late final GoRouter _rotas = criarRotas(widget.perfil);
  final _assinaturas = <StreamSubscription<Object?>>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.perfil.addListener(_perfilMudou);
    _assinaturas
      ..add(widget.dependencias.notificacoes.toques.listen(_tocouLembrete))
      ..add(widget.dependencias.widget.toques.listen((_) => _abrirRegistro()));
    if (widget.abrirRegistroAoIniciar) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _abrirRegistro());
    }
  }

  void _perfilMudou() => widget.feriados.atualizarLocais(widget.perfil.perfil.feriadosLocais);

  void _tocouLembrete(TipoLembrete tipo) {
    if (tipo.abreRegistro) return _abrirRegistro();
    _rotas.go(tipo == TipoLembrete.bancoVencendo ? Rotas.direitos : Rotas.hoje);
  }

  void _abrirRegistro() {
    if (!widget.perfil.perfil.configurado) return;
    if (_rotas.state.matchedLocation == Rotas.registrar) return;
    unawaited(_rotas.push(Rotas.registrar));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado != AppLifecycleState.resumed) return;
    // Na volta do segundo plano: relógio em dia, lembretes e widget recalculados.
    if (widget.relogio case final RelogioDoSistema r) r.acordar();
    unawaited(widget.dependencias.sincronizador.sincronizar());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.perfil.removeListener(_perfilMudou);
    for (final a in _assinaturas) {
      unawaited(a.cancel());
    }
    _rotas.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
        providers: [
          ChangeNotifierProvider<Relogio>.value(value: widget.relogio),
          ChangeNotifierProvider.value(value: widget.perfil),
          ChangeNotifierProvider.value(value: widget.feriados),
          ChangeNotifierProvider.value(value: widget.ponto),
          ChangeNotifierProvider.value(value: widget.contexto),
          ChangeNotifierProvider.value(value: widget.rosto),
          Provider.value(value: widget.dependencias),
        ],
        child: ListenableBuilder(
          listenable: widget.perfil,
          builder: (context, _) => MaterialApp.router(
            title: 'Expediente',
            debugShowCheckedModeBanner: false,
            theme: temaClaro,
            darkTheme: temaEscuro,
            themeMode: modoDoTema(widget.perfil.perfil.tema),
            locale: const Locale('pt', 'BR'),
            supportedLocales: const [Locale('pt', 'BR')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            routerConfig: _rotas,
          ),
        ),
      );
}
