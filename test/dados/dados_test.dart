import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:expediente/dados/cliente_http.dart';
import 'package:expediente/dados/repositorio_batidas_sqlite.dart';
import 'package:expediente/dados/servicos_publicos.dart';
import 'package:expediente/dominio/batida.dart';
import 'package:expediente/dominio/clima_e_trajeto.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/perfil.dart';

import '../apoio.dart';

ClienteHttp clienteFalso(Future<http.Response> Function(http.Request) resposta) =>
    ClienteHttp(cliente: MockClient(resposta), espera: Duration.zero);

http.Response json(Object corpo, [int status = 200]) =>
    http.Response(jsonEncode(corpo), status, headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  group('APIs públicas (respostas simuladas)', () {
    test('feriados da BrasilAPI', () async {
      final servico = ServicoFeriados(clienteFalso((r) async {
        expect(r.url.path, '/api/feriados/v1/2026');
        expect(r.headers['User-Agent'], contains('Expediente'));
        return json([
          {'date': '2026-01-01', 'name': 'Confraternização mundial', 'type': 'national'},
          {'date': '2026-02-17', 'name': 'Carnaval', 'type': 'national'},
          {'date': '2026-06-04', 'name': 'Corpus Christi', 'type': 'national'},
          {'date': '2026-11-20', 'name': 'Consciência Negra', 'type': 'national'},
        ]);
      }));
      final feriados = await servico.nacionais(2026);
      expect(feriados.map((f) => f.data), [DateTime(2026, 1, 1), DateTime(2026, 11, 20)]);
      // Carnaval e Corpus Christi são ponto facultativo pela lei federal: ficam de fora.
    });

    test('sem internet, os feriados são calculados no aparelho', () async {
      var chamadas = 0;
      final servico = ServicoFeriados(clienteFalso((_) async {
        chamadas++;
        throw http.ClientException('sem rede');
      }));
      final feriados = await servico.nacionais(2026);
      expect(feriados.map((f) => f.nome), contains('Sexta-feira Santa'));
      expect(chamadas, 3, reason: 'tenta de novo antes de desistir');
    });

    test('erro 404 não é repetido', () async {
      var chamadas = 0;
      final cliente = clienteFalso((_) async {
        chamadas++;
        return http.Response('não achei', 404);
      });
      await expectLater(cliente.obterJson(Uri.https('exemplo.com', '/x')), throwsA(isA<FalhaDeRede>()));
      expect(chamadas, 1);
    });

    test('frase do tempo não promete chuva com chance baixa', () {
      PrevisaoHora p(int chance, int codigo) =>
          PrevisaoHora(hora: DateTime(2026, 11, 30, 8), temperatura: 18.4, probabilidadeChuva: chance, codigoTempo: codigo);
      expect(fraseDoTempo(p(70, 61), onde: 'na saída'), '70% de chance de chuva às 8h na saída: leve guarda-chuva');
      expect(fraseDoTempo(p(9, 51), onde: 'na saída'), 'Previsão de garoa às 8h na saída, 18°C: leve guarda-chuva');
      expect(fraseDoTempo(p(30, 3), onde: 'em casa'), 'Pode chover (30%) às 8h em casa, 18°C');
      expect(fraseDoTempo(p(0, 0), onde: 'em casa'), 'Céu limpo, 18°C às 8h em casa');
    });

    test('previsão por hora do Open-Meteo', () async {
      final servico = ServicoClima(clienteFalso((r) async {
        expect(r.url.queryParameters['hourly'], contains('precipitation_probability'));
        return json({
          'hourly': {
            'time': ['2026-11-19T18:00', '2026-11-19T19:00'],
            'temperature_2m': [22.4, 21.0],
            'precipitation_probability': [70, 20],
            'weather_code': [61, 3],
          },
        });
      }));
      final previsao = await servico.previsao(latitude: -28.26, longitude: -52.41);
      expect(previsao, hasLength(2));
      expect(previsao.first.chuvaProvavel, isTrue);
      expect(fraseDoTempo(previsao.first, onde: 'em casa'), contains('guarda-chuva'));
      expect(previsaoMaisProxima(previsao, DateTime(2026, 11, 19, 18, 20))?.hora.hour, 18);
    });

    test('trajeto pelo OSRM', () async {
      const casa = Endereco(descricao: 'Casa', latitude: -28.25, longitude: -52.40);
      const trabalho = Endereco(descricao: 'Trabalho', latitude: -28.26, longitude: -52.41);
      final servico = ServicoTrajeto(clienteFalso((r) async {
        expect(r.url.path, startsWith('/routed-bike/route/v1/driving/-52.4,-28.25;-52.41,-28.26'));
        return json({
          'code': 'Ok',
          'routes': [
            {'duration': 1320.4, 'distance': 9800.2},
          ],
        });
      }));
      final t = await servico.calcular(de: casa, ate: trabalho, meio: MeioDeTransporte.bicicleta);
      expect(t.minutos, 22);
      expect(t.quilometros, closeTo(9.8, 0.01));
    });

    test('busca de endereço pelo Nominatim', () async {
      final servico = ServicoEnderecos(clienteFalso((_) async => json([
            {'lat': '-28.2620', 'lon': '-52.4064', 'display_name': 'UPF, Passo Fundo, RS'},
            {'lat': 'x', 'lon': '1', 'display_name': 'inválido'},
          ])));
      final lista = await servico.buscar('UPF Passo Fundo');
      expect(lista.single.descricao, 'UPF, Passo Fundo, RS');
    });
  });

  group('SQLite (o mesmo banco do celular, rodando no computador)', () {
    late RepositorioBatidasSqlite repositorio;

    setUpAll(sqfliteFfiInit);
    setUp(() async => repositorio = await RepositorioBatidasSqlite.abrir(nome: inMemoryDatabasePath, fabrica: databaseFactoryFfi));
    tearDown(() => repositorio.fechar());

    test('grava a batida e os ajustes sem perder o original', () async {
      final b = batida(quinta.noHorario(8 * 60 + 7));
      await repositorio.inserir(b);
      final ajuste = AjusteBatida(
        feitoEm: quinta.noHorario(9 * 60),
        justificativa: 'Fila no relógio',
        novoMomento: quinta.noHorario(8 * 60),
      );
      await repositorio.ajustar(b.id, ajuste);
      final lida = (await repositorio.todas()).single;
      expect(lida.registradaEm, b.registradaEm);
      expect(lida.momento, quinta.noHorario(8 * 60));
      expect(lida.ajustes, [ajuste]);
    });

    test('substituirTudo troca os dados numa transação', () async {
      await repositorio.inserir(batida(quinta.noHorario(8 * 60)));
      final novas = batidasNoDia(quinta, ['09:00', '18:00']);
      await repositorio.substituirTudo(novas);
      expect(await repositorio.todas(), novas);
    });
  });
}
