import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'package:expediente/dados/repositorios.dart';
import 'package:expediente/dominio/batida.dart';

/// Batidas e ajustes em SQLite. Duas tabelas: a batida original nunca muda; cada correção vira uma
/// linha em `ajustes`, ligada à batida.
final class RepositorioBatidasSqlite implements RepositorioBatidas {
  RepositorioBatidasSqlite._(this._db);

  final Database _db;

  static const _versao = 1;

  /// Abre (ou cria) o banco. [fabrica] permite usar o SQLite do computador nos testes.
  static Future<RepositorioBatidasSqlite> abrir({String nome = 'expediente.db', DatabaseFactory? fabrica}) async {
    final f = fabrica ?? databaseFactory;
    final caminho = nome == inMemoryDatabasePath ? nome : p.join(await f.getDatabasesPath(), nome);
    final db = await f.openDatabase(
      caminho,
      options: OpenDatabaseOptions(
        version: _versao,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          final lote = db.batch()
            ..execute('''
              CREATE TABLE batidas (
                id TEXT PRIMARY KEY,
                registrada_em TEXT NOT NULL,
                origem TEXT NOT NULL,
                justificativa_inclusao TEXT
              )''')
            ..execute('''
              CREATE TABLE ajustes (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                batida_id TEXT NOT NULL REFERENCES batidas(id) ON DELETE CASCADE,
                feito_em TEXT NOT NULL,
                novo_momento TEXT,
                desconsiderar INTEGER NOT NULL DEFAULT 0,
                justificativa TEXT NOT NULL
              )''')
            ..execute('CREATE INDEX idx_batidas_registrada_em ON batidas(registrada_em)')
            ..execute('CREATE INDEX idx_ajustes_batida ON ajustes(batida_id)');
          await lote.commit(noResult: true);
        },
        // Futuras mudanças de esquema entram aqui, versão a versão.
        onUpgrade: (db, de, para) async {},
      ),
    );
    return RepositorioBatidasSqlite._(db);
  }

  @override
  Future<List<Batida>> todas() async {
    final linhasAjustes = await _db.query('ajustes', orderBy: 'id');
    final ajustesPorBatida = <String, List<AjusteBatida>>{};
    for (final linha in linhasAjustes) {
      (ajustesPorBatida[linha['batida_id'] as String] ??= []).add(AjusteBatida(
        feitoEm: DateTime.parse(linha['feito_em'] as String),
        novoMomento: switch (linha['novo_momento']) {
          final String s => DateTime.parse(s),
          _ => null,
        },
        desconsiderar: linha['desconsiderar'] == 1,
        justificativa: linha['justificativa'] as String,
      ));
    }
    final linhas = await _db.query('batidas', orderBy: 'registrada_em');
    return [
      for (final linha in linhas)
        Batida(
          id: linha['id'] as String,
          registradaEm: DateTime.parse(linha['registrada_em'] as String),
          origem: OrigemBatida.values.asNameMap()[linha['origem']] ?? OrigemBatida.semVerificacao,
          justificativaInclusao: linha['justificativa_inclusao'] as String?,
          ajustes: ajustesPorBatida[linha['id']] ?? const [],
        ),
    ];
  }

  @override
  Future<void> inserir(Batida batida) => _db.transaction((txn) => _inserir(txn, batida));

  Future<void> _inserir(DatabaseExecutor db, Batida batida) async {
    await db.insert('batidas', {
      'id': batida.id,
      'registrada_em': batida.registradaEm.toIso8601String(),
      'origem': batida.origem.name,
      'justificativa_inclusao': batida.justificativaInclusao,
    });
    for (final ajuste in batida.ajustes) {
      await _inserirAjuste(db, batida.id, ajuste);
    }
  }

  @override
  Future<void> ajustar(String idBatida, AjusteBatida ajuste) => _inserirAjuste(_db, idBatida, ajuste);

  Future<void> _inserirAjuste(DatabaseExecutor db, String idBatida, AjusteBatida ajuste) => db.insert('ajustes', {
        'batida_id': idBatida,
        'feito_em': ajuste.feitoEm.toIso8601String(),
        'novo_momento': ajuste.novoMomento?.toIso8601String(),
        'desconsiderar': ajuste.desconsiderar ? 1 : 0,
        'justificativa': ajuste.justificativa,
      });

  @override
  Future<void> substituirTudo(List<Batida> batidas) => _db.transaction((txn) async {
        await txn.delete('ajustes');
        await txn.delete('batidas');
        for (final b in batidas) {
          await _inserir(txn, b);
        }
      });

  Future<void> fechar() => _db.close();
}
