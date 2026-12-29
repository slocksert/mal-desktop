<p align="center"><img src=".github/icon.png" width="128" alt="Ícone do MAL Desktop"></p>

# MAL Desktop

[English](README.md)

App nativo de barra de menu do macOS para a sua lista do MyAnimeList, com Liquid Glass e widgets na área de trabalho.

- Veja o que você está assistindo, o que planeja e o que já terminou, direto da barra de menu.
- Marque episódios com **+1**, pelo painel ou direto num widget da área de trabalho.
- Mude status e nota, adicione e remova animes e busque no MyAnimeList.
- Receba um aviso quando sai episódio novo de algo que você está assistindo.
- Abra o anime na Crunchyroll com um clique.
- Funciona em português e em inglês, seguindo o idioma do sistema.

> Sem vínculo com o MyAnimeList nem aprovação dele.

## Requisitos

- macOS 26 ou mais recente
- Xcode 26 ou mais recente, com seu Apple ID conectado (Xcode → Ajustes → Contas). Uma Personal Team gratuita basta.
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`

## Configuração

### 1. Crie um Client ID no MyAnimeList

O MyAnimeList exige que todo app que faz login na API dele tenha um Client ID próprio.

1. Entre em [myanimelist.net/apiconfig](https://myanimelist.net/apiconfig) e clique em **Create ID**.
2. Em **App Type**, escolha **other**.
3. Em **App Redirect URL**, coloque `maldesktop://oauth/callback`.
4. Preencha o resto e copie o **Client ID**. O MAL Desktop não usa o Client Secret.

### 2. Preencha suas configurações

```bash
cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig
```

Depois edite `Config/Secrets.xcconfig`:

```
MAL_CLIENT_ID = <seu Client ID>
DEVELOPMENT_TEAM = <seu Team ID>
BUNDLE_ID_PREFIX = <um prefixo de domínio invertido seu, ex.: com.seunome>
```

O Team ID fica em Xcode → Ajustes → Contas → seu time, ou na seção Signing de qualquer projeto. O git ignora o `Secrets.xcconfig`.

### 3. Compile e instale

```bash
./scripts/install.sh
```

Isso compila a versão Release, copia para `/Applications/MAL Desktop.app` e abre o app. Rode de novo depois de qualquer mudança no código.

O script assina o app com o seu certificado Apple Development e sem perfil de provisionamento. Com conta Apple gratuita, o perfil vence em 7 dias e o app para de abrir. Sem ele, não há o limite de 7 dias. O certificado em si dura um ano. Quando vencer, rode uma vez o build de desenvolvimento abaixo, para o Xcode gerar um novo, e depois rode o script de novo.

O build de desenvolvimento abaixo usa perfil, então com conta gratuita ele para de abrir depois de 7 dias até você compilar de novo.

Para compilar em modo de desenvolvimento:

```bash
xcodegen generate
xcodebuild -project MALDesktop.xcodeproj -scheme MALDesktop -configuration Debug \
  -derivedDataPath build -allowProvisioningUpdates build
open "build/Build/Products/Debug/MAL Desktop.app"
```

Para testar o app sem login, passe `--args -useSampleData YES` para o `open`.

## Widgets

Clique direito na área de trabalho → **Editar Widgets** → **MAL Desktop** → **Assistindo**. Tem os tamanhos pequeno, médio e grande. O botão **+1** funciona direto no widget. O widget não guarda o seu login: ele atualiza a lista na tela na hora, e o app envia a mudança ao MyAnimeList. Se o app estiver fechado, a mudança é enviada quando ele abrir.

## Privacidade

- O login do MyAnimeList fica guardado nas Chaves do macOS.
- A lista e as capas ficam em cache no contêiner de grupo do app (`~/Library/Group Containers/<TeamID>.dev.slocksert.maldesktop/`).
- O app só conversa com o MyAnimeList. Para achar o link da Crunchyroll, ele lê a página pública do anime no myanimelist.net. Se não houver link, abre uma busca na Crunchyroll.

## Testes

```bash
cd Packages/MALKit && swift test
```

## Estrutura do projeto

- `App/MALDesktop`: o app da barra de menu (SwiftUI)
- `App/Widgets`: a extensão de widgets (WidgetKit)
- `App/Shared`: traduções compartilhadas entre o app e os widgets
- `Packages/MALKit`: cliente da API, sincronização, cache e textos, com testes
- `project.yml`: definição do projeto para o XcodeGen

## Licença

[MIT](LICENSE)
