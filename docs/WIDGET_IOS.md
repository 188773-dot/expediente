# Widget no iPhone: como ativar

No Android o widget já vem pronto. No iPhone, a Apple exige uma "Widget Extension" criada no
**Xcode**, e o Xcode só roda em Mac. O código Swift do widget já está pronto em
`ios/ExpedienteWidget/ExpedienteWidget.swift`. Num Mac, faça assim:

1. Rode `flutter pub get` e abra `ios/Runner.xcworkspace` no Xcode.
2. Vá em **File > New > Target > Widget Extension**. Use o nome `ExpedienteWidget` e desmarque
   "Include Configuration App Intent".
3. Apague o `.swift` que o Xcode gerou e coloque no target o arquivo
   `ios/ExpedienteWidget/ExpedienteWidget.swift`.
4. Nos targets **Runner** e **ExpedienteWidget**, abra *Signing & Capabilities*, clique em
   **+ Capability > App Groups** e adicione o grupo `group.br.edu.upf.expediente`.
5. Coloque o *Minimum Deployments* do target do widget em iOS 15.5 ou mais.
6. Rode no iPhone (`flutter run`) e adicione o widget na tela inicial.

O app grava os dados com o pacote `home_widget` (`HomeWidget.setAppGroupId` em
`lib/servicos/widget_tela_inicial.dart`). As chaves são as mesmas do Android: `titulo`, `detalhe`,
`trabalhadoMs`, `contando` e `salvoEmMs`.
