import 'package:expediente/dominio/rosto.dart';

enum EtapaVerificacao {
  /// Comparando o rosto com o cadastrado.
  conferindo,

  /// O rosto confere; falta piscar (prova de vida).
  pisque,

  /// Rosto conferido e piscada vista: pode registrar.
  confirmado,

  /// Esgotou as tentativas: o registro pode seguir "sem verificação".
  esgotado,
}

/// Regras da verificação, quadro a quadro: o rosto precisa conferir em [quadrosParaConfirmar]
/// quadros e piscar ao menos uma vez. Cada [quadrosPorTentativa] quadros sem sucesso contam uma
/// falha; depois de [maximoDeFalhas], a verificação para.
final class VerificacaoFacial {
  VerificacaoFacial(
    this.modelo, {
    this.maximoDeFalhas = 3,
    this.quadrosParaConfirmar = 3,
    this.quadrosPorTentativa = 25,
  });

  final ModeloRosto modelo;
  final int maximoDeFalhas;
  final int quadrosParaConfirmar;
  final int quadrosPorTentativa;

  final _piscada = DetectorDePiscada();
  int _quadros = 0;
  int _conferem = 0;
  int falhas = 0;
  EtapaVerificacao etapa = EtapaVerificacao.conferindo;

  bool get terminou => etapa == EtapaVerificacao.confirmado || etapa == EtapaVerificacao.esgotado;

  /// Processa um quadro com rosto e devolve a etapa atual.
  EtapaVerificacao observar(List<double> assinatura, double? olhosAbertos) {
    if (terminou) return etapa;
    _quadros++;
    _piscada.observar(olhosAbertos);
    if (modelo.confere(assinatura)) _conferem++;

    if (_conferem >= quadrosParaConfirmar) {
      etapa = _piscada.piscou ? EtapaVerificacao.confirmado : EtapaVerificacao.pisque;
    }
    if (!terminou && _quadros >= quadrosPorTentativa) {
      falhas++;
      _quadros = 0;
      _conferem = 0;
      _piscada.reiniciar();
      etapa = falhas >= maximoDeFalhas ? EtapaVerificacao.esgotado : EtapaVerificacao.conferindo;
    }
    return etapa;
  }
}
