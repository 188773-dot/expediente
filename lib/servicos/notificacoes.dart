import 'dart:async';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_dados;
import 'package:timezone/timezone.dart' as tz;

import 'package:expediente/dominio/lembretes.dart';

/// Agenda os lembretes no sistema. A decisão de *o que* avisar é do domínio
/// ([planejarLembretes]); aqui só se executa a lista.
abstract interface class Notificacoes {
  Future<void> iniciar();

  /// Pede permissão para notificar (Android 13+ e iOS). Devolve se foi concedida.
  Future<bool> pedirPermissao();

  /// Cancela os lembretes anteriores e agenda estes.
  Future<void> agendar(List<Lembrete> lembretes);

  Future<void> cancelarTodas();

  /// Toques do usuário em uma notificação (com o app aberto ou em segundo plano).
  Stream<TipoLembrete> get toques;

  /// Mostra um aviso de teste daqui a [atraso], para conferir (ou demonstrar) as notificações.
  /// Tocar nele abre o registro do ponto, como um lembrete de verdade.
  Future<void> testar({Duration atraso = const Duration(seconds: 10)});

  /// Se o app foi aberto pelo toque em uma notificação, qual foi.
  Future<TipoLembrete?> abertoPorLembrete();
}

final class NotificacoesLocais implements Notificacoes {
  final _plugin = FlutterLocalNotificationsPlugin();
  final _toques = StreamController<TipoLembrete>.broadcast();

  static const _canal = AndroidNotificationDetails(
    'lembretes_ponto',
    'Lembretes de ponto',
    channelDescription: 'Entrada e saída esquecidas, intervalo, jornada fechando e banco de horas',
    importance: Importance.high,
    priority: Priority.high,
    category: AndroidNotificationCategory.reminder,
    color: Color(0xFF2A9D8F), // verde-água da marca
  );
  static const _detalhes = NotificationDetails(android: _canal, iOS: DarwinNotificationDetails());

  /// No Android, cada notificação agendada precisa de um id; reservamos 1 a 100.
  static const _maximo = 100;

  bool _exatas = false;

  @override
  Stream<TipoLembrete> get toques => _toques.stream;

  @override
  Future<void> iniciar() async {
    tz_dados.initializeTimeZones();
    try {
      final fuso = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(fuso.identifier));
    } on Object catch (e) {
      // Sem o fuso do aparelho, usa o de Brasília (o app é para o Brasil).
      debugPrint('Fuso horário não identificado ($e); usando America/Sao_Paulo.');
      tz.setLocalLocation(tz.getLocation('America/Sao_Paulo'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_notificacao'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (resposta) {
        if (_tipo(resposta.payload) case final tipo?) _toques.add(tipo);
      },
    );
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    _exatas = await android?.canScheduleExactNotifications() ?? false;
  }

  @override
  Future<bool> pedirPermissao() async {
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      final ok = await android.requestNotificationsPermission() ?? false;
      // Alarmes exatos: sem eles o Android pode atrasar o lembrete em alguns minutos.
      if (!(await android.canScheduleExactNotifications() ?? false)) await android.requestExactAlarmsPermission();
      _exatas = await android.canScheduleExactNotifications() ?? false;
      return ok;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(alert: true, sound: true, badge: false) ?? false;
  }

  @override
  Future<void> agendar(List<Lembrete> lembretes) async {
    await _plugin.cancelAll();
    var id = 1;
    for (final lembrete in lembretes.take(_maximo)) {
      await _plugin.zonedSchedule(
        id: id++,
        scheduledDate: tz.TZDateTime.from(lembrete.quando, tz.local),
        notificationDetails: _detalhes,
        androidScheduleMode: _exatas ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
        title: lembrete.titulo,
        body: lembrete.texto,
        payload: lembrete.tipo.name,
      );
    }
  }

  @override
  Future<void> testar({Duration atraso = const Duration(seconds: 10)}) async {
    // Um timer basta para o teste: não depende da permissão de alarme exato e não é cancelado
    // quando os lembretes são reagendados. O app pode ir para segundo plano enquanto espera.
    Timer(atraso, () {
      unawaited(_plugin.show(
        id: _maximo + 1,
        title: 'Teste de lembrete',
        body: 'As notificações do Expediente estão funcionando. Toque para registrar o ponto.',
        notificationDetails: _detalhes,
        payload: TipoLembrete.entradaEsquecida.name,
      ));
    });
  }

  @override
  Future<void> cancelarTodas() => _plugin.cancelAll();

  @override
  Future<TipoLembrete?> abertoPorLembrete() async {
    final detalhes = await _plugin.getNotificationAppLaunchDetails();
    if (detalhes == null || !detalhes.didNotificationLaunchApp) return null;
    return _tipo(detalhes.notificationResponse?.payload);
  }

  static TipoLembrete? _tipo(String? payload) => payload == null ? null : TipoLembrete.values.asNameMap()[payload];
}

/// Para testes e plataformas sem notificação: guarda o que seria agendado.
final class NotificacoesEmMemoria implements Notificacoes {
  List<Lembrete> agendados = const [];
  final _toques = StreamController<TipoLembrete>.broadcast();

  @override
  Future<void> iniciar() async {}

  @override
  Future<bool> pedirPermissao() async => true;

  @override
  Future<void> agendar(List<Lembrete> lembretes) async => agendados = List.of(lembretes);

  @override
  Future<void> cancelarTodas() async => agendados = const [];

  @override
  Stream<TipoLembrete> get toques => _toques.stream;

  int testes = 0;

  @override
  Future<void> testar({Duration atraso = const Duration(seconds: 10)}) async => testes++;

  /// Simula o toque em uma notificação.
  void tocar(TipoLembrete tipo) => _toques.add(tipo);

  @override
  Future<TipoLembrete?> abertoPorLembrete() async => null;
}
