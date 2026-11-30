import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Os serviços do OpenStreetMap pedem um User-Agent que identifique o app.
/// TODO(aluno): acrescente um e-mail de contato antes de publicar o app.
const userAgentExpediente = 'Expediente/1.0 (trabalho academico ADS-UPF; Flutter)';

/// Falha ao falar com um serviço da internet. [transitoria]: vale tentar de novo mais tarde.
final class FalhaDeRede implements Exception {
  const FalhaDeRede(this.mensagem, {this.transitoria = true});

  final String mensagem;
  final bool transitoria;

  @override
  String toString() => 'FalhaDeRede: $mensagem';
}

/// GET de JSON com tempo-limite e novas tentativas com espera crescente (só para falhas
/// transitórias: sem rede, tempo esgotado, erro 5xx ou 429).
class ClienteHttp {
  ClienteHttp({
    http.Client? cliente,
    this.limite = const Duration(seconds: 10),
    this.tentativas = 3,
    this.espera = const Duration(milliseconds: 500),
  }) : _http = cliente ?? http.Client();

  final http.Client _http;
  final Duration limite;
  final int tentativas;
  final Duration espera;

  Future<Object?> obterJson(Uri uri) async {
    for (var tentativa = 1;; tentativa++) {
      try {
        final resposta = await _http
            .get(uri, headers: const {'User-Agent': userAgentExpediente, 'Accept': 'application/json'})
            .timeout(limite);
        final status = resposta.statusCode;
        if (status == 200) return jsonDecode(utf8.decode(resposta.bodyBytes));
        final transitoria = status >= 500 || status == 429;
        if (!transitoria || tentativa >= tentativas) {
          throw FalhaDeRede('O serviço respondeu com o código $status.', transitoria: transitoria);
        }
      } on FalhaDeRede {
        rethrow;
      } on FormatException {
        throw const FalhaDeRede('O serviço respondeu num formato inesperado.', transitoria: false);
      } on TimeoutException {
        if (tentativa >= tentativas) throw const FalhaDeRede('O serviço demorou demais para responder.');
      } on Exception {
        // ClientException, SocketException…: sem conexão.
        if (tentativa >= tentativas) throw const FalhaDeRede('Sem conexão com a internet.');
      }
      await Future<void>.delayed(espera * tentativa);
    }
  }

  void fechar() => _http.close();
}
