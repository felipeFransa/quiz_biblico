# Bíblia Quiz para iPhone

App nativo em SwiftUI (iOS 26 ou superior). O quiz acontece dentro de uma conversa, sem IA e sem internet.

## Abrir e rodar

1. Abra `BibliaQuiz.xcodeproj` no Xcode.
2. Conecte o iPhone, escolha-o como destino e toque em Run.

O projeto do Xcode é gerado por `project.yml`. Depois de criar ou remover arquivos, rode `xcodegen` nesta pasta.

## Partes

- `QuizCore/`: regras, perguntas, Bíblia, conversa e gravação dos dados. Testes: `cd QuizCore && swift test`.
- `BibliaQuiz/`: telas.
- `Scripts/build_content.py`: gera `questions.json` e `bible.json` a partir de `Scripts/data/`. Edite as perguntas em `Scripts/data/questions.json` e rode o script.
- `Scripts/corrections.json`: correções de digitação, nomes e versículos, aplicadas pelo script sem mudar o arquivo original.
- `Scripts/new_questions.json`: perguntas novas. Só entram com `"approved": true`.
- `Scripts/same_question.json`: grupos de perguntas que cobram a mesma coisa com outras palavras. O sorteio trata cada grupo como uma pergunta só.
- `Scripts/to_approve.json`: mudanças de resposta ou sentido. Só entram com `"approved": true`.
- `REVISAO-PERGUNTAS.md`: antes e depois de tudo isso, gerado pelo script.

A versão anterior em Flutter está preservada na branch `flutter`.
