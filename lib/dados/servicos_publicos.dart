import 'package:expediente/dados/cliente_http.dart';
import 'package:expediente/dominio/clima_e_trajeto.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/feriado.dart';
import 'package:expediente/dominio/perfil.dart';

/// Feriados nacionais pela BrasilAPI. Sem internet, usa o cálculo local (Páscoa + datas fixas),
/// então o app nunca fica sem feriados.
class ServicoFeriados {
  ServicoFeriados(this._http);

  final ClienteHttp _http;
  final _cache = <int, List<Feriado>>{};

  Future<List<Feriado>> nacionais(int ano) async {
    if (_cache[ano] case final emCache?) return emCache;
    try {
      final json = await _http.obterJson(Uri.https('brasilapi.com.br', '/api/feriados/v1/$ano'));
      final feriados = feriadosDaBrasilApi(json);
      if (feriados.isNotEmpty) return _cache[ano] = feriados;
    } on FalhaDeRede {
      // Segue para o cálculo local.
    }
    return feriadosNacionaisCalculados(ano);
  }
}

/// A BrasilAPI marca Carnaval e Corpus Christi como "national", mas pela lei federal eles são ponto
/// facultativo (feriados nacionais: Leis 662/49, 6.802/80 e 14.759/2023). Para quem é CLT são dias
/// de trabalho, salvo lei local ou convenção coletiva; nesse caso, o usuário inclui como feriado local.
const pontosFacultativos = {'carnaval', 'corpus christi'};

bool ehPontoFacultativo(String nome) => pontosFacultativos.contains(nome.trim().toLowerCase());

/// `[{"date": "2026-01-01", "name": "Confraternização mundial", "type": "national"}, …]`
List<Feriado> feriadosDaBrasilApi(Object? json) => switch (json) {
      final List<Object?> lista => [
          for (final item in lista)
            if (item case {'date': final String data, 'name': final String nome} when !ehPontoFacultativo(nome))
              if (DateTime.tryParse(data) case final dia?)
                Feriado(data: dia.somenteData, nome: nome, abrangencia: AbrangenciaFeriado.nacional),
        ],
      _ => const [],
    };

/// Previsão do tempo por hora pelo Open-Meteo (sem chave de API).
class ServicoClima {
  ServicoClima(this._http);

  final ClienteHttp _http;

  Future<List<PrevisaoHora>> previsao({required double latitude, required double longitude, int dias = 2}) async {
    final json = await _http.obterJson(Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '$latitude',
      'longitude': '$longitude',
      'hourly': 'temperature_2m,precipitation_probability,weather_code',
      'timezone': 'auto',
      'forecast_days': '$dias',
    }));
    return previsoesDoOpenMeteo(json);
  }
}

/// `{"hourly": {"time": [...], "temperature_2m": [...], "precipitation_probability": [...], "weather_code": [...]}}`
List<PrevisaoHora> previsoesDoOpenMeteo(Object? json) {
  if (json
      case {
        'hourly': {
          'time': final List<Object?> horas,
          'temperature_2m': final List<Object?> temperaturas,
          'precipitation_probability': final List<Object?> chuva,
          'weather_code': final List<Object?> codigos,
        },
      }) {
    final n = [horas.length, temperaturas.length, chuva.length, codigos.length].reduce((a, b) => a < b ? a : b);
    return [
      for (var i = 0; i < n; i++)
        if ((horas[i], temperaturas[i]) case (final String hora, final num temperatura))
          if (DateTime.tryParse(hora) case final momento?)
            PrevisaoHora(
              hora: momento,
              temperatura: temperatura.toDouble(),
              probabilidadeChuva: switch (chuva[i]) {
                final num p => p.round(),
                _ => 0,
              },
              codigoTempo: switch (codigos[i]) {
                final num c => c.toInt(),
                _ => 0,
              },
            ),
    ];
  }
  throw const FalhaDeRede('Previsão do tempo em formato inesperado.', transitoria: false);
}

/// Tempo de trajeto pelo serviço de rotas do OpenStreetMap (OSRM). Não considera trânsito.
class ServicoTrajeto {
  ServicoTrajeto(this._http);

  final ClienteHttp _http;

  Future<Trajeto> calcular({required Endereco de, required Endereco ate, required MeioDeTransporte meio}) async {
    final coordenadas = '${de.longitude},${de.latitude};${ate.longitude},${ate.latitude}';
    final json = await _http.obterJson(Uri.https(
      'routing.openstreetmap.de',
      '/${meio.perfilRota}/route/v1/driving/$coordenadas',
      {'overview': 'false'},
    ));
    return trajetoDoOsrm(json);
  }
}

/// `{"code": "Ok", "routes": [{"duration": 1320.4, "distance": 9800.2}]}`
Trajeto trajetoDoOsrm(Object? json) => switch (json) {
      {'code': 'Ok', 'routes': [{'duration': final num segundos, 'distance': final num metros}, ...]} =>
        (minutos: (segundos / 60).round(), quilometros: metros / 1000),
      _ => throw const FalhaDeRede('Não foi possível calcular o trajeto entre os endereços.', transitoria: false),
    };

/// Converte um endereço digitado em coordenadas (Nominatim/OpenStreetMap). Usado uma vez por
/// endereço, nas boas-vindas ou nos ajustes.
class ServicoEnderecos {
  ServicoEnderecos(this._http);

  final ClienteHttp _http;

  Future<List<Endereco>> buscar(String texto) async {
    final json = await _http.obterJson(Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': texto,
      'format': 'jsonv2',
      'limit': '5',
      'countrycodes': 'br',
      'accept-language': 'pt-BR',
    }));
    return enderecosDoNominatim(json);
  }
}

/// `[{"lat": "-28.26", "lon": "-52.40", "display_name": "Rua …"}, …]`
List<Endereco> enderecosDoNominatim(Object? json) => switch (json) {
      final List<Object?> lista => [
          for (final item in lista)
            if (item case {'lat': final String lat, 'lon': final String lon, 'display_name': final String nome})
              if ((double.tryParse(lat), double.tryParse(lon)) case (final la?, final lo?))
                Endereco(descricao: nome, latitude: la, longitude: lo),
        ],
      _ => const [],
    };
