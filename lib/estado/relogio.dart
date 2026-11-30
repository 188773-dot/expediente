import 'dart:async';

import 'package:flutter/foundation.dart';

/// A fonte de "agora" do app. As telas nunca chamam `DateTime.now()` direto: assim os testes
/// controlam o tempo com um [RelogioFixo].
///
/// Notifica a cada segundo (para o cronômetro). Quem só precisa de minuto em minuto escuta
/// [minuto], que muda bem menos e evita recálculos à toa.
abstract class Relogio extends ChangeNotifier {
  DateTime agora();

  /// Muda quando vira o minuto.
  ValueListenable<DateTime> get minuto;
}

DateTime _truncarMinuto(DateTime d) => DateTime(d.year, d.month, d.day, d.hour, d.minute);

final class RelogioDoSistema extends Relogio {
  RelogioDoSistema() : _minuto = ValueNotifier(_truncarMinuto(DateTime.now())) {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tique());
  }

  late final Timer _timer;
  final ValueNotifier<DateTime> _minuto;

  @override
  ValueListenable<DateTime> get minuto => _minuto;

  @override
  DateTime agora() => DateTime.now();

  void _tique() {
    _minuto.value = _truncarMinuto(DateTime.now());
    notifyListeners();
  }

  /// Ao voltar do segundo plano, atualiza na hora (o timer pode ter ficado parado).
  void acordar() => _tique();

  @override
  void dispose() {
    _timer.cancel();
    _minuto.dispose();
    super.dispose();
  }
}

/// Relógio parado, para testes. [definir] e [avancar] movem o tempo e avisam os ouvintes.
final class RelogioFixo extends Relogio {
  RelogioFixo(DateTime inicio)
      : _agora = inicio,
        _minuto = ValueNotifier(_truncarMinuto(inicio));

  DateTime _agora;
  final ValueNotifier<DateTime> _minuto;

  @override
  ValueListenable<DateTime> get minuto => _minuto;

  @override
  DateTime agora() => _agora;

  void definir(DateTime momento) {
    _agora = momento;
    _minuto.value = _truncarMinuto(momento);
    notifyListeners();
  }

  void avancar(Duration quanto) => definir(_agora.add(quanto));

  @override
  void dispose() {
    _minuto.dispose();
    super.dispose();
  }
}
