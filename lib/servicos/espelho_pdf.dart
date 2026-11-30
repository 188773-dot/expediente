import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:expediente/dominio/batida.dart';
import 'package:expediente/dominio/datas.dart';
import 'package:expediente/dominio/dinheiro.dart';
import 'package:expediente/dominio/formatos.dart';
import 'package:expediente/dominio/jornada.dart';
import 'package:expediente/dominio/perfil.dart';

/// As fontes padrão do PDF (Helvetica) só têm os caracteres do WinAnsi: trocamos o sinal de
/// menos tipográfico e a seta por equivalentes simples.
String _pdf(String texto) => texto.replaceAll('−', '-').replaceAll('→', '->');

/// Gera o espelho de ponto do mês: uma linha por dia com as batidas, horas e saldo, a lista de
/// ajustes (com justificativa) e os totais. Feito para conferir com o espelho da empresa.
Future<Uint8List> gerarEspelhoPdf({
  required Perfil perfil,
  required DateTime mes,
  required List<ResumoDia> dias,
  required List<Batida> todasAsBatidas,
  required ResumoFinanceiro? financeiro,
  required DateTime geradoEm,
}) async {
  final doc = pw.Document(title: 'Espelho de ponto ${formatarMesAno(mes)}', author: 'Expediente');
  final inicio = mes.inicioDoMes;
  final fim = DateTime(inicio.year, inicio.month, inicio.diasNoMes);
  final doMes = todasAsBatidas.where((b) => !b.momento.isBefore(inicio) && !b.momento.isAfter(fim.noHorario(1439)));
  final ajustadas = doMes.where((b) => b.foiAjustada || b.origem == OrigemBatida.inclusaoManual).toList();

  final passados = dias.where((d) => d.situacao != SituacaoDia.futuro).toList();
  int soma(int Function(ResumoDia) f) => passados.fold(0, (s, d) => s + f(d));

  const estiloCabecalho = pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold);
  const estilo = pw.TextStyle(fontSize: 8);

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      header: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(_pdf('Espelho de ponto - ${formatarMesAno(mes)}'),
              style: const pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.Text(_pdf([
            if (perfil.nome.trim().isNotEmpty) perfil.nome.trim(),
            'Escala ${perfil.jornada.escala.rotulo}',
            'Jornada ${formatarDuracao(perfil.jornada.minutosPorDia)}/dia',
            'Admissão ${formatarData(perfil.contrato.admissao)}',
          ].join(' · ')), style: estilo),
          pw.SizedBox(height: 8),
        ],
      ),
      footer: (context) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(_pdf('Controle pessoal gerado pelo app Expediente em ${formatarData(geradoEm)} '
              'às ${formatarHorario(geradoEm)}. Não substitui o registro oficial da empresa.'),
              style: const pw.TextStyle(fontSize: 6, color: PdfColors.grey700)),
          pw.Text('${context.pageNumber}/${context.pagesCount}', style: const pw.TextStyle(fontSize: 7)),
        ],
      ),
      build: (context) => [
        pw.TableHelper.fromTextArray(
          headerStyle: estiloCabecalho,
          cellStyle: estilo,
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
          cellAlignments: {0: pw.Alignment.centerLeft, 1: pw.Alignment.centerLeft},
          headers: ['Dia', 'Batidas', 'Previsto', 'Trabalhado', 'Intervalo', 'Noturno', 'Extras', 'Saldo'],
          data: [
            for (final d in passados)
              [
                '${formatarDiaMes(d.data)} ${nomesDiasSemana[d.data.weekday]!.substring(0, 3)}',
                _pdf(switch (d) {
                  ResumoDia(temBatidas: true, :final batidas) => batidas
                      .map((b) => '${formatarHorario(b.momento)}${b.foiAjustada || !b.verificada ? '*' : ''}')
                      .join('  '),
                  ResumoDia(situacao: SituacaoDia.presumido) => 'antes do controle',
                  ResumoDia(feriado: true) => 'feriado',
                  ResumoDia(previsto: 0) => 'folga',
                  _ => 'sem batidas',
                }),
                formatarDuracao(d.previsto),
                formatarDuracao(d.trabalhado),
                d.intervalo == 0 ? '' : formatarDuracao(d.intervalo),
                d.noturnoComputado == 0 ? '' : formatarDuracao(d.noturnoComputado),
                d.extras == 0 ? '' : formatarDuracao(d.extras),
                _pdf(formatarSaldo(d.saldo)),
              ],
            [
              'Total',
              '',
              formatarDuracao(soma((d) => d.previsto)),
              formatarDuracao(soma((d) => d.trabalhado)),
              '',
              formatarDuracao(soma((d) => d.noturnoComputado)),
              formatarDuracao(soma((d) => d.extras)),
              _pdf(formatarSaldo(soma((d) => d.saldo))),
            ],
          ],
        ),
        pw.SizedBox(height: 6),
        pw.Text('* batida ajustada, incluída manualmente ou registrada sem verificação facial.',
            style: const pw.TextStyle(fontSize: 7)),
        if (ajustadas.isNotEmpty) ...[
          pw.SizedBox(height: 12),
          pw.Text('Ajustes e inclusões', style: const pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.TableHelper.fromTextArray(
            headerStyle: estiloCabecalho,
            cellStyle: estilo,
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
            headers: ['Registro original', 'Origem', 'Alteração', 'Feita em', 'Justificativa'],
            data: [
              for (final b in ajustadas) ...[
                if (b.origem == OrigemBatida.inclusaoManual)
                  [
                    '${formatarData(b.registradaEm)} ${formatarHorario(b.registradaEm)}',
                    b.origem.rotulo,
                    'inclusão',
                    '',
                    _pdf(b.justificativaInclusao ?? ''),
                  ],
                for (final a in b.ajustes)
                  [
                    '${formatarData(b.registradaEm)} ${formatarHorario(b.registradaEm)}',
                    b.origem.rotulo,
                    _pdf(switch (a) {
                      AjusteBatida(desconsiderar: true) => 'desconsiderada',
                      AjusteBatida(:final novoMomento?) => 'horário -> ${formatarHorario(novoMomento)}',
                      _ => 'voltou a valer',
                    }),
                    '${formatarData(a.feitoEm)} ${formatarHorario(a.feitoEm)}',
                    _pdf(a.justificativa),
                  ],
              ],
            ],
          ),
        ],
        if (financeiro != null) ...[
          pw.SizedBox(height: 12),
          pw.Text('Estimativa financeira', style: const pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.TableHelper.fromTextArray(
            cellStyle: estilo,
            headerStyle: estiloCabecalho,
            headers: ['Item', 'Valor'],
            cellAlignments: {1: pw.Alignment.centerRight},
            data: [
              ['Salário base', formatarMoeda(financeiro.salarioBase)],
              ['Horas extras', formatarMoeda(financeiro.valorExtras)],
              ['Adicional noturno', formatarMoeda(financeiro.valorNoturno)],
              ['DSR', formatarMoeda(financeiro.valorDsr)],
              ['Faltas e atrasos', _pdf('-${formatarMoeda(financeiro.descontoFaltas)}')],
              ['Bruto', formatarMoeda(financeiro.brutoProjetado)],
              ['INSS', _pdf('-${formatarMoeda(financeiro.inss)}')],
              ['IRRF', _pdf('-${formatarMoeda(financeiro.irrf.imposto)}')],
              ['Líquido estimado', formatarMoeda(financeiro.liquidoProjetado)],
              ['FGTS do mês', formatarMoeda(financeiro.fgtsDoMes)],
            ],
          ),
        ],
      ],
    ),
  );
  return doc.save();
}
