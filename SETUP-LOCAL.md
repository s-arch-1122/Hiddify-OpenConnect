# Вариант B: сборка APK на своей Linux-машине

Пошаговая инструкция к `build-local.sh`. Скрипт ничего не устанавливает сам: он
проверяет, что всё нужное уже есть, и печатает, чего не хватает
(`!! не найдено: java go flutter ANDROID_HOME`). Поэтому сначала ставим
инструменты (шаги 1–5), потом запускаем.

Проверено на требованиях самого скрипта и на официальной сборке приложения
(`.github/workflows/build-android.yml` и `Makefile` тега v5.9.15).

## На Windows: собираем в WSL2

Нативный Windows для этой сборки **не подходит**: Makefile `hiddify-core`
содержит блок `ifeq ($(OS),Windows_NT)`, который делает файл невалидным для
`make` — любая `make`-команда в ядре на Windows падает сразу с
`*** missing separator`. В этом же блоке авторы пишут «use bash in WSL».
Поэтому локальная сборка на Windows = WSL2 + Ubuntu + эта инструкция без
изменений. (Если локальная сборка не нужна — вариант A, GitHub Actions,
работает из браузера, см. `GITHUB-ACTIONS.md`.)

### 0.1. Установить WSL2 (один раз, ~10 минут)

PowerShell **от администратора**:

```powershell
wsl --install
```

Windows 10 2004+ / 11. Поставится WSL2 с Ubuntu; после перезапуска один раз
войдите в терминал «Ubuntu» и задайте имя/пароль. Проверка:

```powershell
wsl --list --verbose     # строка Ubuntu должна быть VERSION 2
```

Если WSL2 уже стоит — сразу в пункт 0.2.

### 0.2. Предварительные пакеты в Ubuntu

В терминале WSL:

```bash
sudo apt update
sudo apt install -y git curl unzip make xz-utils
```

### 0.3. Дальше — шаги 1–9 этой инструкции без изменений

JDK 17, Go 1.27.3, Android SDK + NDK, Flutter 3.38.5, окружение, запуск
`build-local.sh`. Всё, что в шагах написано для Linux, в WSL2 является Linux.

### Подводные камни WSL2

- **Каталог сборки — только в `~/`, не на `/mnt/c`.** Сборка на диске Windows
  через 9p/CIFS медленнее в разы и ругается на права; Gradle и git это не
  любят. `WORK=$HOME/hiddify-build` по умолчанию — как раз в `~/`.
- **Диск WSL2 — это виртуальный файл на C:** он растёт по мере сборки.
  Держите ~30 ГБ свободно на C: и следите за `df -h ~` (внутри WSL).
- **RAM:** WSL2 берёт до половины RAM хоста. На машине с 8 ГБ — впритык
  (нужно ≥ 8 ГБ); с 16 ГБ — спокойно. Если сборка ядра умирает с OOM:
  файл `%UserProfile%\.wslconfig` с `[wsl2] memory=12GB`, затем
  `wsl --shutdown` и повтор.
- **Передать APK на Windows-сторону:** в проводнике (Win11) —
  `\\wsl.localhost\Ubuntu\home\ВАШ_ПОЛЬЗОВАТЕЛЬ\hiddify-oc\out`;
  (Win10) — `\\wsl$\Ubuntu\home\...`; либо из PowerShell:
  `wsl cp out/*.apk /mnt/c/Users/ВАШ_ПОЛЬЗОВАТЕЛЬ/Desktop/`.
- **Проверка APK на стороне Windows** (необязательно): в build-tools есть
  Windows-бинари `apksigner` и `aapt2`; хеши — `Get-FileHash -Algorithm SHA256`.
- **Android Studio** ставить не обязательно (это путь с GUI для SDK); но если
  он у вас есть, можно сэкономить шаг 3: в SDK Manager поставить Platform 36 и
  NDK 28.2.13676358 на Windows-сторону, а в WSL использовать свой
  `~/opt/android-sdk` — иначе `sdkmanager` скачает то же самое заново, но
  автономно.

## Что нужно

| Компонент | Версия | Зачем именно эта |
|---|---|---|
| Linux x86_64 | — | ARM-хосты официально не поддерживаются сборкой Android |
| Свободно на диске | ≥ 25 ГБ | SDK + NDK ≈ 9 ГБ, Gradle и Go-модули ≈ 5 ГБ, сборка ≈ 6 ГБ |
| RAM | ≥ 8 ГБ | Gradle + `gomobile` собирает ядро под 3 ABI |
| JDK | **17** | `compileOptions`/`kotlinOptions` в `android/app/build.gradle` — 17 |
| Android SDK | `platform-tools`, `platforms;android-36` | `compileSdkVersion 36` |
| Android NDK | **28.2.13676358** | ровно `ndkVersion` в `android/app/build.gradle` |
| Go | **1.27.3** | `go 1.27.3` в `hiddify-core/go.mod` |
| Flutter | **3.38.5** | `flutter: ^3.38.5` в `pubspec.yaml`, тот же дефолт у CI |
| git, curl, unzip, make | любые свежие | клонирование, загрузки, распаковка, сборка |

## Шаг 1. JDK 17

Debian/Ubuntu:

```bash
sudo apt update && sudo apt install -y openjdk-17-jdk-headless
```

Без root (Temurin в домашний каталог):

```bash
mkdir -p ~/opt && cd ~/opt
curl -L -o jdk17.tar.gz "https://api.adoptium.net/v3/binary/latest/17/ga/linux/x64/jdk/hotspot/normal/eclipse"
tar xzf jdk17.tar.gz
ls -d ~/opt/jdk-17*        # запомните путь, он нужен в JAVA_HOME
```

## Шаг 2. Go 1.27.3

```bash
mkdir -p ~/opt && cd ~/opt
curl -L -o go.tar.gz https://go.dev/dl/go1.27.3.linux-amd64.tar.gz
mkdir -p ~/opt/go && tar -C ~/opt/go --strip-components=1 -xzf go.tar.gz
~/opt/go/bin/go version     # go version go1.27.3 linux/amd64
```

Если есть sudo и хочется системно — `sudo tar -C /usr/local -xzf go.tar.gz`, тогда
бинарь будет `/usr/local/go/bin/go`.

## Шаг 3. Android SDK и NDK

Ссылку на «Command line tools only» берите актуальную со страницы
developer.android.com/studio#command-line-tools-only (номер сборки в имени файла
меняется):

```bash
mkdir -p ~/opt/android-sdk/cmdline-tools && cd ~/opt
curl -L -o cmdtools.zip https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip
unzip -q cmdtools.zip -d ~/opt/android-sdk/cmdline-tools
mv ~/opt/android-sdk/cmdline-tools/cmdline-tools ~/opt/android-sdk/cmdline-tools/latest

export ANDROID_HOME=$HOME/opt/android-sdk
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"

yes | sdkmanager --licenses
sdkmanager "platform-tools" "platforms;android-36" "ndk;28.2.13676358"
ls "$ANDROID_HOME/ndk"      # должен быть каталог 28.2.13676358
```

`build-tools` отдельно ставить не обязательно — Gradle возьмёт ту версию, которую
требует Android Gradle Plugin, и при необходимости скачает её сам.

## Шаг 4. Flutter 3.38.5

```bash
cd ~/opt
curl -L -O https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_3.38.5-stable.tar.xz
tar xf flutter_linux_3.38.5-stable.tar.xz
export PATH="$HOME/opt/flutter/bin:$PATH"
flutter --version          # Flutter 3.38.5 • channel stable
flutter config --no-analytics
```

`flutter` — это git-репозиторий; каталог должен быть на обычной ФС, не на сетевой
шаре (иначе `pub get` будет очень медленным).

## Шаг 5. Окружение одной строкой

Создайте файл и подгружайте его в каждом новом терминале:

```bash
cat > ~/.hiddify-build-env <<'EOF'
export JAVA_HOME="$HOME/opt/jdk-17.0.13+11"          # подставьте свой путь из шага 1
export ANDROID_HOME="$HOME/opt/android-sdk"
export ANDROID_NDK_HOME="$ANDROID_HOME/ndk/28.2.13676358"
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$HOME/opt/flutter/bin:$HOME/opt/go/bin:$HOME/go/bin:$HOME/.pub-cache/bin:$PATH"
export GRADLE_OPTS="-Xmx4g"
EOF
source ~/.hiddify-build-env
```

## Шаг 6. Проверка перед запуском

```bash
for t in git curl unzip make java go flutter; do
  printf '%-8s %s\n' "$t" "$(command -v "$t" || echo ОТСУТСТВУЕТ)"
done
java -version 2>&1 | head -1
go version
flutter --version | head -1
echo "ANDROID_HOME=$ANDROID_HOME"; ls "$ANDROID_HOME/ndk"
df -h "$HOME" | tail -1
```

Ожидается: Java 17, `go1.27.3`, `Flutter 3.38.5`, каталог NDK
`28.2.13676358`, ≥ 25 ГБ свободно. Если что-то не так — скрипт всё равно
остановится на этом же месте, но лучше поправить заранее.

## Шаг 7. Запуск

```bash
cd /путь/к/hiddify-oc
chmod +x build-local.sh
./build-local.sh 2>&1 | tee build.log
```

Полезные переменные:

```bash
WORK=$HOME/hiddify-build ./build-local.sh    # куда клонировать (по умолчанию ./.build)
REF=v5.9.14 ./build-local.sh                 # другой тег
LOCAL_VERSION=1.6 ./build-local.sh           # другой наш номер сборки (по умолчанию 1.6)
SING_OPENCONNECT_VERSION= ./build-local.sh   # взять sing-openconnect из пина форка, а не из env
```

Что происходит по фазам (по строкам `==>` в логе):

| Фаза | Что делает | Время |
|---|---|---|
| Проверка инструментов | версии, наличие NDK, свободное место | секунды |
| Клонирование hiddify-app | git clone с сабмодулями, checkout тега | 2–5 мин |
| Применение патчей | `git apply` патчей приложения и конвертера; если уже применены — пропуск | секунды |
| Камуфляж ocserv | патч `hiddify-sing-box`, вендоринг пропатченного `sing-openconnect` из кэша модулей Go в `hiddify-sing-box/replace/`, строка `replace` в `hiddify-core/go.mod` | до 1 мин |
| Проверка sing-box и конвертера | `grep` по `constant/proxy.go`, `option/openconnect.go`, `go build`, `go test -run OpenConnect` | 3–6 мин |
| android-apk-install-deps | SDK-пакеты, gomobile, инструменты платформы | 5–15 мин |
| android-apk-prepare | `pub get`, `build_runner`, `slang`, предсобранное ядро и ассеты | 10–20 мин |
| Ядро из исходников | `build-android-libs` (или `make -C hiddify-core -f Makefile android`), подмена `android/app/libs/hiddify-core.aar` — с проверкой по sha256, что предсобранное ядро действительно заменено | 15–30 мин |
| Иконка Eclipse | копирование `logo/android/mipmap-*` в `app/android/app/src/main/res` и проверка, что манифест ссылается на `@mipmap/ic_launcher` | секунды |
| android-apk-release | Flutter-сборка APK, ABI-сплиты + universal | 15–25 мин |
| Сбор артефактов | раскладка имён, `SHA256SUMS` | секунды |

Итого 45–90 минут в первый раз. Повторный запуск короче: клон и патчи
пропускаются, кэши Gradle/pub остаются.

Остановиться и продолжить позже можно в любой момент — просто запустите снова с
тем же `WORK`; скрипт не перезатрёт уже применённые патчи (каждый патч проверяется
отдельно, поэтому частично применённое состояние не считается готовым).

Сменить версию на том же `WORK` тоже можно: `REF=v5.9.14 ./build-local.sh` — скрипт
сбросит дерево и сабмодули перед `checkout`, иначе git отказался бы переключать тег
поверх применённых патчей.

## Шаг 8. Что получилось

```
out/Hiddify-openconnect-arm64.apk       # почти все современные телефоны
out/Hiddify-openconnect-arm7.apk        # старые 32-битные ARM
out/Hiddify-openconnect-x86_64.apk      # эмулятор
out/Hiddify-openconnect-universal.apk   # все архитектуры
out/SHA256SUMS
out/app/...                             # те же файлы под исходными именами сборки
```

Проверка:

```bash
sha256sum -c out/SHA256SUMS
BT=$(ls -d "$ANDROID_HOME"/build-tools/* | tail -1)
"$BT"/apksigner verify --print-certs out/Hiddify-openconnect-arm64.apk
"$BT"/aapt2 dump badging out/Hiddify-openconnect-arm64.apk | head -3
```

Ожидается: подпись `CN=Android Debug` (секреты не нужны — приложение само падает
на `signingConfigs.debug`), пакет `app.hiddify.com`.

## Шаг 9. Установка и проверка фичи

```bash
adb install -r out/Hiddify-openconnect-arm64.apk
```

Пакет совпадает с официальным Hiddify, поэтому поверх официального не встанет —
сначала удалите его. Затем: скопируйте ссылку в буфер обмена и добавьте профиль
из буфера (или отсканируйте QR):

```
openconnect://user:pass@vpn.example.com:443#Имя
openconnect://user:pass@vpn.example.com:443?flavor=anyconnect&group=staff&insecure=0#Имя
```

В списке профилей должен появиться профиль с типом **OpenConnect**. Если профиль
появился — патч Dart работает; если соединение поднимается — работает и Go-часть.

Ссылка без секрета — обычный сервер, камуфляж в его конфиге выключен:

```
# 0. Минимум: адрес и учётные данные, больше ничего.
openconnect://user:pass@vpn.example.com:443#Имя

# 0a. Сертификат сервера самоподписанный:
#     insecure=1 — разрешены ненадёжные сервера.
openconnect://user:pass@vpn.example.com:443?insecure=1#Имя
```

Если на сервере включён камуфляж (`camouflage = true`), в ссылку добавляется секрет —
так же, как он входит в URL сервера. Без секрета такой сервер ответит `401` ещё до проверки
пароля, и в журнале ядра это будет выглядеть как неверный логин:

```
# 1. Секрет параметром — понятнее всего и безопасно при любых символах.
openconnect://user:pass@vpn.example.com:443?secret=СЕКРЕТ

# 2. Секрет и самоподписанный сертификат вместе.
openconnect://user:pass@vpn.example.com:443?secret=СЕКРЕТ&insecure=1

# 3. Голый ключ вместо secret= — так секрет стоит в URL сервера, https://host/?СЕКРЕТ.
openconnect://user:pass@vpn.example.com:443?СЕКРЕТ
```

Сверка с CLI, без приложения:
`echo 'ПАРОЛЬ' | openconnect --protocol=anyconnect --user=user
--passwd-on-stdin 'https://vpn.example.com/?СЕКРЕТ'` должен подключаться. `401` в журнале
ядра — не тот секрет или ссылка без него (сервер отвечает до проверки пароля);
`unknown field "camouflage_secret"` — установлен APK, собранный до патча камуфляжа.

## Если упало: симптомы и что делать

| Симптом в логе | Причина | Действие |
|---|---|---|
| `!! не найдено: java go flutter ANDROID_HOME` | нет инструмента или не в PATH | `source ~/.hiddify-build-env` |
| `go.mod requires go >= 1.27.3` | старый Go | поставить 1.27.3 (шаг 2) |
| `requires SDK version ^3.38.5` / `current Flutter SDK version is 3.x` | не тот Flutter | поставить 3.38.5 (шаг 4) |
| `Android Gradle plugin requires Java 17` / `Unsupported class file major version` | JAVA_HOME на 11 или 21 | выставить JDK 17 (шаг 1) |
| `licenses have not been accepted` | не приняты лицензии SDK | `yes \| sdkmanager --licenses` |
| `No version of NDK matched 28.2.13676358` | нет этой NDK | `sdkmanager "ndk;28.2.13676358"` |
| `Could not read from remote repository` / `clone of 'ssh://git@github.com/…' failed` | `.gitmodules` у hiddify задаёт сабмодули по SSH, ключей GitHub на машине нет | в текущем `build-local.sh` это починено (анонимный HTTPS в два прохода); если ставите руками — команды из раздела «Без скрипта» |
| `patch does not apply` / `patch failed` | не тот тег или сабмодули не на месте | `git -C .build/app status`, `git -C .build/app submodule update --init --recursive` |
| `нет каталога logo/android с иконкой` | скрипт запускается не из папки кита, либо каталог `logo` не скопирован вместе с остальными файлами | запускать `./build-local.sh` из корня кита (там, где лежат `patches/` и `logo/`) |
| `undefined: firstNonEmpty` | сабмодуль `ray2sing` на другой ревизии, патч лёг не туда | `git -C .build/app submodule update --init --recursive`, перезапуск |
| `не удалось взять sing-openconnect из кэша модулей Go` | Go не смог скачать модуль (нет сети/прокси) | `export HTTPS_PROXY=...`, `cd .build/app/hiddify-core && go mod download github.com/sagernet/sing-openconnect`, перезапуск |
| `патч sing-openconnect-camouflage не подходит к дереву из кэша` | форк стал резолвить другую версию библиотеки | `cd .build/app/hiddify-core && go list -m -f '{{.Dir}} {{.Version}}' github.com/sagernet/sing-openconnect`, пришлите вывод — пересоберу патч |
| `missing go.sum entry for module …` | граф зависимостей разошёлся сильнее ожидаемого | `cd .build/app/hiddify-core && go mod tidy`, затем перезапуск |
| `Could not resolve` / таймауты скачивания | сеть или прокси | `export HTTPS_PROXY=...` и перезапуск |
| `Java heap space` / `GC overhead` | мало heap | `export GRADLE_OPTS="-Xmx8g"` |
| `No space left on device` | мало диска | нужно ≥ 25 ГБ |
| процесс убит без сообщения (OOM) | мало RAM на сборке ядра | ≥ 8 ГБ, закрыть лишнее |

## Без скрипта, вручную

То же самое по шагам, если хочется контролировать каждый:

```bash
git clone https://github.com/hiddify/hiddify-app.git app
cd app && git checkout v5.9.15
# сабмодули заданы по SSH, ключей нет — анонимный HTTPS в два прохода
git -c url.https://github.com/.insteadOf=ssh://git@github.com/ submodule update --init --recursive || true
git -c url.https://github.com/.insteadOf=git@github.com:       submodule update --init --recursive
git apply ../patches/hiddify-app-openconnect.patch
git -C hiddify-core/ray2sing apply ../../../patches/ray2sing-openconnect.patch
# камуфляж ocserv: патч форка, вендоринг библиотеки и строка replace в главном модуле
git -C hiddify-core/hiddify-sing-box apply ../../../patches/hiddify-sing-box-camouflage.patch
# библиотека берётся из кэша модулей Go: закреплённый коммит недостижим из ветвей репозитория,
# и checkout по SHA падает с "pathspec did not match"; патч накладывается вне git-репозитория
PATCHES="$(cd ../patches && pwd)"
SRC="$(cd hiddify-core && go list -m -f '{{.Dir}}' github.com/sagernet/sing-openconnect)"
STAGE="$(mktemp -d)" && cp -r "$SRC/." "$STAGE/" && chmod -R u+w "$STAGE"
( cd "$STAGE" && git apply --ignore-whitespace "$PATCHES/sing-openconnect-camouflage.patch" )
mkdir -p hiddify-core/hiddify-sing-box/replace
cp -r "$STAGE" hiddify-core/hiddify-sing-box/replace/sing-openconnect && rm -rf "$STAGE"
echo 'replace github.com/sagernet/sing-openconnect => ./hiddify-sing-box/replace/sing-openconnect' >> hiddify-core/go.mod
make android-apk-install-deps
make android-apk-prepare CHANNEL=prod
make build-android-libs && make android-apk-release CHANNEL=prod

`CHANNEL=prod` обязателен: в Makefile приложения от него зависят точка входа
(`lib/main_prod.dart`) и ссылка на ядро (`v<core.version>` вместо `draft`). Без него
соберётся не тот вариант. В окружении его держать не нужно — и в CI нельзя:
`subosito/flutter-action` читает `CHANNEL` как канал Flutter.
```

(патчи лежат рядом с каталогом `app/`: из `app/hiddify-core/ray2sing` до них — три уровня
вверх, а в блоке камуфляжа путь считается в переменную `PATCHES`. Если цели
`build-android-libs` в теге нет, ядро собирается как
`make -C hiddify-core -f Makefile android`, а полученный `.aar` из
`hiddify-core/bin/` копируется в `android/app/libs/hiddify-core.aar`. APK появятся
в `app/build/app/outputs/flutter-apk/`).

## Чем это отличается от официального APK

Тремя вещами: членом `ProxyType.openconnect`, парсером `openconnect://` в конвертере и
поддержкой камуфляжа ocserv (поле `camouflage_secret` в опциях sing-box плюс патченная
библиотека `sing-openconnect`, которая дописывает секрет в каждый HTTP-запрос). Ядро
пересобирается из исходников, потому что предсобранный `hiddify-core.aar` из релиза не
содержит ни парсера, ни этих опций — именно поэтому шаг «ядро из исходников» обязателен.
