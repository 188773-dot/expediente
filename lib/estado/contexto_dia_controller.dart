import 'package:flutter/foundation.dart';

import 'package:expediente/dados/cliente_http.dart';
import 'package:expediente/dados/servicos_publicos.dart';
import 'package:expediente/dominio/clima_e_trajeto.dart';
import 'package:expediente/dominio/perfil.dart';

/// Clima em casa e trajeto trabalho ↔ casa, para os cards "Fim do expediente" e "Amanhã".
///
/// Busca no máximo a cada [validade] (o tempo não muda a cada minuto) e guarda o último resultado
/// bom: sem internet, os cards mostram o que já tinham ou somem, sem travar a tela.
final class ContextoDiaController extends ChangeNotifier {
  ContextoDiaController({
    required this._clima,
    required this._servicoTrajeto,
    this.validade = const Duration(minutes: 30),
  });

  final ServicoClima _clima;
  final ServicoTrajeto _servicoTrajeto;
  final Duration validade;

  List<PrevisaoHora> _previsaoCasa = const [];
  Trajeto? _ida;
  Trajeto? _volta;
  String? _erro;
  bool _carregando = false;
  DateTime? _buscadoEm;
  String? _chave;

  /// Previsão por hora para o endereço de casa (hoje e amanhã).
  List<PrevisaoHora> get previsaoCasa => _previsaoCasa;

  /// Casa → trabalho.
  Trajeto? get ida => _ida;

  /// Trabalho → casa.
  Trajeto? get volta => _volta;

  /// Mensagem do último erro, se a última busca falhou.
  String? get erro => _erro;

  bool get carregando => _carregando;

  /// Atualiza se os dados estão vencidos ou se os endereços mudaram.
  Future<void> atualizar(Perfil perfil, DateTime agora, {bool forcar = false}) async {
    final casa = perfil.casa;
    final trabalho = perfil.trabalho;
    if (casa == null) {
      if (_chave != null) _limpar();
      return;
    }
    final chave = '${casa.latitude},${casa.longitude}|${trabalho?.latitude},${trabalho?.longitude}|'
        '${perfil.transporte.name}';
    final recente = _buscadoEm != null && agora.difference(_buscadoEm!) < validade;
    if (_carregando || (!forcar && chave == _chave && recente)) return;

    if (chave != _chave) {
      _ida = null;
      _volta = null;
    }
    _chave = chave;
    _carregando = true;
    notifyListeners();
    try {
      // Clima e trajetos em paralelo. Os trajetos nunca falham (viram null); o clima pode falhar.
      final idaFutura = _trajetoOuNulo(casa, trabalho, perfil.transporte);
      final voltaFutura = _trajetoOuNulo(trabalho, casa, perfil.transporte);
      _previsaoCasa = await _clima.previsao(latitude: casa.latitude, longitude: casa.longitude);
      _ida = await idaFutura ?? _ida;
      _volta = await voltaFutura ?? _volta;
      _erro = null;
    } on FalhaDeRede catch (e) {
      _erro = e.mensagem;
    } finally {
      _buscadoEm = agora;
      _carregando = false;
      notifyListeners();
    }
  }

  /// O trajeto é opcional: sem endereço de trabalho, ou se o serviço de rotas falhar, segue sem.
  Future<Trajeto?> _trajetoOuNulo(Endereco? de, Endereco? ate, MeioDeTransporte meio) async {
    if (de == null || ate == null) return null;
    try {
      return await _servicoTrajeto.calcular(de: de, ate: ate, meio: meio);
    } on FalhaDeRede {
      return null;
    }
  }

  void _limpar() {
    _previsaoCasa = const [];
    _ida = null;
    _volta = null;
    _erro = null;
    _chave = null;
    _buscadoEm = null;
    notifyListeners();
  }
}
