# Comandos usados no dia a dia

Referência rápida dos comandos que aparecem com frequência ao trabalhar
neste projeto. Rodar tudo a partir da raiz do repo (`e:\Projeto\comprafacil`),
no PowerShell.

## Flutter

```powershell
flutter pub get                    # baixa/atualiza as dependências do pubspec.yaml
dart run build_runner build        # gera código do Drift (*.g.dart) -- rodar sempre
                                    # que mexer em lib/core/database/
flutter run                        # instala e roda no device/emulador conectado
flutter analyze                    # linter -- confere erros/avisos de código
flutter test                       # roda toda a suite de testes (test/*.dart)
flutter build apk --debug --target-platform android-arm64
                                    # gera um APK debug local (mais rápido que
                                    # esperar o CI) -- fica em
                                    # build/app/outputs/flutter-apk/app-debug.apk
flutter install                    # instala o último build no device conectado
                                    # sem precisar gerar o APK separado
```

O CI (`.github/workflows/ci.yml`) roda `analyze` + `test` a cada push e confere
se os `*.g.dart` estão atualizados. A versão do Flutter é fixa lá (3.47.1) de
propósito -- não atualizar sem revisar `pubspec.yaml` (`dependency_overrides`).

## ADB (celular via USB)

Local do executável neste PC (não está no PATH):
`C:\Users\Jucimar\AppData\Local\Android\Sdk\platform-tools\adb.exe`

```powershell
$adb = "C:\Users\Jucimar\AppData\Local\Android\Sdk\platform-tools\adb.exe"

& $adb devices -l                  # lista aparelhos conectados/autorizados
& $adb kill-server; & $adb start-server
                                    # reinicia o daemon quando o aparelho não
                                    # aparece (depois de plugar o cabo, aceitar
                                    # o popup de depuração USB no celular)
& $adb install -r caminho\app.apk  # instala/atualiza um APK no aparelho
& $adb shell run-as com.jucimar.comprafacil ls -la /data/user/0/com.jucimar.comprafacil/app_flutter/
                                    # lista a pasta privada do app (onde o
                                    # backup JSON é salvo -- inacessível por
                                    # fora sem isso)
& $adb pull /caminho/no/aparelho destino\no\pc
                                    # copia um arquivo do aparelho pro PC
```

Se `adb devices` não listar nada: conferir se apareceu o popup "Permitir
depuração USB?" no celular (tocar em Permitir), se Opções do desenvolvedor
está ativado (Configurações → Sobre o telefone → tocar 7x em "Número da
versão"), e o modo da conexão USB na barra de notificações (mudar de
"Carregando" pra "Transferência de arquivos").

## GitHub CLI (`gh`) -- acompanhar o CI

```powershell
gh run list --branch main --limit 5      # últimas execuções do CI
gh run list --workflow=ci.yml --limit 30 --json databaseId,number,conclusion,displayTitle
                                          # com o número da execução (#19 etc.)
gh run view <run-id> --log-failed        # log só dos passos que falharam
gh run watch --exit-status               # acompanha uma execução em andamento
gh run download <run-id> -n comprafacil-arm64 -D destino\
                                          # baixa o APK debug gerado pelo CI
                                          # (job apk-debug, artifact arm64)
```

## Git -- mensagem de commit com aspas/acentos

Mensagens de commit com aspas duplas quebram o `git commit -m "..."` no
PowerShell (má interpretação de argumento pelo shell). Escrever a mensagem
num arquivo e usar `-F`:

```powershell
git commit -F caminho\para\commit-msg.txt
```
