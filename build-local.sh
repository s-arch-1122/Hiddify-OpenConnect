#!/usr/bin/env bash
# Собирает Hiddify с поддержкой openconnect:// на своей Linux-машине — те же шаги,
# что и в .github/workflows/build-apk.yml, но без GitHub Actions. Порядок шагов и цели
# Makefile взяты из официальной сборки приложения (.github/workflows/build-android.yml
# и .github/actions/setup-flutter тега v5.9.15): android-apk-install-deps ->
# android-apk-prepare -> ядро из исходников -> android-apk-release.
#
# Нужны: git, curl, unzip, make, JDK 17, Android SDK (platform-tools), NDK 28.2.13676358,
#        Go, Flutter 3.38.5, ~20 ГБ диска и доступ в сеть.
#        Android SDK/NDK проще всего получить через sdkmanager, Flutter — через git clone
#        стабильной ветки. Скрипт сам ничего не скачивает, кроме репозитория hiddify-app:
#        он проверяет, что всё нужное уже есть, и говорит, чего нет.
#
# Использование:
#   ./build-local.sh                  # тег v5.9.15, debug-подпись, все ABI
#   REF=v5.9.14 ./build-local.sh      # другой тег
#   LOCAL_VERSION=1.6 ./build-local.sh  # другой наш номер сборки (по умолчанию 1.6)
#   WORK=$HOME/hiddify-build ./build-local.sh
#
# Результат: out/*.apk и out/SHA256SUMS (имена файлов в нём без путей, поэтому
# "sha256sum -c SHA256SUMS" работает в любой папке, куда их скачали).
#
# Тесты конвертера здесь, как и в CI, — гейт: упавший тест останавливает сборку.

set -euo pipefail

REF="${REF:-v5.9.15}"
# Наш собственный номер сборки: в приложении и в именах артефактов он идёт в
# скобках после основной версии — «5.9.15 (1.6)». Основная версия — это REF
# (тег hiddify-app), локальная — наша. В workflow то же значение лежит в env
# LOCAL_VERSION; меняется в этих двух местах.
LOCAL_VERSION="${LOCAL_VERSION:-1.6}"
# Ревизия sing-openconnect. Пусто — та, что закреплена в go.mod hiddify-sing-box;
# здесь — коммит upstream на 13 коммитов новее (см. комментарий в workflow).
# Меняете значение — локальная сборка сама перевендорит библиотеку.
SING_OPENCONNECT_VERSION="${SING_OPENCONNECT_VERSION:-89c742e0821531676bad77d32587031b117f4351}"
FLUTTER_VERSION="${FLUTTER_VERSION:-3.38.5}"
NDK_VERSION="${NDK_VERSION:-28.2.13676358}"
WORK="${WORK:-$PWD/.build}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP="$WORK/app"

say() { printf '\n==> %s\n' "$*"; }
die() { printf '\n!!  %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

say "Проверка инструментов"
missing=""
for t in git curl unzip java go flutter make; do
  have "$t" || missing="$missing $t"
done
[ -n "${ANDROID_HOME:-}${ANDROID_SDK_ROOT:-}" ] || missing="$missing ANDROID_HOME"
[ -z "$missing" ] || die "не найдено:$missing"
ANDROID_HOME="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"; export ANDROID_HOME
SDK="${ANDROID_HOME}"
[ -d "$SDK/ndk/$NDK_VERSION" ] || say "ВНИМАНИЕ: нет NDK $NDK_VERSION в $SDK/ndk — Gradle скачает свою версию или упадёт"
ANDROID_NDK_HOME="$SDK/ndk/$NDK_VERSION"
if [ -d "$ANDROID_NDK_HOME" ]; then
  export ANDROID_NDK_HOME
fi

go version
java -version 2>&1 | sed -n 1p
# sed, not "head -1": head closes the pipe early, the writer gets SIGPIPE and pipefail kills the run
fv="$(flutter --version 2>/dev/null | sed -n '1s/^Flutter \([0-9.]*\).*/\1/p')"
echo "flutter: ${fv:-?} (в ките проверено на $FLUTTER_VERSION)"
[ -z "$fv" ] || [ "$fv" = "$FLUTTER_VERSION" ] \
  || say "ВНИМАНИЕ: Flutter $fv, а шаги Makefile и Gradle проверены на $FLUTTER_VERSION"
printf 'диск: '; df -h "$WORK" 2>/dev/null | tail -1 || df -h . | tail -1

say "Клонирование hiddify-app $REF"
mkdir -p "$WORK"
if [ ! -d "$APP/.git" ]; then
  git clone https://github.com/hiddify/hiddify-app.git "$APP"
fi
git -C "$APP" fetch --tags --force
# REF=v5.9.14 на уже собранном WORK=… : в дереве лежат патчи прошлого прогона, и checkout
# падает с "Your local changes would be overwritten". Поэтому перед сменой тега дерево
# сбрасывается (патчи применяются заново ниже)
if [ -n "$(git -C "$APP" status --porcelain)" ]; then
  say "дерево $APP изменено прошлым прогоном — сбрасываю перед checkout $REF"
  git -C "$APP" reset --hard -q
  git -C "$APP" submodule foreach --recursive 'git reset --hard -q && git clean -fdq' >/dev/null
fi
git -C "$APP" checkout "$REF"
# .gitmodules у hiddify задаёт сабмодули по SSH (ssh://git@github.com/… у приложения,
# git@github.com:… у ray2sing внутри ядра), а ключей GitHub на чистой машине нет —
# обычный clone --recurse-submodules падает с "Could not read from remote repository".
# Все репозитории публичные, поэтому ставим их анонимным HTTPS, переписывая оба формата
# двумя проходами: git применяет только одно значение многозначного insteadOf из -c.
# вложенных сабмодулей много (13 только внутри hiddify-sing-box) — качаем параллельно
git -C "$APP" -c url.https://github.com/.insteadOf=ssh://git@github.com/ \
  submodule update --init --recursive --jobs 8 || true
git -C "$APP" -c url.https://github.com/.insteadOf=git@github.com: \
  submodule update --init --recursive --jobs 8
test -f "$APP/hiddify-core/go.mod" \
  && test -f "$APP/hiddify-core/ray2sing/go.mod" \
  && test -f "$APP/hiddify-core/hiddify-sing-box/go.mod" \
  || die "сабмодули не проставились (нет go.mod в hiddify-core / ray2sing / hiddify-sing-box)"
echo "коммит: $(git -C "$APP" rev-parse --short HEAD)"

say "Применение патчей"
P="$HERE/patches"
# каждый патч проверяется отдельно: прошлый прогон мог успеть применить только первый
# (например, упав на вендоринге), и общий guard по одному патчу молча пропустил бы второй
apply_once() { # $1 = репозиторий, $2 = файл патча, $3 = необязательный --directory
  local dir="${3:-}"
  if git -C "$1" apply $dir --reverse --check "$2" 2>/dev/null; then
    say "уже применён: $(basename "$2")"
    return 0
  fi
  git -C "$1" apply $dir ${APPLY_FLAGS:-} --check "$2" || die "патч $(basename "$2") не подходит к дереву $1"
  git -C "$1" apply $dir ${APPLY_FLAGS:-} "$2"
  say "применён: $(basename "$2")"
}
apply_once "$APP" "$P/hiddify-app-openconnect.patch"
apply_once "$APP/hiddify-core/ray2sing" "$P/ray2sing-openconnect.patch"
# пути в патче ядра начинаются с hiddify-core/v2/, то есть с корня репозитория app: патч
# накладывается из самого app без --directory.
# Таймаут URL-теста: 5 с по умолчанию мало OpenConnect (TLS-логин + согласование CSTP), и
# рабочий прокси записывался мёртвым. Задержка в ядре — 16-битная (monitoring.TimeoutDelay
# = 65535), поэтому maxPing её не растягивает: рычаг именно таймаут теста.
apply_once "$APP" "$P/hiddify-core-url-test-timeout.patch"
grep -qs 'URLTestTimeout: badoption.Duration(time.Second \* 20)' "$APP/hiddify-core/v2/config/builder.go" \
  || die "патч таймаута URL-теста ядра не применился"
grep -qs 'maxPing     = 65000' "$APP/hiddify-core/v2/hcore/connectivity.go" \
  || die "maxPing должен остаться 65000: провал теста — 65535, и всё выше читается как живой пинг"
test -f "$APP/hiddify-core/ray2sing/ray2sing/openconnect.go" \
  || die "после применения патчей нет ray2sing/openconnect.go"
# пороги пинга: провал теста пишется числом 65535, maxPing выше него делает мёртвый прокси
# живым. Тест кладётся патчем ядра; здесь он выполняется, если есть go (он и так нужен).
# Родные тесты v2/hcore в этом дереве не собираются (keep_top_test.go ссылается на
# hotReloadSettings, freeTCPPort, socks, profile, которых для linux нет), поэтому на время
# прогона они откладываются в сторону и возвращаются на место после него.
if command -v go >/dev/null; then
  stash="$(mktemp -d)"
  for f in "$APP"/hiddify-core/v2/hcore/*_test.go; do
    case "$f" in
      */kit_connectivity_test.go) ;;
      *) mv "$f" "$stash/" ;;
    esac
  done
  if ( cd "$APP/hiddify-core" && go test ./v2/hcore \
      -run 'TestPingLimitStaysBelowTheTimeoutSentinel' -count=1 -ldflags='-checklinkname=0' ); then
    mv "$stash"/*_test.go "$APP/hiddify-core/v2/hcore/" 2>/dev/null || true
    rmdir "$stash" 2>/dev/null || true
  else
    mv "$stash"/*_test.go "$APP/hiddify-core/v2/hcore/" 2>/dev/null || true
    rmdir "$stash" 2>/dev/null || true
    die "тест порогов пинга в hiddify-core/v2/hcore не прошёл"
  fi
fi

say "Камуфляж ocserv: патч sing-box и вендоринг sing-openconnect"
SING_BOX="$APP/hiddify-core/hiddify-sing-box"
VENDOR="$SING_BOX/replace/sing-openconnect"
if grep -qs 'CamouflageSecret' "$SING_BOX/option/openconnect.go"; then
  say "sing-box уже пропатчен, пропускаю"
else
  git -C "$SING_BOX" apply --ignore-whitespace --check "$P/hiddify-sing-box-camouflage.patch"
  git -C "$SING_BOX" apply --ignore-whitespace "$P/hiddify-sing-box-camouflage.patch"
fi
# ocserv с "camouflage = true" принимает клиента только по URL с секретом (https://host/?secret),
# а sing-openconnect запрещает query в server ("server must not contain a query or fragment").
# Поэтому берётся ровно то дерево библиотеки, которое компилирует сама сборка — из кэша модулей
# Go: закреплённый форком коммит 29757281a247 в репозитории есть, но недостижим из ветвей, и
# checkout по SHA падает с "pathspec did not match". В дерево добавляется CamouflageSecret:
# секрет подмешивается в query каждого HTTP-запроса на уровне RoundTripper внутри
# wrapHTTPTransport — через эту функцию проходят все клиенты библиотеки (аутентификация,
# host scan, pinned), тогда как сам c.httpClient запросы не отправляет.
# какую ревизию библиотеки хотим и какая уже лежит в дереве
want_rev="${SING_OPENCONNECT_VERSION:-default}"
have_rev="$(cat "$VENDOR/.kit-sing-openconnect-rev" 2>/dev/null || true)"
if [ ! -f "$VENDOR/go.mod" ] || ! grep -qs 'transport = &camouflageSecretRoundTripper' "$VENDOR/oidc.go" \
   || [ "$want_rev" != "$have_rev" ]; then
  if [ "$want_rev" != "default" ]; then
    say "sing-openconnect: запрошена ревизия $want_rev"
    ( cd "$APP/hiddify-core" && GOFLAGS=-mod=mod go get "github.com/sagernet/sing-openconnect@$want_rev" ) \
      || die "не удалось получить sing-openconnect@$want_rev (нужна сеть и Go)"
  fi
  SOURCE="$( cd "$APP/hiddify-core" && go list -m -f '{{.Dir}}' github.com/sagernet/sing-openconnect 2>/dev/null || true )"
  if [ -z "$SOURCE" ] || [ ! -f "$SOURCE/go.mod" ]; then
    ( cd "$APP/hiddify-core" && go mod download github.com/sagernet/sing-openconnect >/dev/null 2>&1 || true )
    SOURCE="$( cd "$APP/hiddify-core" && go list -m -f '{{.Dir}}' github.com/sagernet/sing-openconnect )"
  fi
  [ -n "$SOURCE" ] && [ -f "$SOURCE/go.mod" ] \
    || die "не удалось взять sing-openconnect из кэша модулей Go"
  say "источник sing-openconnect: $SOURCE"
  # патч применяется во временном каталоге ВНЕ git-репозитория: внутри чекаута git apply
  # разрешает пути относительно объемлющего репозитория, ничего не применяет и всё равно
  # возвращает 0 — так молча собирается непропатченное дерево
  STAGE="$(mktemp -d)"
  # без trap любой die ниже (патч не подошёл, маркер не найден) оставлял в /tmp полную копию
  # дерева библиотеки; в workflow такой trap есть
  trap 'rm -rf "$STAGE"' EXIT
  cp -r "$SOURCE/." "$STAGE/"
  chmod -R u+w "$STAGE"
  # hiddify-sing-box требует openconnect.PacketRearHeadroom (коммит upstream 7a7f321, есть
  # только в ветке dev), а закреплённая ревизия взята из main
  ( cd "$STAGE" && git apply --ignore-whitespace --check "$P/sing-openconnect-rear-headroom.patch" ) \
    || die "патч sing-openconnect-rear-headroom не подходит к дереву из кэша"
  ( cd "$STAGE" && git apply --ignore-whitespace "$P/sing-openconnect-rear-headroom.patch" )
  ( cd "$STAGE" && git apply --ignore-whitespace --check "$P/sing-openconnect-camouflage.patch" ) \
    || die "патч sing-openconnect-camouflage не подходит к дереву из кэша"
  ( cd "$STAGE" && git apply --ignore-whitespace "$P/sing-openconnect-camouflage.patch" )
  # секрет должен подмешиваться в wrapHTTPTransport: XMLPOST уходит через собственный клиент
  # фронтенда (frontend.authenticationClient), а не через тот, что возвращает newHTTPClient
  grep -qs 'transport = &camouflageSecretRoundTripper' "$STAGE/oidc.go" \
    || die "вендоренный sing-openconnect не пропатчен"
  if grep -qs 'camouflageSecretRoundTripper' "$STAGE/http_client.go"; then
    die "в вендоренном дереве старая (клиентская) версия патча — запросы уйдут без секрета"
  fi
  # UDP/DTLS: проба MTU шла с окном 50 мс и любую свою ошибку считала приговором каналу —
  # на мобильной сети (RTT 30-150 мс) только что поднятый DTLS закрывался сразу и поднимался
  # заново; в журнале сервера это "setting up DTLS-PSK connection" / "Client closed ...".
  ( cd "$STAGE" && git apply --ignore-whitespace --check "$P/sing-openconnect-dtls-mtu.patch" ) \
    || die "патч sing-openconnect-dtls-mtu не подходит к дереву из кэша"
  ( cd "$STAGE" && git apply --ignore-whitespace "$P/sing-openconnect-dtls-mtu.patch" )
  grep -qs 'found := false' "$STAGE/dtls_mtu.go" || die "вендоренный sing-openconnect без правки DTLS/MTU"
  # Два патча, строго в этом порядке. Первый — единственная правка поведения: без bmtu= в
  # ссылке базовый MTU берётся у ядра (IP_MTU / IPV6_MTU) вместо 1406 и никогда не больше
  # 1406. Второй — только журнал: все выходы из DTLS, числа MTU и порог IPv6 (debug).
  ( cd "$STAGE" && git apply --ignore-whitespace --check "$P/sing-openconnect-auto-mtu.patch" ) \
    || die "патч sing-openconnect-auto-mtu не подходит к дереву из кэша"
  ( cd "$STAGE" && git apply --ignore-whitespace "$P/sing-openconnect-auto-mtu.patch" )
  grep -qs 'detectEgressMTU' "$STAGE/cstp_client.go" \
    || die "вендоренный sing-openconnect без автоопределения MTU"
  ( cd "$STAGE" && git apply --ignore-whitespace --check "$P/sing-openconnect-diagnostics.patch" ) \
    || die "патч sing-openconnect-diagnostics не подходит к дереву из кэша"
  ( cd "$STAGE" && git apply --ignore-whitespace "$P/sing-openconnect-diagnostics.patch" )
  grep -qs 'DTLS channel terminated' "$STAGE/dtls_session.go" \
    || die "диагностика DTLS не вставилась"
  # те же проверки, что в CI: форматирование, go vet и тесты пакета. go нужен и так —
  # без него локальная сборка ядра не соберётся.
  if command -v gofmt >/dev/null && command -v go >/dev/null; then
    test -z "$(gofmt -l "$STAGE"/*.go)" \
      || die "gofmt нашёл неотформатированные файлы в sing-openconnect: $(gofmt -l "$STAGE"/*.go | tr '\n' ' ')"
    ( cd "$STAGE" && go vet . ) || die "go vet не прошёл в sing-openconnect"
    ( cd "$STAGE" && go test -count=1 . ) || die "тесты sing-openconnect не прошли"
  else
    say "go/gofmt не найдены — проверки sing-openconnect (gofmt, go vet, go test) пропущены"
  fi
  mkdir -p "$SING_BOX/replace"
  rm -rf "$VENDOR"
  cp -r "$STAGE" "$VENDOR"
  printf '%s\n' "$want_rev" > "$VENDOR/.kit-sing-openconnect-rev"
  rm -rf "$STAGE"
  trap - EXIT
  say "вендоренный sing-openconnect пропатчен"
fi
# replace — только в главном модуле: replace из go.mod зависимости Go не применяет, а главный
# модуль здесь hiddify-core (в нём же уже подменены ray2sing и sing-box)
if ! grep -qs 'replace github.com/sagernet/sing-openconnect' "$APP/hiddify-core/go.mod"; then
  printf '\nreplace github.com/sagernet/sing-openconnect => ./hiddify-sing-box/replace/sing-openconnect\n' >> "$APP/hiddify-core/go.mod"
fi
echo "ok: камуфляж ocserv включён в сборку"

say "Проверка: sing-box умеет openconnect, конвертер собирается и проходит тесты"
(
  cd "$APP/hiddify-core"
  version="$(go list -m -f '{{.Version}}' github.com/sagernet/sing-box 2>/dev/null || true)"
  dir="$(go list -m -f '{{.Dir}}' github.com/sagernet/sing-box)"
  echo "sing-box: ${version:-unknown} in ${dir:-<нет>}"
  # go.mod заменяет github.com/sagernet/sing-box на ./hiddify-sing-box, поэтому проверяются
  # именно файлы форка: constant/proxy.go и option/openconnect.go
  for f in constant/proxy.go option/openconnect.go; do
    [ -f "$dir/$f" ] || die "в sing-box ${version:-unknown} нет $f"
  done
  grep -qs 'TypeOpenConnect' "$dir/constant/proxy.go" \
    || die "в sing-box ${version:-unknown} нет TypeOpenConnect: тег слишком старый для этих патчей"
  grep -qs 'OpenConnectEndpointOptions' "$dir/option/openconnect.go" \
    || die "в sing-box ${version:-unknown} нет OpenConnectEndpointOptions"
  # Патченный конвертер собирается по import-path из ядра, то есть в графе зависимостей
  # hiddify-core — том же, в котором работает gomobile: там go.mod подменяет и ray2sing,
  # и sing-box, и держит те версии sing-*/sing-tun, которых ждёт форк. Сборка пакета из
  # самого модуля ray2sing не является проверкой: у него в go.mod более старые зависимости,
  # и форк против них не компилируется (readRetry.Wait, UDPEgressPoolOptions.EphemeralPorts).
  go build github.com/hiddify/ray2sing/ray2sing \
    || die "патченный конвертер не компилируется в графе зависимостей ядра"
  echo "ok: конвертер компилируется"
  # Камуфляж компилируется по-настоящему: пакет protocol/openconnect тянет за собой
  # патченные option.OpenConnectEndpointOptions, buildClientOptions и вендоренный
  # sing-openconnect с его RoundTripper. Ошибка в любом из патчей или отсутствующая
  # запись go.sum для зависимостей библиотеки валит эту проверку, а не сборку ядра
  # через полчаса.
  go build github.com/sagernet/sing-box/protocol/openconnect \
    || die "патченный стек openconnect не компилируется"
  echo "ok: стек openconnect компилируется"
  # Тест — гейт, как и в CI: он проверяет сам разбор ссылки (камуфляж, флаги, ошибки), а шаги
  # выше — только то, что патченный код компилируется. Флаг -checklinkname=0 повторяет LDFLAGS
  # ядра (hiddify-core/Makefile: "-w -s -checklinkname=0"): форк sing-box линкуется на
  # внутренние символы runtime/pprof (experimental/libbox/internal/oomprofile), без этого флага
  # тестовый бинарник не линкуется: "invalid reference to runtime/pprof.parseProcSelfMaps"
  go test -run 'OpenConnect' -count=1 -v -ldflags='-checklinkname=0' \
    github.com/hiddify/ray2sing/ray2sing \
    || die "тесты конвертера не прошли — разбор openconnect:// сломан"
)

say "Инструменты сборки платформы (android-apk-install-deps)"
(
  cd "$APP"
  export PATH="$HOME/.pub-cache/bin:$PATH"
  make android-apk-install-deps
)

say "Пакеты, сгенерённый код и предсобранное ядро (android-apk-prepare)"
(
  cd "$APP"
  export PATH="$HOME/.pub-cache/bin:$PATH"
  # CHANNEL=prod: точка входа lib/main_prod.dart и ядро из релиза v<core.version>;
  # без неё Makefile берёт lib/main.dart и качает ядро из draft
  make android-apk-prepare CHANNEL=prod
  ls -la android/app/libs
)

# Предсобранное ядро не умеет openconnect://, поэтому ядро пересобирается из пропатченного
# сабмодуля и подменяет свой файл в android/app/libs. Что подмена действительно произошла,
# проверяется по хешу: иначе зелёная сборка могла бы унести в APK предсобранное ядро.
say "Ядро из исходников поверх предсобранного"
(
  cd "$APP"
  export PATH="$HOME/go/bin:$(go env GOPATH)/bin:$HOME/.pub-cache/bin:$PATH"
  [ -f android/app/libs/hiddify-core.aar ] \
    || die "android-apk-prepare не положил предсобранное ядро — заменять нечего"
  before="$(sha256sum android/app/libs/hiddify-core.aar | cut -d' ' -f1)"
  # make -qp перечисляет цели, ничего не запуская; make -n заодно выполняет строки с
  # рекурсивным $(MAKE) и сообщает об их ошибке. Вывод идёт через переменную: "make -qp | grep -q"
  # убивает make сигналом SIGPIPE и роняет конвейер по pipefail
  make_db="$(make -qp 2>/dev/null || true)"
  if grep -q '^build-android-libs:' <<< "$make_db"; then
    make build-android-libs
  else
    say "цели build-android-libs нет, собираю ядро напрямую"
    make -C hiddify-core -f Makefile android
    # самый свежий .aar, а не первый попавшийся: bin/ переживает прошлые прогоны
    aar="$(find hiddify-core/bin -maxdepth 1 -name '*.aar' -printf '%T@ %p\n' 2>/dev/null \
      | sort -n | tail -1 | cut -d' ' -f2- || true)"
    [ -n "$aar" ] || die "ядро собралось, но свежего .aar нет в hiddify-core/bin"
    cp -v "$aar" android/app/libs/hiddify-core.aar
  fi
  after="$(sha256sum android/app/libs/hiddify-core.aar | cut -d' ' -f1)"
  [ "$before" != "$after" ] \
    || die "предсобранное ядро не заменилось: в APK уйдёт ядро без openconnect://"
  ls -la android/app/libs
  unzip -l android/app/libs/hiddify-core.aar | sed -n '1,20p'
  markers="$(unzip -p android/app/libs/hiddify-core.aar | strings | grep -c 'camouflage_secret' || true)"
  [ "${markers:-0}" -gt 0 ] \
    || die "в ядре нет camouflage_secret — каждый запрос ушёл бы без секрета"
)

say "Иконка Eclipse"
(
  SRC="$HERE/logo/android"
  DST="$APP/android/app/src/main/res"
  [ -d "$SRC" ] || die "нет каталога logo/android с иконкой"
  # исходники Flutter держат иконки в .webp в тех же mipmap-каталогах: одно имя, два формата —
  # для aapt2 это два ресурса с одним id, сборка падает с "Duplicate resources".
  # ic_launcher_foreground не трогаем: на него ссылается Kotlin
  # (BoxService.kt: R.drawable.ic_launcher_foreground — иконка уведомления сервиса),
  # наша копия лежит в drawable-nodpi
  find "$DST" \( -name 'ic_launcher.webp' -o -name 'ic_launcher_round.webp' \
    -o -name 'ic_launcher.png' -o -name 'ic_launcher_round.png' \) -delete
  find "$DST" -name 'ic_launcher*.webp' -delete
  cp -a "$SRC"/. "$DST"/
  for f in mipmap-anydpi-v26/ic_launcher.xml mipmap-anydpi-v26/ic_launcher_round.xml \
           mipmap-xxxhdpi/ic_launcher.png mipmap-xxxhdpi/ic_launcher_foreground.png \
           mipmap-xxxhdpi/ic_launcher_background.png \
           drawable-nodpi/ic_launcher_foreground.png; do
    [ -s "$DST/$f" ] || die "$f не попал в android/app/src/main/res"
  done
  grep -qs '@mipmap/ic_launcher_background' "$DST/mipmap-anydpi-v26/ic_launcher.xml" \
    || die "ic_launcher.xml — не адаптивная иконка Eclipse"
  grep -qs 'android:icon="@mipmap/ic_launcher"' "$APP/android/app/src/main/AndroidManifest.xml" \
    || die "в манифесте иконка приложения не @mipmap/ic_launcher"
  dup="$(find "$DST" -name 'ic_launcher*' | sed 's|\.[^.]*$||' | sort | uniq -d)"
  [ -z "$dup" ] || die "дубли ресурсов иконки, aapt2 их отвергнет: $dup"
  find "$DST" -name 'ic_launcher_foreground.*' -path '*/drawable*' | grep -q . \
    || die "R.drawable.ic_launcher_foreground не определён — BoxService.kt не соберётся"
  say "иконки на месте: $(find "$DST" -name 'ic_launcher*' | wc -l) файлов"
)

say "Наш номер сборки в версии приложения"
# android/app/build.gradle берёт versionName из flutterVersionName, то есть из
# version в pubspec.yaml — это ровно тег hiddify-app. Дописываем в скобках свой
# номер. pubspec не трогаем: скобки в его version недопустимы, а тут можно, и
# строка видна и в «О приложении», и в настройках Android.
(
  cd "$APP"
  gradle=android/app/build.gradle
  [ -f "$gradle" ] || die "$gradle не найден"
  want="versionName flutterVersionName + \" ($LOCAL_VERSION)\""
  if grep -Fq "$want" "$gradle"; then
    say "номер уже стоит: $want"
  else
    grep -Eq '^[[:space:]]*versionName flutterVersionName([[:space:]]|$)' "$gradle" \
      || die "в $gradle нет строки 'versionName flutterVersionName' — upstream её переписал"
    sed -i -E "s|^([[:space:]]*)versionName flutterVersionName.*\$|\1$want|" "$gradle"
    grep -Fq "$want" "$gradle" || die "versionName не пропатчился"
  fi
  grep -n 'versionName' "$gradle"
)

say "Сборка APK"
(
  cd "$APP"
  export PATH="$HOME/.pub-cache/bin:$PATH"
  make android-apk-release CHANNEL=prod
)

say "Сбор артефактов"
rm -rf "$HERE/out"; mkdir -p "$HERE/out"
apk="$APP/build/app/outputs/flutter-apk"
# ровно один файл на ABI или внятная ошибка: "cp glob файл" при двух совпадениях падает, а
# прежнее "|| say" превращало это в зелёный прогон без APK под ожидаемым именем
copy_one() { # $1 = шаблон в flutter-apk, $2 = суффикс имени, $3 = yes, если файл обязателен
  local hits=() f
  for f in "$apk"/$1; do
    if [ -f "$f" ]; then hits+=( "$f" ); fi
  done
  if [ "${#hits[@]}" -eq 1 ]; then
    cp -v "${hits[0]}" "$HERE/out/Hiddify-openconnect-$2.apk"
  elif [ "$3" = yes ]; then
    die "ожидался ровно один $1 в $apk, найдено ${#hits[@]} — APK для телефона не собран"
  else
    say "нет $2 apk (найдено ${#hits[@]}), продолжаю"
  fi
}
copy_one '*arm64-v8a*.apk' arm64 yes
copy_one '*armeabi-v7a*.apk' arm7 no
copy_one '*x86_64*.apk' x86_64 no
copy_one 'app-release.apk' universal no
# страховка: всё остальное, что собралось, раскладывается с сохранением путей
( cd "$APP" && find build -name '*.apk' -path '*release*' -print0 \
    | xargs -0 -r cp --parents -t "$HERE/out" )
# имена файлов без путей: APK и этот файл оказываются в одной папке после скачивания, и
# "sha256sum -c SHA256SUMS" должен работать там без префикса out/
( cd "$HERE/out" && sha256sum *.apk > SHA256SUMS )
test -s "$HERE/out/SHA256SUMS" || die "APK не собрались"
cat "$HERE/out/SHA256SUMS"
say "Готово. APK в $HERE/out (debug-подпись)"
