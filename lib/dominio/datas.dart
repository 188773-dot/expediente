/// Ajudantes de data usados pelas regras de jornada.
///
/// Todas as contas de "dias" são feitas em UTC à meia-noite, para que um eventual horário de verão
/// não transforme um dia em 23 horas (e um `inDays` em zero).
library;

extension Datas on DateTime {
  /// O mesmo dia, à meia-noite (horário local).
  DateTime get somenteData => DateTime(year, month, day);

  /// Dias inteiros de `this` até [outra] (negativo se [outra] estiver antes).
  int diasAte(DateTime outra) =>
      DateTime.utc(outra.year, outra.month, outra.day).difference(DateTime.utc(year, month, day)).inDays;

  bool mesmoDia(DateTime outra) => year == outra.year && month == outra.month && day == outra.day;

  /// Minutos desde a meia-noite (0 a 1439).
  int get minutosDoDia => hour * 60 + minute;

  /// Este dia, no horário dado em minutos desde a meia-noite. Aceita valores fora de 0–1439
  /// (o construtor de [DateTime] normaliza: 1500 minutos = 01h00 do dia seguinte).
  DateTime noHorario(int minutosDesdeMeiaNoite) => DateTime(year, month, day, 0, minutosDesdeMeiaNoite);

  DateTime get inicioDoMes => DateTime(year, month);

  int get diasNoMes => DateTime(year, month + 1, 0).day;

  /// Soma [dias] ao calendário (e não 24h × dias), preservando a hora.
  DateTime somarDias(int dias) => DateTime(year, month, day + dias, hour, minute, second);

  /// Soma meses de calendário; se o dia não existir no mês de destino, usa o último dia dele
  /// (31/01 + 1 mês = 28 ou 29/02).
  DateTime somarMeses(int meses) {
    final alvo = DateTime(year, month + meses);
    final dia = day > alvo.diasNoMes ? alvo.diasNoMes : day;
    return DateTime(alvo.year, alvo.month, dia, hour, minute, second);
  }

  /// Segunda-feira da semana desta data (à meia-noite).
  DateTime get inicioDaSemana => DateTime(year, month, day - (weekday - DateTime.monday));
}

/// Cada dia de [inicio] até [fim] (inclusive), à meia-noite.
Iterable<DateTime> diasEntre(DateTime inicio, DateTime fim) sync* {
  final total = inicio.diasAte(fim);
  for (var i = 0; i <= total; i++) {
    yield DateTime(inicio.year, inicio.month, inicio.day + i);
  }
}

/// Nome do dia da semana em português (1 = segunda … 7 = domingo).
const nomesDiasSemana = <int, String>{
  DateTime.monday: 'segunda',
  DateTime.tuesday: 'terça',
  DateTime.wednesday: 'quarta',
  DateTime.thursday: 'quinta',
  DateTime.friday: 'sexta',
  DateTime.saturday: 'sábado',
  DateTime.sunday: 'domingo',
};
