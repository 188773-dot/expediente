import 'package:expediente/dados/cliente_http.dart';
import 'package:expediente/dados/servicos_publicos.dart';
import 'package:expediente/estado/sincronizador.dart';
import 'package:expediente/servicos/notificacoes.dart';
import 'package:expediente/servicos/widget_tela_inicial.dart';

/// Serviços sem estado de tela, entregues às telas pelo Provider (injeção de dependência).
/// Nos testes, troca-se cada um por uma versão em memória.
final class Dependencias {
  Dependencias({
    required this.http,
    required this.enderecos,
    required this.notificacoes,
    required this.widget,
    required this.sincronizador,
    this.cameraDisponivel = true,
  });

  final ClienteHttp http;
  final ServicoEnderecos enderecos;
  final Notificacoes notificacoes;
  final WidgetTelaInicial widget;
  final Sincronizador sincronizador;

  /// `false` nos testes de widget (não há câmera): a tela de registro oferece só o registro
  /// sem verificação.
  final bool cameraDisponivel;
}
