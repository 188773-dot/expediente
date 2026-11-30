import 'package:flutter/foundation.dart';

import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/tabelas_tributarias.dart';

/// Escalas de trabalho suportadas.
enum TipoEscala {
  cincoPorDois('5x2', 'Cinco dias de trabalho e dois de folga na semana'),
  seisPorUm('6x1', 'Seis dias de trabalho e um de folga na semana'),
  dozePorTrintaESeis('12x36', '12 horas de trabalho e 36 de descanso');

  const TipoEscala(this.rotulo, this.descricao);
  final String rotulo;
  final String descricao;

  /// Valores sugeridos ao trocar de escala (o usuário pode mudar).
  ({int minutosPorDia, Set<int> diasDeTrabalho, int cargaSemanal}) get sugestao => switch (this) {
        .cincoPorDois => (minutosPorDia: 528, diasDeTrabalho: {1, 2, 3, 4, 5}, cargaSemanal: 44),
        .seisPorUm => (minutosPorDia: 440, diasDeTrabalho: {1, 2, 3, 4, 5, 6}, cargaSemanal: 44),
        .dozePorTrintaESeis => (minutosPorDia: 660, diasDeTrabalho: {1, 2, 3, 4, 5, 6, 7}, cargaSemanal: 36),
      };
}

/// Como a jornada é distribuída: escala, horas por dia, intervalo e horários de referência.
@immutable
final class ConfiguracaoJornada {
  const ConfiguracaoJornada({
    this.escala = TipoEscala.cincoPorDois,
    this.diasDeTrabalho = const {1, 2, 3, 4, 5},
    this.diaDeDescanso = DateTime.sunday,
    this.inicioCiclo12x36,
    this.minutosPorDia = 528,
    this.intervaloMinimo = 60,
    this.entradaPadrao = 8 * 60,
    this.inicioAlmoco = 12 * 60,
    this.toleranciaDiaria = 10,
    this.cargaSemanal = 44,
  });

  final TipoEscala escala;

  /// Dias da semana trabalhados (1 = segunda … 7 = domingo). Ignorado na 12x36.
  final Set<int> diasDeTrabalho;

  /// O descanso semanal remunerado (DSR). Trabalho nesse dia (ou em feriado) vale 100%.
  final int diaDeDescanso;

  /// Na 12x36: uma data em que houve plantão. Os plantões seguem a cada dois dias a partir dela.
  final DateTime? inicioCiclo12x36;

  /// Jornada normal do dia, sem contar o intervalo (528 = 8h48, que somam 44h em 5 dias).
  final int minutosPorDia;

  /// Intervalo mínimo para refeição e descanso (art. 71: 1h em jornadas acima de 6h).
  final int intervaloMinimo;

  /// Horário de entrada da escala, em minutos desde a meia-noite. Vale enquanto não há histórico.
  final int entradaPadrao;

  /// Horário do lembrete "hora do almoço".
  final int inicioAlmoco;

  /// Variação diária que não conta como extra nem como atraso (art. 58 §1º: 5 ou 10 min).
  final int toleranciaDiaria;

  /// Horas semanais do contrato. Define o divisor do salário-hora (44h → 220).
  final int cargaSemanal;

  int get divisorMensal => cargaSemanal * 5;

  /// Intervalo exigido para a jornada do dia (art. 71): 1h acima de 6h; 15 min entre 4h e 6h.
  int intervaloExigido(int minutosPrevistos) => switch (minutosPrevistos) {
        > 360 => intervaloMinimo,
        > 240 => 15,
        _ => 0,
      };

  /// Se [dia] é dia de trabalho pela escala (sem considerar feriados).
  bool trabalhaNoDia(DateTime dia) => switch (escala) {
        .dozePorTrintaESeis => switch (inicioCiclo12x36) {
            null => diasDeTrabalho.contains(dia.weekday),
            final inicio => inicio.diasAte(dia).isEven,
          },
        _ => diasDeTrabalho.contains(dia.weekday),
      };

  ConfiguracaoJornada copyWith({
    TipoEscala? escala,
    Set<int>? diasDeTrabalho,
    int? diaDeDescanso,
    DateTime? Function()? inicioCiclo12x36,
    int? minutosPorDia,
    int? intervaloMinimo,
    int? entradaPadrao,
    int? inicioAlmoco,
    int? toleranciaDiaria,
    int? cargaSemanal,
  }) =>
      ConfiguracaoJornada(
        escala: escala ?? this.escala,
        diasDeTrabalho: diasDeTrabalho ?? this.diasDeTrabalho,
        diaDeDescanso: diaDeDescanso ?? this.diaDeDescanso,
        inicioCiclo12x36: inicioCiclo12x36 != null ? inicioCiclo12x36() : this.inicioCiclo12x36,
        minutosPorDia: minutosPorDia ?? this.minutosPorDia,
        intervaloMinimo: intervaloMinimo ?? this.intervaloMinimo,
        entradaPadrao: entradaPadrao ?? this.entradaPadrao,
        inicioAlmoco: inicioAlmoco ?? this.inicioAlmoco,
        toleranciaDiaria: toleranciaDiaria ?? this.toleranciaDiaria,
        cargaSemanal: cargaSemanal ?? this.cargaSemanal,
      );

  Map<String, Object?> toJson() => {
        'escala': escala.name,
        'diasDeTrabalho': diasDeTrabalho.toList()..sort(),
        'diaDeDescanso': diaDeDescanso,
        'inicioCiclo12x36': inicioCiclo12x36?.toIso8601String(),
        'minutosPorDia': minutosPorDia,
        'intervaloMinimo': intervaloMinimo,
        'entradaPadrao': entradaPadrao,
        'inicioAlmoco': inicioAlmoco,
        'toleranciaDiaria': toleranciaDiaria,
        'cargaSemanal': cargaSemanal,
      };

  factory ConfiguracaoJornada.fromJson(Map<String, Object?> json) {
    const p = ConfiguracaoJornada();
    return ConfiguracaoJornada(
      escala: TipoEscala.values.asNameMap()[json['escala']] ?? p.escala,
      diasDeTrabalho: switch (json['diasDeTrabalho']) {
        final List<Object?> dias => {for (final d in dias) if (d is int) d},
        _ => p.diasDeTrabalho,
      },
      diaDeDescanso: json['diaDeDescanso'] as int? ?? p.diaDeDescanso,
      inicioCiclo12x36: switch (json['inicioCiclo12x36']) {
        final String s => DateTime.parse(s),
        _ => null,
      },
      minutosPorDia: json['minutosPorDia'] as int? ?? p.minutosPorDia,
      intervaloMinimo: json['intervaloMinimo'] as int? ?? p.intervaloMinimo,
      entradaPadrao: json['entradaPadrao'] as int? ?? p.entradaPadrao,
      inicioAlmoco: json['inicioAlmoco'] as int? ?? p.inicioAlmoco,
      toleranciaDiaria: json['toleranciaDiaria'] as int? ?? p.toleranciaDiaria,
      cargaSemanal: json['cargaSemanal'] as int? ?? p.cargaSemanal,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ConfiguracaoJornada &&
      other.escala == escala &&
      setEquals(other.diasDeTrabalho, diasDeTrabalho) &&
      other.diaDeDescanso == diaDeDescanso &&
      other.inicioCiclo12x36 == inicioCiclo12x36 &&
      other.minutosPorDia == minutosPorDia &&
      other.intervaloMinimo == intervaloMinimo &&
      other.entradaPadrao == entradaPadrao &&
      other.inicioAlmoco == inicioAlmoco &&
      other.toleranciaDiaria == toleranciaDiaria &&
      other.cargaSemanal == cargaSemanal;

  @override
  int get hashCode => Object.hash(
        escala,
        Object.hashAllUnordered(diasDeTrabalho),
        diaDeDescanso,
        inicioCiclo12x36,
        minutosPorDia,
        intervaloMinimo,
        entradaPadrao,
        inicioAlmoco,
        toleranciaDiaria,
        cargaSemanal,
      );
}

/// Dados do contrato usados nos cálculos de dinheiro.
@immutable
final class Contrato {
  const Contrato({
    this.salario = 0,
    required this.admissao,
    this.dependentes = 0,
    this.percentualExtraDiaUtil = 50,
    this.percentualExtraDescanso = 100,
    this.percentualNoturno = 20,
    this.bancoDeHoras = false,
    this.validadeBancoMeses = 6,
  });

  /// Salário base mensal, em centavos.
  final int salario;
  final DateTime admissao;

  /// Dependentes para o IRRF.
  final int dependentes;

  /// Adicional das horas extras em dia útil (mínimo legal: 50%).
  final int percentualExtraDiaUtil;

  /// Adicional das horas trabalhadas no descanso semanal ou em feriado (usual: 100%).
  final int percentualExtraDescanso;

  /// Adicional noturno urbano (art. 73: 20%).
  final int percentualNoturno;

  /// Com banco de horas, o saldo do dia vai para o banco em vez de virar extra paga.
  final bool bancoDeHoras;

  /// Validade de cada crédito do banco (acordo individual: até 6 meses; coletivo: até 1 ano).
  final int validadeBancoMeses;

  Contrato copyWith({
    int? salario,
    DateTime? admissao,
    int? dependentes,
    int? percentualExtraDiaUtil,
    int? percentualExtraDescanso,
    int? percentualNoturno,
    bool? bancoDeHoras,
    int? validadeBancoMeses,
  }) =>
      Contrato(
        salario: salario ?? this.salario,
        admissao: admissao ?? this.admissao,
        dependentes: dependentes ?? this.dependentes,
        percentualExtraDiaUtil: percentualExtraDiaUtil ?? this.percentualExtraDiaUtil,
        percentualExtraDescanso: percentualExtraDescanso ?? this.percentualExtraDescanso,
        percentualNoturno: percentualNoturno ?? this.percentualNoturno,
        bancoDeHoras: bancoDeHoras ?? this.bancoDeHoras,
        validadeBancoMeses: validadeBancoMeses ?? this.validadeBancoMeses,
      );

  Map<String, Object?> toJson() => {
        'salario': salario,
        'admissao': admissao.toIso8601String(),
        'dependentes': dependentes,
        'percentualExtraDiaUtil': percentualExtraDiaUtil,
        'percentualExtraDescanso': percentualExtraDescanso,
        'percentualNoturno': percentualNoturno,
        'bancoDeHoras': bancoDeHoras,
        'validadeBancoMeses': validadeBancoMeses,
      };

  factory Contrato.fromJson(Map<String, Object?> json) => Contrato(
        salario: json['salario'] as int? ?? 0,
        admissao: switch (json['admissao']) {
          final String s => DateTime.parse(s),
          _ => DateTime.now().somenteData,
        },
        dependentes: json['dependentes'] as int? ?? 0,
        percentualExtraDiaUtil: json['percentualExtraDiaUtil'] as int? ?? 50,
        percentualExtraDescanso: json['percentualExtraDescanso'] as int? ?? 100,
        percentualNoturno: json['percentualNoturno'] as int? ?? 20,
        bancoDeHoras: json['bancoDeHoras'] == true,
        validadeBancoMeses: json['validadeBancoMeses'] as int? ?? 6,
      );

  @override
  bool operator ==(Object other) =>
      other is Contrato &&
      other.salario == salario &&
      other.admissao == admissao &&
      other.dependentes == dependentes &&
      other.percentualExtraDiaUtil == percentualExtraDiaUtil &&
      other.percentualExtraDescanso == percentualExtraDescanso &&
      other.percentualNoturno == percentualNoturno &&
      other.bancoDeHoras == bancoDeHoras &&
      other.validadeBancoMeses == validadeBancoMeses;

  @override
  int get hashCode => Object.hash(
        salario,
        admissao,
        dependentes,
        percentualExtraDiaUtil,
        percentualExtraDescanso,
        percentualNoturno,
        bancoDeHoras,
        validadeBancoMeses,
      );
}

/// Um endereço já convertido em coordenadas (só para clima e trajeto).
@immutable
final class Endereco {
  const Endereco({required this.descricao, required this.latitude, required this.longitude});

  final String descricao;
  final double latitude;
  final double longitude;

  Map<String, Object?> toJson() => {'descricao': descricao, 'latitude': latitude, 'longitude': longitude};

  static Endereco? fromJson(Object? json) => switch (json) {
        {'descricao': final String d, 'latitude': final num lat, 'longitude': final num lon} =>
          Endereco(descricao: d, latitude: lat.toDouble(), longitude: lon.toDouble()),
        _ => null,
      };

  @override
  bool operator ==(Object other) =>
      other is Endereco && other.descricao == descricao && other.latitude == latitude && other.longitude == longitude;

  @override
  int get hashCode => Object.hash(descricao, latitude, longitude);
}

enum MeioDeTransporte {
  carro('Carro', 'routed-car'),
  bicicleta('Bicicleta', 'routed-bike'),
  aPe('A pé', 'routed-foot');

  const MeioDeTransporte(this.rotulo, this.perfilRota);
  final String rotulo;

  /// Perfil do serviço de rotas do OpenStreetMap.
  final String perfilRota;
}

/// Quais avisos o usuário quer receber, e com quanta folga.
@immutable
final class Lembretes {
  const Lembretes({
    this.entradaEsquecida = true,
    this.minutosEntradaEsquecida = 15,
    this.almoco = true,
    this.fimIntervalo = true,
    this.jornadaFechando = true,
    this.saidaEsquecida = true,
    this.minutosSaidaEsquecida = 15,
    this.limiteExtras = true,
    this.bancoVencendo = true,
    this.diasAvisoBanco = 7,
  });

  final bool entradaEsquecida;
  final int minutosEntradaEsquecida;
  final bool almoco;
  final bool fimIntervalo;
  final bool jornadaFechando;
  final bool saidaEsquecida;
  final int minutosSaidaEsquecida;
  final bool limiteExtras;
  final bool bancoVencendo;
  final int diasAvisoBanco;

  Lembretes copyWith({
    bool? entradaEsquecida,
    int? minutosEntradaEsquecida,
    bool? almoco,
    bool? fimIntervalo,
    bool? jornadaFechando,
    bool? saidaEsquecida,
    int? minutosSaidaEsquecida,
    bool? limiteExtras,
    bool? bancoVencendo,
    int? diasAvisoBanco,
  }) =>
      Lembretes(
        entradaEsquecida: entradaEsquecida ?? this.entradaEsquecida,
        minutosEntradaEsquecida: minutosEntradaEsquecida ?? this.minutosEntradaEsquecida,
        almoco: almoco ?? this.almoco,
        fimIntervalo: fimIntervalo ?? this.fimIntervalo,
        jornadaFechando: jornadaFechando ?? this.jornadaFechando,
        saidaEsquecida: saidaEsquecida ?? this.saidaEsquecida,
        minutosSaidaEsquecida: minutosSaidaEsquecida ?? this.minutosSaidaEsquecida,
        limiteExtras: limiteExtras ?? this.limiteExtras,
        bancoVencendo: bancoVencendo ?? this.bancoVencendo,
        diasAvisoBanco: diasAvisoBanco ?? this.diasAvisoBanco,
      );

  Map<String, Object?> toJson() => {
        'entradaEsquecida': entradaEsquecida,
        'minutosEntradaEsquecida': minutosEntradaEsquecida,
        'almoco': almoco,
        'fimIntervalo': fimIntervalo,
        'jornadaFechando': jornadaFechando,
        'saidaEsquecida': saidaEsquecida,
        'minutosSaidaEsquecida': minutosSaidaEsquecida,
        'limiteExtras': limiteExtras,
        'bancoVencendo': bancoVencendo,
        'diasAvisoBanco': diasAvisoBanco,
      };

  factory Lembretes.fromJson(Map<String, Object?> json) {
    bool ligado(String chave) => json[chave] as bool? ?? true;
    return Lembretes(
      entradaEsquecida: ligado('entradaEsquecida'),
      minutosEntradaEsquecida: json['minutosEntradaEsquecida'] as int? ?? 15,
      almoco: ligado('almoco'),
      fimIntervalo: ligado('fimIntervalo'),
      jornadaFechando: ligado('jornadaFechando'),
      saidaEsquecida: ligado('saidaEsquecida'),
      minutosSaidaEsquecida: json['minutosSaidaEsquecida'] as int? ?? 15,
      limiteExtras: ligado('limiteExtras'),
      bancoVencendo: ligado('bancoVencendo'),
      diasAvisoBanco: json['diasAvisoBanco'] as int? ?? 7,
    );
  }

  @override
  bool operator ==(Object other) => other is Lembretes && mapEquals(other.toJson(), toJson());

  @override
  int get hashCode => Object.hashAll(toJson().values);
}

/// Feriado municipal ou estadual cadastrado pelo usuário. [ano] `null` = repete todo ano.
@immutable
final class FeriadoLocal {
  const FeriadoLocal({required this.dia, required this.mes, required this.nome, this.ano});

  final int dia;
  final int mes;
  final int? ano;
  final String nome;

  bool ocorreEm(int anoConsultado) => ano == null || ano == anoConsultado;

  Map<String, Object?> toJson() => {'dia': dia, 'mes': mes, 'ano': ano, 'nome': nome};

  static FeriadoLocal? fromJson(Object? json) => switch (json) {
        {'dia': final int dia, 'mes': final int mes, 'nome': final String nome} =>
          FeriadoLocal(dia: dia, mes: mes, nome: nome, ano: json['ano'] as int?),
        _ => null,
      };

  @override
  bool operator ==(Object other) =>
      other is FeriadoLocal && other.dia == dia && other.mes == mes && other.ano == ano && other.nome == nome;

  @override
  int get hashCode => Object.hash(dia, mes, ano, nome);
}

/// Preferência de tema guardada sem depender do Flutter (o app converte para `ThemeMode`).
enum PreferenciaTema {
  sistema('Sistema'),
  claro('Claro'),
  escuro('Escuro');

  const PreferenciaTema(this.rotulo);
  final String rotulo;
}

/// Tudo o que o usuário configurou. Fica só no aparelho.
@immutable
final class Perfil {
  const Perfil({
    required this.contrato,
    this.nome = '',
    this.jornada = const ConfiguracaoJornada(),
    this.casa,
    this.trabalho,
    this.transporte = MeioDeTransporte.carro,
    this.saidaDeCasa,
    this.lembretes = const Lembretes(),
    this.tabelaInss = TabelaInss.padrao2026,
    this.tabelaIrrf = TabelaIrrf.padrao2026,
    this.feriadosLocais = const [],
    this.feriasGozadas = const {},
    this.tema = PreferenciaTema.sistema,
    this.consentimentoBiometriaEm,
    this.inicioDoControle,
    this.configurado = false,
  });

  /// Perfil de quem acabou de instalar (antes das boas-vindas).
  factory Perfil.inicial(DateTime hoje) => Perfil(contrato: Contrato(admissao: hoje.somenteData));

  final Contrato contrato;

  /// Como o usuário quer ser chamado (saudação e espelho de ponto). Opcional.
  final String nome;

  final ConfiguracaoJornada jornada;
  final Endereco? casa;
  final Endereco? trabalho;
  final MeioDeTransporte transporte;

  /// Horário em que costuma sair de casa (minutos desde a meia-noite). `null` = calculado pela
  /// entrada habitual menos o trajeto.
  final int? saidaDeCasa;

  final Lembretes lembretes;
  final TabelaInss tabelaInss;
  final TabelaIrrf tabelaIrrf;
  final List<FeriadoLocal> feriadosLocais;

  /// Índices dos períodos aquisitivos de férias já tirados (0 = primeiro ano de empresa).
  final Set<int> feriasGozadas;

  final PreferenciaTema tema;

  /// Quando o usuário aceitou o termo de biometria (LGPD). `null` = não aceitou.
  final DateTime? consentimentoBiometriaEm;

  /// Primeiro dia controlado pelo app. Antes dele, os dias contam como cumpridos (o usuário não
  /// tinha o app, então não há como saber).
  final DateTime? inicioDoControle;

  /// `true` depois das boas-vindas.
  final bool configurado;

  Perfil copyWith({
    Contrato? contrato,
    String? nome,
    ConfiguracaoJornada? jornada,
    Endereco? Function()? casa,
    Endereco? Function()? trabalho,
    MeioDeTransporte? transporte,
    int? Function()? saidaDeCasa,
    Lembretes? lembretes,
    TabelaInss? tabelaInss,
    TabelaIrrf? tabelaIrrf,
    List<FeriadoLocal>? feriadosLocais,
    Set<int>? feriasGozadas,
    PreferenciaTema? tema,
    DateTime? Function()? consentimentoBiometriaEm,
    DateTime? Function()? inicioDoControle,
    bool? configurado,
  }) =>
      Perfil(
        contrato: contrato ?? this.contrato,
        nome: nome ?? this.nome,
        jornada: jornada ?? this.jornada,
        casa: casa != null ? casa() : this.casa,
        trabalho: trabalho != null ? trabalho() : this.trabalho,
        transporte: transporte ?? this.transporte,
        saidaDeCasa: saidaDeCasa != null ? saidaDeCasa() : this.saidaDeCasa,
        lembretes: lembretes ?? this.lembretes,
        tabelaInss: tabelaInss ?? this.tabelaInss,
        tabelaIrrf: tabelaIrrf ?? this.tabelaIrrf,
        feriadosLocais: feriadosLocais ?? this.feriadosLocais,
        feriasGozadas: feriasGozadas ?? this.feriasGozadas,
        tema: tema ?? this.tema,
        consentimentoBiometriaEm:
            consentimentoBiometriaEm != null ? consentimentoBiometriaEm() : this.consentimentoBiometriaEm,
        inicioDoControle: inicioDoControle != null ? inicioDoControle() : this.inicioDoControle,
        configurado: configurado ?? this.configurado,
      );

  Map<String, Object?> toJson() => {
        'versao': 1,
        'contrato': contrato.toJson(),
        'nome': nome,
        'jornada': jornada.toJson(),
        'casa': casa?.toJson(),
        'trabalho': trabalho?.toJson(),
        'transporte': transporte.name,
        'saidaDeCasa': saidaDeCasa,
        'lembretes': lembretes.toJson(),
        'tabelaInss': tabelaInss.toJson(),
        'tabelaIrrf': tabelaIrrf.toJson(),
        'feriadosLocais': [for (final f in feriadosLocais) f.toJson()],
        'feriasGozadas': feriasGozadas.toList()..sort(),
        'tema': tema.name,
        'consentimentoBiometriaEm': consentimentoBiometriaEm?.toIso8601String(),
        'inicioDoControle': inicioDoControle?.toIso8601String(),
        'configurado': configurado,
      };

  factory Perfil.fromJson(Map<String, Object?> json) {
    DateTime? data(String chave) => switch (json[chave]) {
          final String s => DateTime.tryParse(s),
          _ => null,
        };
    Map<String, Object?> mapa(String chave) => switch (json[chave]) {
          final Map<String, Object?> m => m,
          _ => const {},
        };
    return Perfil(
      contrato: Contrato.fromJson(mapa('contrato')),
      nome: json['nome'] as String? ?? '',
      jornada: ConfiguracaoJornada.fromJson(mapa('jornada')),
      casa: Endereco.fromJson(json['casa']),
      trabalho: Endereco.fromJson(json['trabalho']),
      transporte: MeioDeTransporte.values.asNameMap()[json['transporte']] ?? MeioDeTransporte.carro,
      saidaDeCasa: json['saidaDeCasa'] as int?,
      lembretes: Lembretes.fromJson(mapa('lembretes')),
      tabelaInss: json['tabelaInss'] == null ? TabelaInss.padrao2026 : TabelaInss.fromJson(mapa('tabelaInss')),
      tabelaIrrf: json['tabelaIrrf'] == null ? TabelaIrrf.padrao2026 : TabelaIrrf.fromJson(mapa('tabelaIrrf')),
      feriadosLocais: switch (json['feriadosLocais']) {
        final List<Object?> lista => [
            for (final f in lista) ?FeriadoLocal.fromJson(f),
          ],
        _ => const [],
      },
      feriasGozadas: switch (json['feriasGozadas']) {
        final List<Object?> lista => {for (final i in lista) if (i is int) i},
        _ => const {},
      },
      tema: PreferenciaTema.values.asNameMap()[json['tema']] ?? PreferenciaTema.sistema,
      consentimentoBiometriaEm: data('consentimentoBiometriaEm'),
      inicioDoControle: data('inicioDoControle'),
      configurado: json['configurado'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Perfil &&
      other.contrato == contrato &&
      other.nome == nome &&
      other.jornada == jornada &&
      other.casa == casa &&
      other.trabalho == trabalho &&
      other.transporte == transporte &&
      other.saidaDeCasa == saidaDeCasa &&
      other.lembretes == lembretes &&
      other.tabelaInss == tabelaInss &&
      other.tabelaIrrf == tabelaIrrf &&
      listEquals(other.feriadosLocais, feriadosLocais) &&
      setEquals(other.feriasGozadas, feriasGozadas) &&
      other.tema == tema &&
      other.consentimentoBiometriaEm == consentimentoBiometriaEm &&
      other.inicioDoControle == inicioDoControle &&
      other.configurado == configurado;

  @override
  int get hashCode => Object.hash(
        contrato,
        nome,
        jornada,
        casa,
        trabalho,
        transporte,
        saidaDeCasa,
        lembretes,
        tabelaInss,
        tabelaIrrf,
        Object.hashAll(feriadosLocais),
        Object.hashAllUnordered(feriasGozadas),
        tema,
        consentimentoBiometriaEm,
        inicioDoControle,
        configurado,
      );
}
