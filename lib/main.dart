import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expediente/app.dart';
import 'package:expediente/core/dependencias.dart';
import 'package:expediente/dados/cliente_http.dart';
import 'package:expediente/dados/repositorio_batidas_sqlite.dart';
import 'package:expediente/dados/repositorio_rosto_seguro.dart';
import 'package:expediente/dados/repositorios.dart';
import 'package:expediente/dados/servicos_publicos.dart';
import 'package:expediente/dominio/perfil.dart';
import 'package:expediente/dominio/rosto.dart';
import 'package:expediente/estado/contexto_dia_controller.dart';
import 'package:expediente/estado/feriados_controller.dart';
import 'package:expediente/estado/perfil_controller.dart';
import 'package:expediente/estado/ponto_controller.dart';
import 'package:expediente/estado/relogio.dart';
import 'package:expediente/estado/rosto_controller.dart';
import 'package:expediente/estado/sincronizador.dart';
import 'package:expediente/servicos/notificacoes.dart';
import 'package:expediente/servicos/widget_tela_inicial.dart';

/// Carrega tudo o que a primeira tela precisa (perfil, batidas, rosto) antes do `runApp`, para
/// o app já abrir com os dados, sem tela de "carregando".
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Erros não tratados vão para o log em vez de derrubar o app em produção.
  FlutterError.onError = (detalhes) {
    FlutterError.presentError(detalhes);
    if (kReleaseMode) debugPrint('Erro: ${detalhes.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (erro, pilha) {
    debugPrint('Erro assíncrono não tratado: $erro\n$pilha');
    return true;
  };

  final relogio = RelogioDoSistema();
  final prefs = await SharedPreferences.getInstance();
  final repositorioPerfil = RepositorioPerfilPreferencias(prefs);
  final repositorioBatidas = await RepositorioBatidasSqlite.abrir();
  final repositorioRosto = RepositorioRostoSeguro();

  final (perfilSalvo, batidas, modeloRosto) = await (
    repositorioPerfil.carregar(),
    repositorioBatidas.todas(),
    _carregarRosto(repositorioRosto),
  ).wait;

  final http = ClienteHttp();
  final perfil = PerfilController(repositorioPerfil, perfilSalvo ?? Perfil.inicial(relogio.agora()));
  final feriados = FeriadosController(ServicoFeriados(http), locais: perfil.perfil.feriadosLocais);
  final ponto = PontoController(
    repositorio: repositorioBatidas,
    perfil: perfil,
    feriados: feriados,
    batidas: batidas,
  );

  final notificacoes = NotificacoesLocais();
  try {
    await notificacoes.iniciar();
  } on Object catch (e) {
    debugPrint('Notificações indisponíveis: $e');
  }
  final widget = WidgetTelaInicialNativo();
  await widget.iniciar();

  final sincronizador = Sincronizador(
    ponto: ponto,
    perfil: perfil,
    relogio: relogio,
    notificacoes: notificacoes,
    widget: widget,
  );

  final lembreteQueAbriu = await notificacoes.abertoPorLembrete();
  final abrirRegistro = await widget.abertoPeloWidget() || (lembreteQueAbriu?.abreRegistro ?? false);

  runApp(AppExpediente(
    relogio: relogio,
    perfil: perfil,
    feriados: feriados,
    ponto: ponto,
    contexto: ContextoDiaController(clima: ServicoClima(http), servicoTrajeto: ServicoTrajeto(http)),
    rosto: RostoController(repositorioRosto, modeloRosto),
    dependencias: Dependencias(
      http: http,
      enderecos: ServicoEnderecos(http),
      notificacoes: notificacoes,
      widget: widget,
      sincronizador: sincronizador,
    ),
    abrirRegistroAoIniciar: abrirRegistro,
  ));

  unawaited(sincronizador.sincronizar());
}

/// Um modelo corrompido (ou o Keystore limpo após reinstalar) não pode impedir o app de abrir.
Future<ModeloRosto?> _carregarRosto(RepositorioRosto repositorio) async {
  try {
    return await repositorio.carregar();
  } on Object catch (e) {
    debugPrint('Modelo do rosto ilegível, ignorado: $e');
    return null;
  }
}
