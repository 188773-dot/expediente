import 'package:flutter/foundation.dart';

import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/perfil.dart';

enum AbrangenciaFeriado {
  nacional('Nacional'),
  local('Local');

  const AbrangenciaFeriado(this.rotulo);
  final String rotulo;
}

@immutable
final class Feriado {
  const Feriado({required this.data, required this.nome, required this.abrangencia});

  final DateTime data;
  final String nome;
  final AbrangenciaFeriado abrangencia;

  /// Destaque para feriados perto do fim de semana. `null` quando cai no meio da semana.
  String? get destaque => switch (data.weekday) {
        DateTime.monday || DateTime.friday => 'Fim de semana prolongado',
        DateTime.tuesday || DateTime.thursday => 'Pode virar emenda (ponte)',
        DateTime.saturday || DateTime.sunday => 'Cai no fim de semana',
        _ => null,
      };

  bool get pertoDoFimDeSemana => switch (data.weekday) {
        DateTime.monday || DateTime.tuesday || DateTime.thursday || DateTime.friday => true,
        _ => false,
      };

  Map<String, Object?> toJson() => {'data': data.toIso8601String(), 'nome': nome, 'abrangencia': abrangencia.name};

  static Feriado? fromJson(Object? json) => switch (json) {
        {'data': final String data, 'nome': final String nome} => Feriado(
            data: DateTime.parse(data).somenteData,
            nome: nome,
            abrangencia: AbrangenciaFeriado.values.asNameMap()[json['abrangencia']] ?? AbrangenciaFeriado.nacional,
          ),
        _ => null,
      };

  @override
  bool operator ==(Object other) =>
      other is Feriado && other.data == data && other.nome == nome && other.abrangencia == abrangencia;

  @override
  int get hashCode => Object.hash(data, nome, abrangencia);

  @override
  String toString() => 'Feriado(${data.toIso8601String().substring(0, 10)}, $nome)';
}

/// Domingo de Páscoa (algoritmo de Meeus/Jones/Butcher, calendário gregoriano).
DateTime domingoDePascoa(int ano) {
  final a = ano % 19;
  final b = ano ~/ 100;
  final c = ano % 100;
  final d = b ~/ 4;
  final e = b % 4;
  final f = (b + 8) ~/ 25;
  final g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4;
  final k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final mes = (h + l - 7 * m + 114) ~/ 31;
  final dia = (h + l - 7 * m + 114) % 31 + 1;
  return DateTime(ano, mes, dia);
}

/// Feriados nacionais calculados no próprio aparelho. É a reserva para quando a BrasilAPI não
/// responde (sem internet): cobre os feriados da Lei 662/49, da Lei 6.802/80 (Aparecida), da
/// Lei 14.759/23 (Consciência Negra) e a Sexta-feira Santa.
List<Feriado> feriadosNacionaisCalculados(int ano) {
  final pascoa = domingoDePascoa(ano);
  Feriado f(DateTime data, String nome) => Feriado(data: data, nome: nome, abrangencia: AbrangenciaFeriado.nacional);
  return [
    f(DateTime(ano, 1, 1), 'Confraternização Universal'),
    f(pascoa.somarDias(-2), 'Sexta-feira Santa'),
    f(DateTime(ano, 4, 21), 'Tiradentes'),
    f(DateTime(ano, 5, 1), 'Dia do Trabalho'),
    f(DateTime(ano, 9, 7), 'Independência do Brasil'),
    f(DateTime(ano, 10, 12), 'Nossa Senhora Aparecida'),
    f(DateTime(ano, 11, 2), 'Finados'),
    f(DateTime(ano, 11, 15), 'Proclamação da República'),
    if (ano >= 2024) f(DateTime(ano, 11, 20), 'Dia Nacional de Zumbi e da Consciência Negra'),
    f(DateTime(ano, 12, 25), 'Natal'),
  ];
}

/// Junta os feriados nacionais com os locais do usuário, para um ano, em ordem de data.
List<Feriado> combinarFeriados(int ano, List<Feriado> nacionais, List<FeriadoLocal> locais) {
  final locaisDoAno = [
    for (final l in locais)
      if (l.ocorreEm(ano))
        Feriado(data: DateTime(ano, l.mes, l.dia), nome: l.nome, abrangencia: AbrangenciaFeriado.local),
  ];
  return [...nacionais.where((f) => f.data.year == ano), ...locaisDoAno]..sort((a, b) => a.data.compareTo(b.data));
}
