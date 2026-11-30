/// Formatação em português do Brasil, sem depender de dados de localidade (funciona igual no app e
/// nos testes).
library;

import 'package:expediente/dominio/datas.dart';

const _meses = [
  'janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', //
  'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro',
];

String nomeDoMes(int mes) => _meses[mes - 1];

String nomeDoMesAbreviado(int mes) => _meses[mes - 1].substring(0, 3);

/// 528 → "8h48"; 45 → "45 min"; 120 → "2h"; 0 → "0 min".
String formatarDuracao(int minutos) {
  final m = minutos.abs();
  final sinal = minutos < 0 ? '−' : '';
  if (m < 60) return '$sinal$m min';
  final horas = m ~/ 60;
  final resto = m % 60;
  return resto == 0 ? '$sinal${horas}h' : '$sinal${horas}h${resto.toString().padLeft(2, '0')}';
}

/// Duração com sinal explícito: "+1h05", "−20 min", "0 min".
String formatarSaldo(int minutos) => minutos > 0 ? '+${formatarDuracao(minutos)}' : formatarDuracao(minutos);

/// 17:48 → "17h48"; 8:00 → "8h".
String formatarHorario(DateTime momento) => formatarMinutosDoDia(momento.minutosDoDia);

/// 1068 → "17h48".
String formatarMinutosDoDia(int minutos) {
  final m = minutos % 1440;
  final h = m ~/ 60;
  final min = m % 60;
  return min == 0 ? '${h}h' : '${h}h${min.toString().padLeft(2, '0')}';
}

/// 17:48:05 → "17:48:05" (relógio).
String formatarRelogio(DateTime momento) =>
    '${momento.hour.toString().padLeft(2, '0')}:${momento.minute.toString().padLeft(2, '0')}:'
    '${momento.second.toString().padLeft(2, '0')}';

/// Cronômetro: 3h05min07s → "3:05:07".
String formatarCronometro(Duration d) {
  final total = d.inSeconds.abs();
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

/// "19/11/2026".
String formatarData(DateTime data) =>
    '${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}/${data.year}';

/// "19/11".
String formatarDiaMes(DateTime data) =>
    '${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}';

/// "quarta, 19 de novembro".
String formatarDataPorExtenso(DateTime data) =>
    '${nomesDiasSemana[data.weekday]}, ${data.day} de ${nomeDoMes(data.month)}';

/// "novembro de 2026".
String formatarMesAno(DateTime data) => '${nomeDoMes(data.month)} de ${data.year}';

/// Centavos → "R$ 1.234,56" (negativo: "−R$ 12,00").
String formatarMoeda(int centavos) {
  final negativo = centavos < 0;
  final abs = centavos.abs();
  var reais = (abs ~/ 100).toString();
  final grupos = <String>[];
  while (reais.length > 3) {
    grupos.insert(0, reais.substring(reais.length - 3));
    reais = reais.substring(0, reais.length - 3);
  }
  grupos.insert(0, reais);
  final cent = (abs % 100).toString().padLeft(2, '0');
  return '${negativo ? '−' : ''}R\$ ${grupos.join('.')},$cent';
}

/// "1.234,56" ou "1234,56" (com vírgula) → centavos. `null` se não for um valor válido.
int? lerMoeda(String texto) {
  final limpo = texto.replaceAll(RegExp(r'[R$\s.]'), '').replaceAll(',', '.');
  final valor = double.tryParse(limpo);
  if (valor == null || valor < 0) return null;
  return (valor * 100).round();
}

/// Plural simples: (1, 'dia', 'dias') → "1 dia"; (3, ...) → "3 dias".
String contar(int n, String singular, String plural) => '$n ${n == 1 ? singular : plural}';
