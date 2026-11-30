# Plano do trabalho final — Expediente

Desenvolvimento Mobile III (ADS/UPF) · 19 de nov. de 2026 · @Francisco UPF

## A ideia

**Expediente** é um assistente pessoal do trabalhador CLT. O ponto é só a porta de entrada: a partir
das batidas, o app mostra quando a jornada fecha, quanto o usuário já ganhou no mês, quantas horas
extras fez, como está o banco de horas e como vai estar o tempo em casa na hora de sair.

O problema que ele resolve: o trabalhador não sabe, no meio do mês, quanto vai receber, quantas horas
extras já fez, quando vencem as horas do banco nem se o holerite bateu com o que trabalhou. Hoje isso
fica em planilha, papel ou na memória.

Para dar contexto ao dia, o app usa dados públicos: feriados, previsão do tempo e tempo de trajeto
até em casa.

## Decisões de escopo

O app é pessoal: cada trabalhador usa o seu, sem login e sem depender da empresa.

| Decisão | Escolha |
|---|---|
| Para quem é | Uso pessoal do trabalhador; não há perfil de RH nem de empresa |
| Onde ficam os dados | Só no celular do usuário; o app funciona sem internet, exceto clima, trajeto e feriados |
| Ajustes de batida | Feitos pelo próprio usuário, sempre com justificativa; o registro original nunca é apagado |
| Ponto esquecido | Alerta pelo horário, sem usar localização |
| Cronômetro da jornada | Aparece dentro do app e no widget, não em notificação fixa |
| Endereços de casa e do trabalho | Informados uma vez, usados só para clima e trajeto |
| Celulares | Android e iPhone |

## O que o usuário consegue fazer

São cinco módulos, cada um com uma aba na navegação.

### 1. Hoje (tela inicial)

- Cronômetro da jornada e o horário em que ela fecha: "Sua jornada fecha às 17h48".
- Status do intervalo ("faltam 12 min para completar 1h") e saldo do dia em tempo real.
- Card do fim do expediente: tempo previsto em casa no horário de saída e duração do trajeto.
  Exemplo: "Chuva de 70% às 18h em casa, leve guarda-chuva · 22 min de trajeto".
- Card de amanhã: previsão do tempo para a ida, no horário habitual de saída de casa.
- Quanto já ganhou no mês até agora.
- Botão principal "Registrar ponto", que abre a câmera.

### 2. Registro de ponto

- Reconhecimento facial: o app confere o rosto do usuário pela câmera antes de registrar a batida.
- O app deduz o tipo da batida pela sequência do dia: entrada, saída para intervalo, retorno, saída.
- Alerta de ponto esquecido por horário: passou X minutos do horário habitual de entrada (ou do
  fechamento da jornada) sem registro.

### 3. Dinheiro

- Salário até agora com base nas horas já trabalhadas e projeção até o fim do mês.
- Horas extras em R$ (50% / 100% configuráveis), adicional noturno e reflexo no DSR.
- Descontos de INSS e IRRF e o líquido estimado.
- FGTS acumulado estimado.
- Simuladores de férias (com 1/3) e 13º.

### 4. Histórico e gráficos

- Todas as batidas em lista e em calendário, com a linha do tempo de cada dia.
- Gráfico de horas extras por semana e por mês e evolução do banco de horas.
- Heatmap anual de horas trabalhadas.
- Espelho de ponto em PDF.

### 5. Regras e direitos

- Regras da CLT aplicadas automaticamente: jornada configurável, escalas 5x2, 6x1 e 12x36,
  tolerância de 5/10 min, interjornada de 11h, limite de 2h extras e hora noturna reduzida.
- Banco de horas com validade e alerta antes de vencer.
- Feriados nacionais automáticos, feriados locais cadastrados e contagem para os próximos,
  destacando os que caem perto do fim de semana.
- Férias: período aquisitivo, prazo-limite para tirar e contagem regressiva.

## Extras escolhidos

- Widget na tela inicial com o cronômetro e o horário de fechamento da jornada, hora atual e data.
- Lembretes de intervalo: "hora do almoço" e "seu intervalo de 1h termina em 5 min".

## Telas

São 13 telas. Cinco ficam na navegação inferior (Hoje, Histórico, Gráficos, Dinheiro, Direitos) e
os Ajustes ficam no ícone do topo.

| Tela | O que tem |
|---|---|
| Boas-vindas | Configuração inicial em passos: contrato, jornada e escala, endereços, consentimento e cadastro do rosto |
| Hoje | Cronômetro, fechamento da jornada, intervalo, clima e trajeto, quanto já ganhou no mês |
| Registrar ponto | Câmera com moldura do rosto e confirmação da batida |
| Histórico | Lista e calendário das batidas |
| Detalhe do dia | Linha do tempo do dia, saldo e ajustes |
| Ajustar batida | Horário corrigido e justificativa obrigatória |
| Gráficos | Horas extras por semana e mês, banco de horas, heatmap anual |
| Dinheiro | Salário até agora, projeção, extras, descontos, líquido e FGTS |
| Simulador de férias | Dias, venda de 10 dias, 1/3 e média de extras |
| Simulador de 13º | Valor proporcional aos meses trabalhados, 1ª e 2ª parcela |
| Regras e direitos | Banco de horas com vencimentos, feriados, período de férias |
| Relatórios | Espelho de ponto em PDF |
| Ajustes | Contrato, escala, endereços, tabelas de INSS e IRRF, lembretes, rosto, tema, backup |

## Alertas, lembretes e widget

O app avisa o usuário nos momentos certos do dia, sempre com base nos horários, sem usar localização.

| Alerta | Quando avisa |
|---|---|
| Entrada esquecida | Alguns minutos depois do horário habitual de entrada, se não houver batida |
| Hora do almoço | No horário escolhido para o intervalo |
| Fim do intervalo | 5 min antes de completar o intervalo mínimo |
| Jornada fechando | 15 min antes do horário de fechamento |
| Saída esquecida | Alguns minutos depois do fechamento, se não houver batida de saída |
| Limite de extras | Ao chegar perto de 2h extras no dia |
| Banco de horas vencendo | Alguns dias antes de um crédito vencer |

O horário habitual de entrada é calculado a partir das últimas entradas do usuário. No começo, sem
histórico, vale o horário da escala.

### Widget

- Mostra o cronômetro da jornada, o horário de fechamento e o status do intervalo.
- Tocar no widget abre direto a tela de registrar ponto.

## Privacidade e biometria

O rosto é conferido no próprio celular: nenhuma imagem sai do aparelho e nenhuma foto fica salva.

- Antes de cadastrar o rosto, o usuário aceita um termo de consentimento, porque biometria é dado
  sensível na LGPD.
- Se o rosto não for reconhecido depois de 3 tentativas, o usuário pode registrar mesmo assim; a
  batida fica marcada como "sem verificação" no histórico.
- Nos Ajustes há um botão para apagar a biometria e cadastrar de novo.

---

## Implementação técnica

### Stack

| Necessidade | Escolha | Por quê |
|---|---|---|
| Linguagem / SDK | Flutter 3.44+ (testado no 3.47.9, o mesmo do professor), Dart 3.12+ | Canal stable da disciplina |
| Navegação | `go_router` com `StatefulShellRoute` | 5 abas que guardam o estado + telas por cima |
| Estado | `provider` + `ChangeNotifier` | Gerenciador visto na disciplina, simples de justificar |
| Batidas e ajustes | `sqflite` (SQLite) | Histórico de anos, consultas por período, ajustes ligados à batida original |
| Perfil e preferências | `shared_preferences` (JSON) | Poucos dados, leitura rápida |
| Modelo do rosto | `flutter_secure_storage` | Biometria é dado sensível: fica cifrada no Keystore/Keychain |
| Câmera e rosto | `camera` + `google_mlkit_face_detection` | Tudo no aparelho, sem enviar imagem |
| Notificações | `flutter_local_notifications` + `timezone` | Lembretes agendados por horário |
| Widget | `home_widget` + código nativo (Kotlin/Swift) | Cronômetro que anda sozinho na tela inicial |
| Gráficos | `fl_chart` + heatmap próprio (`CustomPainter`) | |
| PDF | `pdf` + `printing` | Espelho de ponto para imprimir ou compartilhar |
| Datas e dinheiro | `intl` (pt-BR) | Formato brasileiro de moeda e data |

### Dados públicos (sem chave de API)

| Dado | Fonte |
|---|---|
| Feriados nacionais | BrasilAPI (`/api/feriados/v1/{ano}`) |
| Previsão do tempo por hora | Open-Meteo |
| Endereço → coordenadas | Nominatim (OpenStreetMap), uma vez por endereço |
| Tempo de trajeto | OSRM (OpenStreetMap), carro, bicicleta ou a pé |

### Regras e tabelas usadas nos cálculos (valores padrão, editáveis em Ajustes)

- **INSS 2026** (Portaria Interministerial MPS/MF nº 13/2026): 7,5% até R$ 1.621,00 · 9% até
  R$ 2.902,84 · 12% até R$ 4.354,27 · 14% até o teto de R$ 8.475,55.
- **IRRF 2026**: tabela progressiva mensal vigente desde maio/2025 + redutor da Lei 15.270/2025
  (imposto zero até R$ 5.000,00 de rendimento; redução de 978,62 − 0,133145 × rendimento entre
  R$ 5.000,01 e R$ 7.350,00). Dedução por dependente R$ 189,59; desconto simplificado R$ 607,20.
- **CLT**: tolerância diária (art. 58 §1º), intervalo mínimo (art. 71), interjornada de 11h
  (art. 66), limite de 2h extras (art. 59), hora noturna de 52min30s das 22h às 5h com adicional de
  20% (art. 73), DSR sobre extras (Lei 605/49), férias + 1/3 e abono de 10 dias (arts. 129 a 145),
  13º em duas parcelas (Leis 4.090/62 e 4.749/65), FGTS de 8%.

### Limitações conhecidas (vão para o README)

- **Reconhecimento facial**: a verificação compara medidas do rosto extraídas pelo ML Kit e pede uma
  piscada (prova de vida simples). Serve para o propósito do app (evitar batida por engano e mostrar
  o pipeline), mas não é biometria de nível bancário.
- **Widget no iPhone**: exige criar uma *Widget Extension* no Xcode (só em Mac). O código Swift e o
  passo a passo ficam no projeto; o widget do Android funciona direto.
- **Valores em R$** são estimativas para conferência do holerite, não substituem a folha da empresa.
