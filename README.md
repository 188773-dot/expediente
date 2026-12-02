# Expediente

Assistente pessoal de ponto para quem trabalha com carteira assinada (CLT). O trabalhador bate o
ponto no próprio celular, com verificação facial, e acompanha a jornada, as horas extras, o banco
de horas, quanto já ganhou no mês e os seus direitos.

Trabalho final de **Desenvolvimento Mobile III** (ADS/UPF), feito em Flutter 3.47 / Dart 3.13.
O plano completo do app está em [PLANO.md](PLANO.md) e a documentação do trabalho (descrição,
requisitos, tecnologias e arquitetura) está em
[docs/Documentacao_Expediente.docx](docs/Documentacao_Expediente.docx).

> O Expediente é um controle **pessoal**: serve para o trabalhador conferir o ponto da empresa.
> Não substitui o registro oficial nem o RH, e os valores em R$ são estimativas.

## O que o app faz

| Aba | Conteúdo |
|---|---|
| **Hoje** | Cronômetro da jornada, "sua jornada fecha às 17h48", situação do intervalo, saldo do dia em tempo real, alertas da CLT, card de fim do expediente (clima em casa e trajeto), card de amanhã e ganho do mês |
| **Histórico** | Mês em lista ou calendário colorido pelo saldo, detalhe do dia em linha do tempo, ajuste e inclusão de batidas com justificativa obrigatória, espelho de ponto em PDF |
| **Gráficos** | Horas extras da semana e do mês (50% e 100%), evolução do banco de horas, mapa de calor do ano |
| **Dinheiro** | Salário até agora, projeção do mês, extras, adicional noturno, DSR, INSS, IRRF (com a redução da Lei 15.270/2025), líquido e FGTS; simuladores de férias e de 13º |
| **Direitos** | Banco de horas com vencimentos, próximos feriados (nacionais automáticos + locais), situação das férias e as regras da CLT resumidas |
| **Ajustes** (ícone no topo) | Contrato, escala, endereços, feriados locais, lembretes, tabelas INSS/IRRF, rosto, tema e backup |

Além das abas, o app tem:

- **Registrar ponto:** abre a câmera frontal, confere o rosto e exige uma piscada (prova de vida).
  O tipo da batida (entrada, intervalo, retorno, saída) é deduzido sozinho. Depois de 3 falhas,
  permite registrar "sem verificação".
- **Lembretes por horário** (nunca por localização): entrada esquecida, hora do almoço, fim do
  intervalo, jornada fechando, saída esquecida, limite de 2h extras e banco de horas vencendo.
- **Widget da tela inicial** (Android) com cronômetro, fechamento da jornada e situação do
  intervalo. Um toque abre direto o registro do ponto.
- **Boas-vindas** em 5 passos: contrato, jornada, endereços, consentimento (LGPD) e rosto.
- **Modo demonstração** (Ajustes > Demonstração): preenche seis semanas com batidas de exemplo,
  com todos os casos que o app trata, e remove depois sem tocar nas batidas reais. Em Ajustes >
  Lembretes há um botão que dispara um aviso de teste em 10 segundos.
- **Tablet:** em telas largas, as abas passam para uma barra lateral e o conteúdo fica numa coluna
  centralizada.

## Como rodar

Pré-requisitos: Flutter 3.47 ou mais novo, Android Studio (Android SDK) e um celular ou emulador.

```bash
flutter pub get
flutter run              # no celular conectado ou no emulador
flutter test             # 84 testes automáticos
flutter analyze          # análise estática (deve dizer "No issues found!")
```

Neste computador o Flutter foi instalado em `C:\src\flutter`. Para usar o comando `flutter`,
coloque `C:\src\flutter\bin` no PATH do Windows.

- **Instalador pronto:** a página **Releases** deste repositório tem dois APKs:
  `Expediente-celular-arm64.apk` (celulares) e `Expediente-emulador-x86_64.apk` (emulador).
- **Emulador no Windows:** a pasta `apresentacao` tem atalhos para instalar o acelerador do emulador
  (uma vez), abrir um emulador chamado "Expediente" (Android 11, usando a webcam como câmera
  frontal) e instalar o APK baixado da página Releases (salve-o como `apresentacao/Expediente.apk`).
- **iPhone:** precisa de um Mac com Xcode. O widget do iPhone exige um passo manual no Xcode,
  descrito em [docs/WIDGET_IOS.md](docs/WIDGET_IOS.md).

## Arquitetura

```
lib/
├── dominio/   Regras puras em Dart (jornada, CLT, INSS/IRRF, banco de horas, férias, 13º,
│              feriados, lembretes, verificação facial, backup). Sem Flutter e testáveis.
├── dados/     Repositórios (SQLite, SharedPreferences, armazenamento seguro) e APIs públicas
│              (BrasilAPI, Open-Meteo, OSRM, Nominatim) com tempo-limite e novas tentativas.
├── estado/    ChangeNotifiers (Provider): perfil, ponto, feriados, clima/trajeto, rosto, relógio
│              e o sincronizador de lembretes e do widget.
├── servicos/  Recursos do aparelho: notificações, widget, câmera + ML Kit, PDF.
├── core/      Tema (Material 3, claro/escuro), rotas (go_router) e injeção de dependências.
├── telas/     As telas, uma pasta por aba.
└── widgets/   Componentes reaproveitados (cartões, avisos, termo de consentimento).
```

O fluxo vai sempre num sentido só: **tela → estado → domínio/dados**. As telas não fazem contas:
pedem ao `PontoController`, que usa as funções do domínio. Assim as regras da CLT são testadas sem
abrir o app.

Decisões principais:

- **Dinheiro em centavos (`int`) e tempo em minutos:** nada de `double` em valores, então não
  aparece erro de arredondamento do tipo 0,1 + 0,2 ≠ 0,3.
- **A batida original nunca muda.** Cada correção vira um `AjusteBatida` (tabela `ajustes` no
  SQLite), com justificativa obrigatória. O espelho em PDF mostra o original e cada ajuste.
- **Relógio injetável:** nenhuma tela chama `DateTime.now()`. Nos testes, o `RelogioFixo`
  controla o tempo.
- **Tudo funciona sem internet:** feriados calculados no aparelho (Páscoa pelo algoritmo de
  Meeus), cache do clima, e os cards de clima e trajeto somem quando falham.

| Dado | Onde fica |
|---|---|
| Batidas e ajustes | SQLite (`sqflite`) |
| Perfil e preferências | SharedPreferences (JSON) |
| Modelo do rosto | Keystore/Keychain (`flutter_secure_storage`), cifrado pelo sistema |

## Conteúdo da disciplina no código

| Aula | Onde aparece |
|---|---|
| Panorama e arquitetura do Flutter | Árvore de widgets, `StatelessWidget`/`StatefulWidget`, Material 3, `StatefulShellRoute` com 5 abas que guardam o próprio estado, `CustomPainter` no mapa de calor |
| Ambiente e SDK | `analysis_options.yaml` com `strict-casts`, `strict-raw-types` e lints de boas práticas; imports sempre por `package:` |
| Dart: fundamentos | Coleções com `for`/`if` dentro de listas, `Set` de dias de trabalho, `Map` de feriados, `const` em todo lugar possível |
| Funções e closures | Funções de ordem superior (`fold`, `where`, `map`), closure `agendar` dentro de `planejarLembretes`, callbacks `aoMudar` nos formulários, gerador `sync*` em `diasEntre` |
| Programação orientada a objetos | Classes `final`, interfaces (`abstract interface class RepositorioBatidas`) com versão SQLite e versão em memória, `extension Datas on DateTime`, enums com campos (`TipoEscala`, `OrigemBatida`), `==`/`hashCode`, `copyWith` |
| Dart moderno | **Records** (`Trajeto`, `CalculoIrrf`, `BatidaRegistrada`, `SimulacaoFerias`), **patterns** e `switch` como expressão (leitura de JSON das APIs, saudação, faixas de IR), **classes `sealed`** (`AlertaJornada`, `SituacaoFerias`, `LeituraRosto`) com `switch` exaustivo, *dot shorthands* (`.contrato`), *null-aware elements* (`?f.destaque`), parâmetros nomeados privados |
| Null safety | `Batida?`, `Endereco?`, `if (x case final y?)`, `??`, `?.`, `late`; nenhum `!` em dado vindo de fora |
| Programação assíncrona | `async`/`await`, `Future` em paralelo (`(a, b, c).wait` no `main`), `Stream` (toques na notificação e no widget, quadros da câmera), `Timer` (relógio, volta automática), tempo-limite e novas tentativas com espera crescente no `ClienteHttp`, `unawaited` explícito |
| Projeto de exemplo (leitor EAN) | O mesmo padrão: `http` com timeout, `shared_preferences`, câmera, e testes com `MockClient` |

## Testes

84 testes automáticos, rodando no computador (`flutter test`):

- **Domínio:** INSS e IRRF 2026 (com o exemplo conferido à mão: salário de R$ 5.900,00 → INSS
  R$ 627,51 e IRRF R$ 348,14), tolerância de 10 min, extras 50%/100%, intervalo, hora noturna,
  12x36, banco de horas (FIFO, vencimento, débito), férias (vencidas, venda de 10 dias), 13º,
  feriados, lembretes, assinatura facial (independe da distância e da inclinação), verificação
  com piscada e 3 tentativas, backup.
- **Dados:** respostas das APIs simuladas com `MockClient` (inclusive sem internet e erro 404) e
  o banco SQLite de verdade, rodando no computador com `sqflite_common_ffi`.
- **Estado:** registrar, batida repetida, ajuste com justificativa, agendamento de lembretes e
  widget.
- **Telas:** boas-vindas, registrar o ponto pela tela Hoje, as 5 abas com um mês de dados,
  ajustar uma batida pelo histórico e o layout de tablet.

Os testes de tela pegaram dois defeitos reais antes da entrega: uma legenda que estourava a
largura do celular e um conflito de animação entre dois botões flutuantes.

## Privacidade (LGPD)

- **Sem login nem servidor:** os dados ficam só no celular. O backup é um arquivo JSON que o
  usuário guarda onde quiser.
- **Rosto (dado sensível, art. 11):** o app pede consentimento específico antes do cadastro. A
  verificação acontece no aparelho (ML Kit). Nenhuma imagem é salva ou enviada; o app guarda só
  medidas numéricas, cifradas. Existe o botão "Apagar minha biometria", e o rosto não entra no
  backup.
- **Internet:** só para feriados, clima, trajeto e busca de endereço, sem dados pessoais. O app
  nunca usa o GPS: os endereços são digitados uma vez.

## Limitações conhecidas

- **Verificação facial simplificada:** compara a geometria do rosto (contornos do ML Kit) e
  exige uma piscada. Serve para o objetivo acadêmico, mas não tem a robustez de uma biometria
  bancária: gêmeos ou uma máscara bem feita podem passar.
- **Valores estimados:** convenções coletivas, benefícios e descontos da empresa (vale-transporte,
  plano de saúde) não entram nas contas.
- **Trajeto sem trânsito:** o serviço de rotas (OSRM) não considera trânsito.
- **Widget do iPhone:** o código está pronto, mas precisa ser adicionado no Xcode, num Mac.
- **Testado em emulador, não em celular:** o app foi compilado e percorrido de ponta a ponta no
  emulador Android 11. A verificação facial depende da webcam e da iluminação.

## Roteiro de apresentação (cerca de 10 minutos)

Resumo do que mostrar:

1. **O problema (1 min):** quem trabalha com CLT raramente confere o próprio ponto, as extras e o
   holerite.
2. **Primeiro uso (2 min):** boas-vindas, consentimento LGPD e cadastro do rosto.
3. **Dia de trabalho (3 min):** registrar a entrada com o rosto, a tela Hoje com "fecha às…",
   ir ao intervalo, mostrar um lembrete e o widget.
4. **Histórico e direitos (2 min):** calendário, ajustar uma batida (o original continua),
   espelho em PDF, banco de horas e próximo feriado.
5. **Dinheiro (1 min):** o mês, o IRRF com a redução de 2026, o simulador de férias.
6. **Código (1 min):** camadas, `sealed` + `switch`, records, os testes passando.

## Fontes

- INSS 2026: Portaria Interministerial MPS/MF nº 13/2026.
- IRRF: tabela progressiva mensal vigente desde maio de 2025 e redução da Lei nº 15.270/2025.
- CLT: arts. 58, 59, 59-A, 66, 71, 73, 129 a 145; Lei 605/49 (DSR); Leis 4.090/62 e 4.749/65
  (13º); Lei 14.759/2023 (Consciência Negra).
- APIs: [BrasilAPI](https://brasilapi.com.br), [Open-Meteo](https://open-meteo.com),
  [OSRM/OpenStreetMap](https://routing.openstreetmap.de), [Nominatim](https://nominatim.openstreetmap.org).
