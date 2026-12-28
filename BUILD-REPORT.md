# Сборка APK Hiddify v5.9.15 + OpenConnect: статус и что осталось

## 1. Короткий ответ

**Текущее состояние (r39):** причина падения шага «The core ping limits pass their test»
найдена: не собираются родные тесты upstream в `v2/hcore`. `keep_top_test.go` ссылается на
`hotReloadSettings`, `freeTCPPort`, `socks` и `profile`, а этих хелперов в дереве для linux
нет (они в файлах под другим build-тегом) — поэтому падает сборка тестового бинарника, до
запуска тестов дело не доходит. Наш `kit_connectivity_test.go` к ним не обращается.

**Что нового в r39:** в обоих местах (шаг `verify` и `build-local.sh`) перед прогоном теста
пинга чужие `*_test.go` из `v2/hcore` откладываются в сторону, после прогона возвращаются
на место. В CI они уходят в `$RUNNER_TEMP/hcore-tests` и остаются там (раннер живёт один
запуск). Тест по-прежнему последний в `verify` и печатает причину при падении.

**Что было на r38:** сборка доходит до шага «The core ping limits pass their test»
(`verify`), и он падает на сборке пакета `hiddify-core/v2/hcore` — до этого патчи
sing-openconnect, `gofmt`, `go vet`, тесты пакета и сборка `sing-box/protocol/openconnect`
проходят. Причина падения в логе не видна: `go test` печатает её выше строки
`FAIL ... [build failed]`, а свёрнутый вид шага показывает хвост. В r38 шаг печатает строки с
причиной явно (см. ниже).

**Что нового в r38:** шаг теста пинга пишет вывод `go test` в файл и при ошибке печатает
строки с `#`, `.go:NN:`, `cannot`, `undefined`, `missing` и последние 40 строк. В r37 шаг
перенесён в конец `verify` (до него идут тесты конвертера). Оба шага в r36/r37 дали в логе
только `FAIL ... [build failed]`, сообщение компилятора в присланные фрагменты не попало.
**Что нового в r36:** hiddify-sing-box требует `openconnect.PacketRearHeadroom` (upstream
`7a7f321`, есть только в ветке dev), добавлен пятый патч
`sing-openconnect-rear-headroom.patch`; он накладывается первым в обоих джобах, в
`build-local.sh` и `make-fork.sh`.

**Состояние на r35:** сборка r14 прошла от начала до конца и выложила APK в релиз
(`openconnect-v5.9.15`): arm64 67 МБ, universal 188 МБ, `SHA256SUMS` с именами без путей.
Все новые гейты сработали: ядро из исходников реально заменило предсобранное (хеши
различаются), Dart-тест парсера прошёл, тесты конвертера прошли. Красным остался только
последний информационный шаг — в моём выражении для `gh release view --json` было поле
`prerelease`, а у `gh` оно называется `isPrerelease` (`Unknown JSON field: "prerelease"`).
На релиз и файлы это не влияет вообще: они опубликованы до этой строки. Исправлено в r15.

**Что нового в r35:** правка кода через Python убрана. Обе части (`--part auto-mtu` и
`--part diagnostics`) стали обычными патчами — `patches/sing-openconnect-auto-mtu.patch` и
`patches/sing-openconnect-diagnostics.patch`, сделанными на исходниках ревизии 89c742e0 и
накладываемыми строго в этом порядке. Скрипт `sing-openconnect-dtls-fix.py` удалён; в
workflow (оба джоба), `build-local.sh` и `fork/make-fork.sh` вместо него — `git apply`.
Проверка `grep detectEgressMTU` и `grep 'DTLS channel terminated'` остались на месте.
Идемпотентность больше не при чём: дерево каждый раз берётся чистое, а повторное наложение
невозможно.

**Что нового в r34:** первый шаг к форку. Скрипт `sing-openconnect-dtls-fix.py` разделён на две
части: `--part auto-mtu` (единственная правка, меняющая поведение — MTU из ядра) и
`--part diagnostics` (весь журнал). Без `--part` он делает обе, как раньше, поэтому сборка не
изменилась. Добавлен `fork/make-fork.sh`: клонирует upstream, накладывает правки и делает
четыре коммита (камуфляж, проба MTU, автоопределение, диагностика) с прогоном `gofmt`, `go vet`
и `go test` — готовый репозиторий, который можно запушить и держать правки коммитами.

**Что нового в r33:** проверки вместо надежды. В `verify` добавлены `gofmt -l`, `go vet` и
`go test` для пропатченного `sing-openconnect` (в нём теперь лежит `camouflage_secret_test.go`:
секрет не уходит на чужой хост, не дублируется при повторе запроса, не перекодируется, не
попадает в текст ошибки), `gofmt -l` для двух файлов конвертера и тест инвариантов пинга в
`hiddify-core/v2/hcore` (`kit_connectivity_test.go`: провал теста — это 65535, и никакой
`maxPing` выше неё не должен делать мёртвый прокси живым). Все внешние действия закреплены по
SHA коммита — у сборки есть ключ подписи и право записи в релиз. README советует
`fingerprint=` вместо `insecure=1`.

**Что нового в r32:** косметика: поле `CamouflageSecret` в `options.go` стоит без комментария
внутри блока выравнивания (комментарий ломал выравнивание, которое держит gofmt), карта
`openConnectOptionNames` в `ray2sing/openconnect.go` переписана по одному ключу на строку и
выровнена; в комментарии workflow и в разборе `GITHUB-ACTIONS.md` исправлен устаревший r30.
Поведение не меняется.

**Что нового в r31:** правка двух дефектов, которые я внёс в r30, и добор мелочей.
Блокирующее: блок 8b скрипта `sing-openconnect-dtls-fix.py` вставлял `f.client.options` в
`parseCSTPResponse`, где параметр называется `client` — сборка бы упала на компиляции
(`undefined: f`). Теперь `client.options`, и текст сообщения короче: `tunnel MTU N is below
1280` — без неверного «IPv6 is off for this session» (клиент IPv6 сам не выключает; при
MTU меньше 1280 IPv6 в туннель не помещается, и если сервер всё же выдаст адрес, подключение
упадёт с `invalid CSTP tunnel MTU`; ocserv при этом обычно отключает IPv6 сам). Текст
ошибки «unknown option» больше не печатает ни токен, ни его значение — он уходил в журнал
вместе с секретом (`?mysecret` давало `did you mean "secret"? … secret=mysecret`). В README
добавлено, что `#` и `&` в секрете не поддерживаются; исправлены «по умолчанию 1.5» в шапках
`build-local.sh` и `SETUP-LOCAL.md` и оставшиеся старые теги в `GITHUB-ACTIONS.md`.

**Что нового в r30:** разбор ревизии 1.5 со стороны, шесть находок — все проверены по
исходникам и исправлены. Критичная: `maxPing` в ядре подняли до 180000, а провал теста
пишется как `monitoring.TimeoutDelay` = **uint16 65535**; 65535 < 180000, поэтому мёртвый
прокси считался живым и статус «нет доступных прокси» был недостижим. Патч `maxPing` удалён
вовсе (файл `hiddify-core/connectivity.go` не трогаем), а нужный рычаг — `URLTestTimeout`
ядра: 20 с вместо 5. Проба MTU снова включена, диагностика переведена на уровень debug.
Секрет камуфляжа больше не декодируется и не уходит чужим хостам, запрос не мутируется,
секрет вычищается из текста ошибок; пароль не попадает в сообщение о кривой ссылке. Тег
релиза несёт номер сборки, подпись — постоянным ключом из Secrets. Номер сборки — 1.6.
Подробности — раздел 6g.

**Что нового в r29:** три вещи. (1) Номер сборки поднят до 1.5 — `5.9.15 (1.5)`.
(2) DTLS-MTU теперь определяется автоматически: перед подключением клиент спрашивает у
ядра MTU интерфейса (`getsockopt IP_MTU`) и объявляет серверу его вместо 1406 — ручной
`bmtu=` в ссылке больше не нужен, но остаётся и главнее автоопределения. (3) Библиотека
sing-openconnect обновлена до коммита upstream `89c742e0` (19.12.2026) — на 13 коммитов
новее закреплённого форком `29757281`; среди них «Fix stalled tunnel writes blocking dead
peer detection» и «Fix sessions through proxied dialers». Версия задаётся в `env`
(`SING_OPENCONNECT_VERSION`), пустое значение возвращает прежний пин.

**Что нового в r28:** нумерация версий. К основной версии (тег hiddify-app) добавлен наш
собственный номер сборки в скобках — `5.9.15 (1.3)`. Он попадает в версию самого приложения
(`versionName` в `android/app/build.gradle`), в имя артефакта и в заголовок релиза; номер
задаётся в двух местах (env workflow и `build-local.sh`), и первый шаг `verify` сверяет, что
они совпадают. Код приложения при этом не меняется: правка касается только строки версии.

**Что нового в r27:** найдена настоящая причина цикла DTLS и закрыта на стороне клиента.
Журнал приложения показал `write DTLS packet: write udp … write: message too long` — это
`EMSGSIZE`, датаграмма не влезает в MTU мобильного канала (~1280–1300). Клиент объявлял
серверу `X-CSTP-Base-MTU: 1406`, сервер отвечал data MTU 1340, и первый же крупный пакет
умирал. Теперь MTU задаётся в ссылке ключом `bmtu=` (синонимы `base_mtu`, `baseMTU`) — сервер
при этом остаётся со штатной настройкой. Подробности и арифметика — в разделе 6e.

**Что нового в r26:** те же диагностические строки пишутся уровнем `warn`, а не `info`.
По умолчанию приложение пишет от `warn` и выше, поэтому строки уровня `info` можно было
просто не увидеть в журнале — а вся диагностика r25 держится на них. Логика и набор строк не
изменились, проба MTU тогда оставалась отключённой (в r30 включена снова).

**Что нового в r25:** диагностика DTLS. Правка пробы MTU (r24) цикл не убрала — значит причина
в другом месте, и дальше гадать нельзя. Сервер не различает причины `close_notify`: он пишет
одну строку `Client closed DTLS session gracefully` и при ошибке чтения из UDP-сокета, и при
ошибке записи, и при истечении DPD, и при штатном закрытии со стороны CSTP. Добавлено
логирование всех четырёх точек выхода в лог ядра приложения, плюс строка о старте канала и
результате пробы MTU. Правка только логирует, поведение не меняет. Подробности — в разделе 6d.

**Что нового в r24:** правка DTLS в вендоренном `sing-openconnect`. Проба MTU шла с окном
ожидания эха 50 мс и любую свою ошибку возвращала в `Start()`, тот закрывал только что
поднятый DTLS-канал — на мобильной сети с RTT 30–150 мс канал жил 0–17 секунд и поднимался
заново (в журнале сервера пара `setting up DTLS-PSK connection` / `Client closed DTLS session
gracefully`). Окно поднято до 200 мс, повторов 3, ошибка пробы больше не закрывает канал, а
«ни одна проба не прошла» отдаёт 0 (MTU остаётся серверным) вместо заниженного минимума.
Подробности — в разделе 6c. Предыдущее изменение (r23): иконка перестала ломать Kotlin. Прогон r22 дошёл до
`compileReleaseKotlin` и упал на двух строках:

```
BoxService.kt:467:65 Unresolved reference 'ic_launcher_foreground'
BoxService.kt:468:18 Unresolved reference 'setCategory'
```

`BoxService.kt` ставит `setSmallIcon(R.drawable.ic_launcher_foreground)` — иконку уведомления
о работе сервиса. У Flutter этот символ давал `drawable-*/ic_launcher_foreground.webp`, а шаг
r22 удалял все `ic_launcher*` из `drawable*` (это было нужно, чтобы aapt2 не видел дублей) — и
снёс иконку уведомления. `setCategory` падал следом: в цепочке `.setSmallIcon(…).setCategory(…)`
тип `builder` выводится из первого вызова, и после ошибки в нём второй тоже «не найден».
В r23 в `logo/android` появился `drawable-nodpi/ic_launcher_foreground.png` (значок кнопки
питания как плотный силуэт — так его видно в штрихкоде статуса), удаляются только
`ic_launcher`/`ic_launcher_round` в mipmap, а шаг дополнительно падает сам, если
`R.drawable.ic_launcher_foreground` окажется не определён.

**Что было в r22:** иконка больше не ломает сборку APK. Прогон r21 дошёл до Gradle и упал
через пять минут на `assembleRelease` с `Duplicate resources`: у Flutter иконки лежат в
`.webp` (`ic_launcher.webp`, `ic_launcher_round.webp`) в тех же `mipmap-*`, где мои `.png`, и
для aapt2 это два разных файла с одним именем ресурса в одном каталоге. В r22 старые `.webp`
(и `drawable`-вариант) удаляются перед копированием, а шаг дополнительно падает сам, если
такое имя встретится дважды в одном каталоге — чтобы не терять ещё пять минут Gradle.

**Что было в r21:** правка `maxPing` больше не зависит от соседних строк вообще. Ваш лог
r20 показал главное: `maxPing     = 65000` в настоящем файле стоит на **115-й** строке, а
`connectivity.go` — двести с лишним строк, тогда как я строил хунки вокруг начала файла. В r21
этот хунк записан **без контекста** (`@@ -115 +115,3 @@`, только сама строка) и применяется
с `--unidiff-zero`: git находит строку по её собственному тексту и сдвигает хунк по смещению.
Проверено на скачанном из upstream файле, в том числе со сдвигом на 5 и на 1 строку —
`Hunk #1 succeeded at 116 (offset 1 line)`, оба файла `Applied patch … cleanly`, маркеры
`maxPing     = 180000` и `IdleTimeout:    badoption.Duration(time.Hour)` на месте.
Хунк `builder.go` остаётся с контекстом: там значение стоит среди соседних полей, и контекст
как раз полезен.

**Что было в r20:** шаг печатал путь к патчу, его sha256 и строки с `maxPing` из рабочего
дерева — именно этот вывод и назвал причину.

**Что было в r19:** патч ядра приведён в соответствие с настоящим исходником
`hiddify-core` @ `b736fe99` — переписаны оба хунка (текст комментария, соседние строки
`const`, отступ и окружение блока `MonitoringOptions`, длины хунков). Прогон r18 падал
именно здесь, с `patch does not apply`. Подробности и таблица расхождений — раздел 6a.

**Что было в r18:** исправлено падение прогона r17 на применении патча ядра
(`error: hiddify-core/v2/hcore/connectivity.go: No such file or directory`). Причина —
`git apply --directory=hiddify-core`, запущенный из каталога `app/hiddify-core`: git склеивает
префиксы и ищет `app/hiddify-core/hiddify-core/v2/hcore/…`. Пути в патче приведены к корню
репозитория, применение идёт из `app` без `--directory`; заодно исправлен неверно
посчитанный заголовок второго хунка. Иконка и всё остальное из r17 на месте.

**Что было в r17:** иконка приложения. По вашему выбору (вариант 1, Eclipse) в кит
добавлен каталог `logo/android` — полный набор ресурсов Android: `mipmap-mdpi…xxxhdpi`
с `ic_launcher.png`, `ic_launcher_round.png`, `ic_launcher_background.png`,
`ic_launcher_foreground.png` и адаптивные `mipmap-anydpi-v26/ic_launcher.xml` /
`ic_launcher_round.xml`. Новый шаг сборки копирует их в `app/android/app/src/main/res`
и проверяет, что манифест действительно ссылается на `@mipmap/ic_launcher`. Патчи,
ядро и камуфляж не менялись: правка только в ресурсах и одном новом шаге.
Подробности и почему копирование, а не патч — раздел 6b.

**Что было в r16** (по разбору исходников v5.9.15, раздел «Индикатор состояния»): цвет
кнопки берётся только из двух значений темы — `idleColor 0xFF4A4D8B` и
`connectedColor 0xFF44A334`, — и зелёный ставится **исключительно** статусу `Connected`.
Этот статус ядро выводит из замеров задержки, а замеры прекращаются, когда через прокси
три интервала подряд ничего не проходило, и «живой» замер старше 65 с считается таймаутом.
На ocserv с его TLS-логином и CSTP-согласованием это давало ровно ваши два симптома.
r16 правит именно эти два числа в ядре (порог 65 с → 180 с, простой 3×интервал → час).
Приложение и патчи камуфляжа не менялись.

Камуфляж ocserv работает — в логе ядра запрос уходит как
`Post "https://<сервер>:443?<секрет>"`, сервер отвечает, туннель поднимается (в логе
ядра дошло до `DTLS unavailable; retrying while CSTP remains active`). Первая версия
патча (r10) оборачивала не тот HTTP-клиент, поэтому секрет не дописывался; в r11 обёртка
перенесена в `wrapHTTPTransport` — единственную точку, через которую проходят все клиенты
библиотеки, включая тот, которым уходит XMLPOST.

Что было починено в r14 (подробно — раздел «Аудит кита: что нашлось и что исправлено»):
шаг публикации релиза падал **после** успешной загрузки файлов, файл `SHA256SUMS` не
проверялся на другой машине, ничто не подтверждало, что в APK попало пересобранное ядро
(а не предсобранное, без `openconnect://`), и Dart-тест патча не исполнялся ни разу.
Код ядра и сами патчи (ray2sing, sing-box, sing-openconnect) в r14 и r15 **не менялись**;
в r16 в ядро добавлен один патч из двух правок (`hiddify-core-ping-threshold.patch`; в r30 он удалён — см. раздел 6g).

**Что нужно от вас:** APK можно ставить уже сейчас — он лежит в релизе
`openconnect-v5.9.15` вашего репозитория. Прогон r24 нужен, чтобы получить APK с честным
индикатором (из r16), с иконкой Eclipse (r17) и с работающим UDP/DTLS (r24); в логе первого
шага должно быть `workflow revision r24`.
Сервер с самоподписанным сертификатом проверяется тем же APK: в ссылку добавляется
`&insecure=1` (раздел про сертификат в `GITHUB-ACTIONS.md`).

**APK здесь не собран, и собрать его в этой среде по-прежнему нельзя.** Сети нет,
инструментов сборки нет. Вариант «дать среде доступ к github.com / pub.dev /
dl.google.com» **не сработал** — замер сейчас:

| Проверка | Результат |
|---|---|
| `curl` → `raw.githubusercontent.com` (8 с) | таймаут, код 124 |
| `curl` → `pub.dev` (8 с) | таймаут, код 124 |
| `curl` → `dl.google.com` (8 с) | таймаут, код 124 |
| DNS | работает (`github.com` → 140.82.121.3) |
| `java`, `javac`, `gradle` | отсутствуют |
| `go`, `flutter`, `dart` | отсутствуют |
| `sdkmanager`, `adb`, `aapt2`, `apksigner` | отсутствуют, кэшей SDK/NDK на диске нет |
| `docker`, `podman` | отсутствуют |
| `node`, `python3`, `git` | есть |

Открыть сеть изнутри я не могу — это настройка инфраструктуры, а не то, что
меняется из сессии. Пока её не включат (или пока сборка не пойдёт по варианту A
или B из раздела 7), APK не появится.

**Что сделано вместо этого:** рецепт доведён до состояния «сборка либо проходит,
либо падает быстро и с понятной причиной», а все места, где патчи могли разойтись
с тегом, **проверены по исходникам upstream** — не на глаз, а сверкой хешей
git-объектов и чтением конкретных файлов. Результат в разделе 3–4: ни одного
блокирующего расхождения не осталось.

## 2. Что во вложении

Не приложение, а рецепт сборки: `README.md`, `BUILD-REPORT.md`, `GITHUB-ACTIONS.md`,
`SETUP-LOCAL.md`, `build-local.sh`, workflow `.github/workflows/build-apk.yml`, четыре
патча в `patches/` и каталог `logo/` с иконкой Eclipse (готовые ресурсы Android в
`logo/android/`, раздел 6b).

- `patches/hiddify-app-openconnect.patch` — три файла Dart: член
  `openconnect("OpenConnect")` в enum `ProxyType` и распознавание схемы
  `openconnect://` при импорте ссылки (+ 2 теста).
- `patches/ray2sing-openconnect.patch` — новый `ray2sing/openconnect.go` (разбор
  `openconnect://` в endpoint sing-box, включая камуфляж ocserv), регистрация парсера в
  `endpointParsers` и Go-тесты рядом.
- `patches/hiddify-sing-box-camouflage.patch` — поле `CamouflageSecret`
  (`camouflage_secret`) в `option.OpenConnectEndpointOptions` и передача его в
  `openconnect.ClientOptions` (см. раздел 5, «Камуфляж ocserv»).
- `patches/sing-openconnect-camouflage.patch` — `CamouflageSecret` в `ClientOptions` и
  `RoundTripper`, который дописывает секрет в query каждого HTTP-запроса; ставится он внутри
  `wrapHTTPTransport`, через который проходят все HTTP-клиенты библиотеки.

Регистрация именно в `endpointParsers`, а не в `configTypes` — правильный выбор:
openconnect в sing-box 1.13 — это endpoint, а не outbound.

## 3. Что проверено по upstream (с доказательствами)

Все значения ниже — **прочитанные из исходников**, а не выведенные рассуждением.
Пины сабмодулей у тега `v5.9.15`: `hiddify-core` @ `b736fe99`, `hiddify-sing-box`
@ `a26e58b3`, `ray2sing` @ `79ec5633`.

| Что нужно патчу | Что в исходниках | Вердикт |
|---|---|---|
| `C.TypeOpenConnect` | `hiddify-sing-box/constant/proxy.go`: `TypeOpenConnect = "openconnect"`, плюс `case TypeOpenConnect: return "OpenConnect"` в `ProxyDisplayName` | есть |
| `T.OpenConnectEndpointOptions` | `hiddify-sing-box/option/openconnect.go`: `Server`, `Flavor` (anyconnect/gp/fortinet/f5/pulse/nc), `Username`, `Password`, `AuthGroup`, `Cookie`, `ReportedOS`, `UserAgent`, `LocalHostname`, `NoUDP`, `PFS`, `IPv6Disabled`, `MTU uint32`, `TLS` | все поля, которые трогает патч, есть |
| `T.Endpoint{Type,Tag,Options}` и `Options.Endpoints` | `option/endpoint.go`; и `ray2sing/test.go`: `comparableOptions{Outbounds []T.Outbound; Endpoints []T.Endpoint}` | есть |
| `endpointParsers` и разбиение ссылок | `ray2sing/spliter.go` строит регулярку из `configTypes`, `endpointParsers`, `xrayConfigTypes` | карта существует, схема попадёт в разбор |
| `firstNonEmpty(...string) string` | `ray2sing/openvpn.go`, последняя функция файла: `func firstNonEmpty(values ...string) string` | сигнатура совпадает с 6 вызовами патча |
| имя `ray2sing/openconnect.go` свободно | полный список файлов пакета на пине (46 файлов, `aether.go`…`xrayvmess.go`) — `openconnect.go` нет | коллизии нет |
| Go-модуль конвертера отдельный | `hiddify-core/go.mod`: `replace github.com/hiddify/ray2sing => ./ray2sing` и `replace github.com/sagernet/sing-box => ./hiddify-sing-box` | патч правит именно то, что собирается |
| Версия Go | `hiddify-core/go.mod`: `go 1.27.3` | `setup-go` берёт её из файла |
| Реализация протокола | в `go.mod` есть `github.com/sagernet/sing-openconnect` (indirect) | endpoint не заглушка |
| NDK | `android/app/build.gradle`: `ndkVersion "28.2.13676358"` | совпадает с версией, которую ставит workflow |
| Подпись | там же: без `key.properties` → `signingConfig signingConfigs.debug` | APK будет debug-подписан без секретов |
| Пакет и ABI | `applicationId "app.hiddify.com"`, `compileSdk 36`, `targetSdk 36`, splits `x86_64`/`armeabi-v7a`/`arm64-v8a` + `universalApk true` | имена APK и предупреждение «удалите официальный Hiddify» верны |
| Версия Flutter | `pubspec.yaml`: `flutter: ^3.38.5`; дефолт официального CI-экшена — `3.38.5` | совпадает |
| Процедура сборки | `.github/workflows/build-android.yml` + `.github/actions/setup-flutter/action.yml` тега: `make android-apk-install-deps` → `make android-apk-prepare` → `make android-apk-release`; `Makefile`: `android-apk-prepare: android-prepare`, `android-prepare: common-prepare android-libs`, `common-prepare: get gen translate` | workflow повторяет официальную последовательность |

## 4. Патчи применяются — это доказано, а не предположено

В заголовках `git diff` у каждого файла стоит `index <старый>..<новый>` — это
blob-хеши. Сверка с реальными объектами тега:

| Файл | `index` в патче | реальный blob | итог |
|---|---|---|---|
| `lib/features/profile/data/profile_parser.dart` | `ae0ac4e..25b45a8` | `ae0ac4ece5ed0f6f0710c5086504132af2a53ff9` | совпал |
| `lib/singbox/model/singbox_proxy_type.dart` | `c9be919..309a530` | `c9be91960d535608986ee564d6bec57734c15971` | совпал |
| `ray2sing/convert.go` | `4d0e891..53508af` | `4d0e891…` | совпал |

Совпадение blob-хеша означает: контекст патча (и каждая строка «до») буквально
тот же, что в теге. `git apply` на таком контексте не может «не найти» место.
Четвёртый файл, `profile_parser_test.dart` (`e33e129`), проверен тем же способом
ранее.

## 5. Риски: что было и что стало

| Риск из прошлой версии отчёта | Статус |
|---|---|
| 1. В завендоренном sing-box нет openconnect | **закрыт**: `constant/proxy.go`, `option/openconnect.go` на месте |
| 2. `firstNonEmpty` не определена | **закрыт**: есть в `openvpn.go`, сигнатура `...string` |
| 3. Исчерпывающий `switch` по `ProxyType` в Dart | **снижен до малого**: UI прокси в этой версии работает со строковым `type` (`proxy_type_label.dart` принимает `String`, `proxy_entity.dart` переключается по статусам), в `lib/singbox/model/` только модели. Полного грепа по дереву без сети не сделать, но полная компиляция приложения всё равно произойдёт на шаге `make android-apk-release` — если такой `switch` есть, сборка упадёт через 10–15 минут с именем файла и строкой |
| 4. Версия Flutter не та | **закрыт**: `^3.38.5` в pubspec, тот же дефолт у официального CI |
| 5. Расхождение версии NDK | **закрыт**: `ndkVersion "28.2.13676358"` = устанавливаемая |
| 6. Место на диске runner | **остаётся**, но это ровно та же нагрузка, что у официальной сборки; в логах `df -h` до и после каждого тяжёлого шага |
| 7. Косметика (`CHANNEL`, перезапись APK) | **устранён**: `CHANNEL: prod` реально используется Makefile (`lib/main_prod.dart`), APK-имена уникальны, рядом `SHA256SUMS` |

Новый, честно названный риск: `go 1.27.3` — если этой версии ещё нет в источнике,
откуда `setup-go` её качает, job упадёт на первой минуте с внятным сообщением.
Это дешёвый отказ, не «час и красный крест».

### Инцидент: первый реальный прогон CI (исправлено)

Пользователь загрузил папку в репозиторий и запустил workflow. `Verify the patches`
упал с пятью аннотациями, среди них:

```
clone of 'ssh://git@github.com/hiddify/hiddify-core' into submodule path
'/home/runner/work/hiddify-openconnect/hiddify-openconnect/app/hiddify-core' failed
Could not read from remote repository.
```

Причина — не в патчах, а в способе доставки сабмодулей. Напечатанное содержимое
`.gitmodules` тега `v5.9.15` (коммит `365a2f56`) у hiddify-app:

```
[submodule "hiddify-core"]
	url = ssh://git@github.com/hiddify/hiddify-core
```

и внутри hiddify-core (`b736fe99`):

```
[submodule "hiddify-sing-box"]  url = https://github.com/hiddify/hiddify-sing-box
[submodule "ray2sing"]          url = git@github.com:hiddify/ray2sing.git
```

то есть два разных SSH-формата плюс один обычный HTTPS. `actions/checkout` в v6 по
умолчанию сам инициализирует сабмодули (`submodules: true`), а ключей GitHub у
раннера нет — отсюда «Could not read from remote repository». Тот же дефект был в
`build-local.sh` (`git clone --recurse-submodules`), то есть сборка падала бы и на
машине пользователя.

Всё поведение проверено на локальном fixture-репозитории с теми же двумя
SSH-форматами (сеть для теста не нужна, удалённые репозитории — локальные file://):

| Проверка | Результат |
|---|---|
| как в CI, без переписывания | `fatal: clone of 'ssh://git@github.com/hiddify/hiddify-core' … failed` — текст совпадает с аннотациями CI |
| два `-c url.…insteadOf` в одной команде | применяется только одно значение, alias не суммируются |
| два алиаса через `GIT_CONFIG_COUNT`/`KEY_N`/`VALUE_N` | то же: срабатывает одно значение |
| один алиас `-c url.https://github.com/.insteadOf=ssh://git@github.com/` | сабмодуль вставлен на нужный коммит |
| два прохода `submodule update` с разными алиасами | оба сабмодуля на пинах (`rev-parse` совпал с коммитами удалённых репозиториев) |
| повтор обоих проходов | коды `0 0` — идемпотентно |

Исправление: в workflow (`submodules: false` у checkout + новый шаг
`Fetch the submodules over anonymous HTTPS` в обоих job-ах) и в `build-local.sh` —
анонимный HTTPS в два прохода с проверкой, что `go.mod` есть в `hiddify-core`,
`ray2sing` и `hiddify-sing-box`. `--recurse-submodules` больше не используется
нигде. Для GitHub Actions важно: после обновления файла нужен **новый** запуск —
`Re-run failed jobs` берёт старый коммит workflow и повторил бы ту же ошибку.

### Инцидент: проверка конвертера гонялась не в том модуле (исправлено)

Дальше CI-прогоны упирались в шаг с тестами конвертера. Сначала лог показывал
`main module (github.com/hiddify/hiddify-core) does not contain package
github.com/hiddify/hiddify-core/ray2sing`: `ray2sing` — отдельный Go-модуль внутри
hiddify-core (свой `go.mod` + `replace github.com/hiddify/ray2sing => ./ray2sing`),
а вложенные модули по определению не входят в множество пакетов родительского.
Переход в каталог модуля (`cd app/hiddify-core/ray2sing`) эту ошибку снял, но
вскрыл следующую:

```
# github.com/sagernet/sing-box/protocol/bridge
../hiddify-sing-box/protocol/bridge/backend_linux.go:326:4: not enough arguments in call to readRetry.Wait
	have ()
	want (error)
# github.com/sagernet/sing-box/transport/wireguard
../hiddify-sing-box/transport/wireguard/endpoint.go:170:22: egressPoolOptions.EphemeralPorts undefined
	(type "github.com/sagernet/sing-tun".UDPEgressPoolOptions has no field or method EphemeralPorts)
```

Это не дефект патчей: ошибки — внутри самого форка `hiddify-sing-box`. Причина в
контексте сборки. `go build` из каталога модуля `ray2sing` считает граф
зависимостей по **его** `go.mod`, а там более старые `sing`/`sing-tun`, чем те,
против которых собран форк. Ядро же (`hiddify-core`) подменяет и
`github.com/hiddify/ray2sing`, и `github.com/sagernet/sing-box`, и держит те
версии `sing-*`, которых форк ждёт, — именно в этом графе работает `gomobile`.

Исправление: пакет собирается по import-path из каталога ядра —
`go build github.com/hiddify/ray2sing/ray2sing` (и `go test` по тому же пути как
диагностика). Это тот же граф, что и в job `build`, поэтому проверка теперь
что-то доказывает. Наблюдение общего порядка: `go build ./ray2sing/` из
`hiddify-core` невозможен (вложенный модуль), а из `ray2sing` — бессмыслен
(чужой граф зависимостей).

Третий раунд дал ещё один факт: сборка пакета проходит (`ok: the patched converter
compiles`), а падает линковка **тестового** бинарника:

```
link: github.com/sagernet/sing-box/experimental/libbox/internal/oomprofile:
      invalid reference to runtime/pprof.parseProcSelfMaps
```

`experimental/libbox/internal/oomprofile/linkname.go` (форк `hiddify-sing-box`
`a26e58b3`, файл под `//go:build darwin || linux || windows` — Android тоже подпадает)
тянет символы `runtime/pprof` через `//go:linkname`, а Go с 1.23 проверяет такие
ссылки. Официальная сборка это учитывает: в `hiddify-core/Makefile` (revision
`b736fe99`) `LDFLAGS=-w -s -checklinkname=0 -buildid= …`, и цель `android` передаёт
их в `gomobile bind`. Поэтому у сборки APK этой проблемы нет — она была только у
моего `go test`, к которому я эти флаги не добавил. Теперь тест запускается как
`go test -ldflags='-checklinkname=0' …` и стал гейтом: упавший тест останавливает и CI,
и `build-local.sh`.

Отдельно про доставку правок: три одинаковых падения подряд объяснялись не кодом,
а тем, что запускался **старый коммит** файла. `Re-run all jobs` / `Re-run failed
jobs` перезапускают тот же коммит workflow, поэтому новый текст шага не
исполняется. Признак виден прямо в логе: GitHub печатает исполняемый скрипт шага,
и там оставалось `cd app/hiddify-core`. Для проверки актуальности в файл добавлен
первый шаг `Workflow revision` — сейчас он печатает `workflow revision r16 …`; если в
логе другая цифра или строки нет, исполняется старая копия файла. Новый файл
подхватывает только **Run workflow**, а не Re-run.

Второе недоразумение того же рода — поле `ref` в форме запуска. Оно про версию
**оригинального** `hiddify/hiddify-app` (`v5.9.15`), а не про ветку вашего репозитория:
своя ветка (`v5.9.15_OpenConnect` и подобные) приводит к трём ретраям `git fetch` внутри
`actions/checkout` и к непонятному `The process '/usr/bin/git' failed with exit code 1`.
Ваши патчи и так берутся из вашего репозитория — отдельная ветка для сборки не нужна.
Теперь перед чекаутом стоит шаг `The requested ref exists upstream`, который отвечает на
это прямо и печатает список последних тегов upstream.

### Инцидент: `CHANNEL` оказался занят дважды (исправлено)

Job `build` упал сразу на установке Flutter:

```
Unable to determine Flutter version for channel: prod version: 3.38.5 architecture: x64
```

Причина — конфликт имён. В Makefile приложения (`365a2f56`) `CHANNEL` — переменная
сборки:

```
ifeq ($(CHANNEL),prod)
	TARGET=lib/main_prod.dart
	CORE_URL=https://github.com/hiddify/hiddify-core/releases/download/v$(core.version)
```

а `subosito/flutter-action` трактует `CHANNEL` из окружения как канал Flutter
(`stable`/`beta`/`master`). Я положил `CHANNEL: prod` в общий `env` workflow, и
экшен попытался искать Flutter-релиз в канале `prod`. У upstream той же переменной
нет в окружении шагов установки Flutter: в `.github/actions/setup-flutter/action.yml`
сначала идёт `uses: subosito/flutter-action@fd55f4c5… # v2.21.0`
(`flutter-version: 3.38.5`, `channel: stable`, `cache: true`), и только потом
`make "$PLATFORM-install-deps"` и `make "$PLATFORM-prepare"`.

Исправление в двух местах: `CHANNEL` убран из `env` и передаётся строго в командной
строке (`make android-apk-prepare CHANNEL=prod`, `make android-apk-release CHANNEL=prod`
— в `build-local.sh` и в «Без скрипта» тоже), а экшен запинен на тот же коммит, что у
upstream, вместо плавающего ` @v2` (он тянет 2.4x, где `setup.sh` и читает `$CHANNEL`).
Побочный выигрыш: без `CHANNEL=prod` собирался бы не тот вариант — точка входа
`lib/main.dart` и ядро из релиза `draft`.

### Камуфляж ocserv: почему понадобился третий патч

Сервер с `camouflage = true` в `ocserv.conf` принимает клиента только по URL с секретом
(`https://vpn.example.com/?<секрет>`), иначе отвечает ошибкой ещё до аутентификации.
CLI `openconnect` это умеет — адрес передаётся целиком, секрет остаётся в query.

В собранном APK так не получалось: `sing-openconnect` (библиотека, через которую sing-box
говорит по AnyConnect) в `http_client.go` проверяет адрес сервера и отклоняет его, если в нём
есть query или fragment:

```go
if serverURL.RawQuery != "" || serverURL.Fragment != "" {
    return nil, E.New("server must not contain a query or fragment")
}
```

Проверено в двух версиях: `main` и ровно в том коммите, который резолвит форк
(`29757281a247`, `github.com/sagernet/sing-openconnect v0.1.1-0.20260929151226-29757281a247`,
подключён без `replace`). То есть `?secret` физически не мог уйти на сервер — дело не в
сервере и не в формате ссылки.

Решение — три согласованных изменения:

| Что | Файл | Изменение |
|---|---|---|
| конвертер ссылки | `patches/ray2sing-openconnect.patch` | `secret=` / `camouflage=` / `camouflage_secret=`, а также голый ключ в query (`?СЕКРЕТ`) — как в URL ocserv |
| опции и клиент sing-box | `patches/hiddify-sing-box-camouflage.patch` | поле `CamouflageSecret` (`json:"camouflage_secret"`) в `option.OpenConnectEndpointOptions` и передача в `openconnect.ClientOptions`; поле server остаётся без query |
| библиотека | `patches/sing-openconnect-camouflage.patch` | в `ClientOptions` появляется `CamouflageSecret`, а `wrapHTTPTransport` оборачивает transport в `RoundTripper`, который дописывает секрет в query **каждого** запроса (первый POST, формы, повторная аутентификация) |

Почему RoundTripper, а не query прямо в `Server`: `parseServerURL` проверяет `Server` на
входе, и разрешать там query — значит пустить секрет в конфиг, логи и экспорт профиля.
Обёртка transport оставляет `Server` чистым: секрет живёт только в памяти клиента.

Почему обёртка ставится в `wrapHTTPTransport`, а не в `newHTTPClient` (так было в первой
версии патча, и это была ошибка — см. «Инцидент: секрет не доходил до сервера»):
`c.httpClient` в этой библиотеке запросы **не отправляет**, он лишь шаблон — общий
`*http.Transport` и cookie-jar. Отправляют производные клиенты, каждый свой:

```go
// anyconnect_auth.go, newAnyConnectFrontend — через этот клиент уходит XMLPOST
authenticationClient := &http.Client{
    Transport: client.wrapHTTPTransport(client.httpTransport),
    Jar:       client.httpClient.Jar,
    CheckRedirect: func(_ *http.Request, _ []*http.Request) error { return http.ErrUseLastResponse },
}
```

`wrapHTTPTransport` (файл `oidc.go`) — единственная общая точка у `newHTTPClient`,
`newAnyConnectFrontend`, `newPinnedHTTPClient` и клиента host scan. Поэтому одна правка там
покрывает все пути, и секрет попадает и в XMLPOST, и в формы, и в повторную аутентификацию:

```go
func (c *Client) wrapHTTPTransport(transport http.RoundTripper) http.RoundTripper {
	if c.options.CamouflageSecret != "" {
		transport = &camouflageSecretRoundTripper{base: transport, secret: c.options.CamouflageSecret}
	}
	if c.options.Token == nil || c.options.Token.Mode != TokenModeOIDC {
		return transport
	}
	return &oidcBearerRoundTripper{base: transport, token: c.options.Token.Secret}
}
```

Вендоринг: пропатченное дерево библиотеки кладётся в
`hiddify-sing-box/replace/sing-openconnect` и подключается через `replace`. Директива
добавлена в `hiddify-core/go.mod`, а не в go.mod форка: Go применяет `replace` только
главного модуля, а главный здесь `hiddify-core` (в нём уже подменены `ray2sing` и
`sing-box`). Версии зависимостей библиотеки при этом не меняются — MVS выбирает те же
версии, что и до замены, поэтому правка `go.sum` не требуется.

Источник дерева — **кэш модулей Go** (`go list -m -f '{{.Dir}}' github.com/sagernet/sing-openconnect`),
а не `git clone`. Причина: коммит `29757281a247`, который закреплён в `go.mod` форка, в
репозитории существует, но недостижим из ветвей (осиротевшая ветка после переписывания
истории), и `git clone` + `git checkout 29757281a247` падает с
`error: pathspec '29757281a247' did not match any file(s) known to git`. Кэш модулей даёт
ровно то дерево, которое компилирует сама сборка, и не зависит от состояния ветвей.

Две ловушки, найденные при проверке шага (обе молчаливые, поэтому в шагах стоят проверки):

- `git apply -w` не существует: `-w` — сокращение `--ignore-whitespace` у `git diff`, а не
  у `git apply`; команда падает с `unknown switch 'w'`. Используется длинная форма.
- `git apply` внутри подкаталога git-репозитория (а вендоренный каталог лежит внутри сабмодуля
  `hiddify-sing-box`) разрешает пути относительно объемлющего репозитория, не применяет
  ничего и всё равно возвращает 0. Поэтому патч накладывается в промежуточном каталоге
  `mktemp -d` вне репозитория, а результат проверяется `grep`-ом перед копированием на место.

Что стоит знать:

- Если форк обновят на другую версию `sing-openconnect`, патч может разойтись с новым
  кодом. Молча это не пройдёт: шаг вендоринга накладывает патч с `--check` и проверяет
  результат (`grep CamouflageSecret`, `grep 'transport = &camouflageSecretRoundTripper'` в
  `oidc.go`), а при расхождении падает с внятным сообщением. Отдельно проверяется, что в
  дереве нет старой (клиентской) версии патча — иначе запросы уйдут без секрета.
  Перепривязка к коммиту не нужна — источник берётся из кэша модулей по фактически
  резолвимой версии.
- Секрет с символами, требующими percent-кодирования (`+`, `%`), надёжнее передавать через
  `secret=`: голый ключ разбирается как обычный query-ключ, где `+` означает пробел.
- Камуфляж не заменяет аутентификацию: он лишь скрывает сервис от сканеров, пароль и
  сертификат работают как обычно.
- Конвертер теперь отвергает ссылку с удвоенной схемой
  (`openconnect://user:pass@https://host:443`): без проверки хостом становилось слово
  `https`, а адрес с портом уезжал в путь. Профиль создавался, подключение падало на
  резолве — выглядит как «сервер не отвечает». Проверка стоит до сборки `Server`
  (`ray2sing/openconnect.go`), случай добавлен в `TestOpenConnectLinkErrors`, и тесты
  — гейт сборки.

### Инцидент: секрет не доходил до сервера (исправлено в r11)

Симптом с устройства: профиль подключается «в никуда» — в логе ядра одна и та же строка,
и так до бесконечности:

```
ERROR endpoint/openconnect[Имя § 0]: client terminated: (authentication failed | XMLPOST initialization rejected with HTTP 401)
ERROR session setup failed; retrying in 5s: send AnyConnect authentication request: Post "https://vpn.example.com:443": dial tcp 203.0.113.10:443: i/o timeout
```

Два факта из этого лога решают дело. Первый: конфиг, который ядро получило на вход,
секрет содержит — `{"endpoints":[{"type":"openconnect",…,"camouflage_secret":"<секрет>",…}]}`,
то есть конвертер и опции sing-box работают. Второй: в тексте ошибки Go печатает URL
запроса **после** всех обёрток, и там нет ни `?<секрет>`, ни какого-либо query
(все 11 попыток — `Post "https://vpn.example.com:443"`). Значит секрет не дописывался
в запрос вообще: `CamouflageSecret` доходил до `ClientOptions`, но обёртка, которая
его применяет, в путь запроса не попадала.

Причина — в моём первом варианте патча библиотеки. Он оборачивал `Transport` у клиента,
который возвращает `newHTTPClient`:

```go
return &http.Client{ Transport: client.wrapHTTPTransport(transport), … }
```

Но этот клиент в `sing-openconnect` запросы не отправляет. Аутентификация, включая
XMLPOST, идёт через собственный клиент фронтенда (`anyconnect_auth.go`,
`newAnyConnectFrontend`), который строится из **transport-а**, а не из клиента:

```go
authenticationClient := &http.Client{
    Transport: client.wrapHTTPTransport(client.httpTransport),
    Jar:       client.httpClient.Jar,
    …
}
response, err := a.frontend.authenticationClient.Do(request)   // doAuthenticationRequest
```

Свои клиенты есть и у host scan (`runHostScan`), и у «пришпиленных» запросов
(`newPinnedHTTPClient`) — все они проходят через `client.wrapHTTPTransport(...)`.
Отсюда правильная точка правки: не клиент, а `wrapHTTPTransport` в `oidc.go`
(цитата — в разделе «Камуфляж ocserv»). Одна правка покрывает все пути, и патч стал
короче: `http_client.go` больше не трогается вообще.

Почему это не поймали раньше: шаг вендоринга проверял, что патч наложился
(`grep camouflageSecretRoundTripper`), а он накладывался — на неверный файл. Компиляция
тоже проходила: код был валидный, просто не в том месте цепочки. Поведенческой проверки
у нас нет и быть не может без сервера с камуфляжем, поэтому теперь в шаге вендоринга
проверяется именно то, что нужно: `transport = &camouflageSecretRoundTripper` внутри
`oidc.go`, и отдельно — что старой (клиентской) версии патча в дереве нет.

Что это значит для уже установленного APK: он с камуфляжем работать не может в принципе,
переустановка того же файла не поможет — нужен билд начиная с r11.

## 6. Аудит кита: что нашлось и что исправлено (r14)

Проверял не «на глаз»: каждый пункт либо воспроизведён командой в песочнице, либо
подкреплён строкой исходника. Что именно проверено и претензий не имеет — тоже ниже,
потому что это половина ответа на вопрос «а точно ли всё нормально».

### Найдено и исправлено

| Что | Почему это ломало | Как исправлено |
|---|---|---|
| `Publish the APK as a Release`: `--jq '"…", (.assets[].url) \| join("\n")'` | `join` в jq требует **массив**, а получал строку — при любой трактовке приоритета `,`/`\|`. Шаг падал бы уже **после** создания релиза: файлы на месте, прогон красный, повтор даёт то же | выражение собирает массив: `([\"\(.tagName) prerelease=\(.prerelease)\"] + [.assets[].url]) \| join(\"\n\")` |
| `SHA256SUMS`: `find out … \| sha256sum` (CI) и `find $HERE/out …` (локально) | в файл попадали пути `out/…` и абсолютные — `sha256sum -c SHA256SUMS` в папке со скачанными файлами давал `FAILED open or read` (воспроизведено) | суммы считаются с именами без путей: `( cd out && sha256sum *.apk > SHA256SUMS )` |
| Пересборка ядра ничем не подтверждалась | `android-apk-prepare` кладёт предсобранное ядро без `openconnect://`; если бы замена не сработала, все grep-гейты остались бы зелёными, а APK — без поддержки openconnect | шаг сравнивает sha256 `android/app/libs/hiddify-core.aar` до и после и падает с `the prebuilt core aar was not replaced`; дополнительно ищет маркер `camouflage_secret` в AAR |
| Dart-тест патча не исполнялся | `flutter test` не было ни в одном месте кита: тест `an OpenConnect link` существовал только на бумаге | шаг `The patched profile parser passes its test`: `flutter test … --plain-name 'an OpenConnect link'` |
| `cp glob файл \|\| echo "no arm64 apk"` (CI и локально) | при двух совпадениях `cp` падает, `\|\|` это глотает — зелёный прогон без APK под ожидаемым именем (воспроизведено) | функция `copy_one`: ровно одно совпадение или `::error::`/`die`; для arm64 — обязательно |
| `${{ inputs.ref }}` внутри `run:` (release) | GitHub подставляет значение в текст скрипта **до** bash: кавычка или `$(` ломают строку или исполняются (воспроизведено: `ref=v5.9.15$(touch pwned)` создаёт файл) | `ref` приходит через `env: REF`, в скрипте — `${REF}` |
| `git ls-remote … "refs/tags/${REF}"` | аргумент трактуется как **шаблон**: `ref=v5.9.*` проходил проверку и падал позже в `actions/checkout` | точное сравнение строк: `git ls-remote --tags --heads \| awk … ` + `grep -Fxq <<< "$listing"` |
| `SOURCE="$(go list …)"` без `\|\| true` | под `set -e` падение `go` убивало шаг до дружелюбной проверки ниже | добавлено `2>/dev/null \|\| true` |
| Комментарий «Diagnostic, never blocks the build» над шагом тестов | шаг **гейт** (и в CI, и теперь локально) — комментарий врал, а расхождение «локально `\|\| true`, в CI гейт» путало: локально ломаный конвертер проходил | комментарий переписан; `build-local.sh` тоже падает на неудачных тестах |
| `build-local.sh`: guard идемпотентности по одному патчу из двух | если прошлый прогон успел применить только первый, скрипт печатал «патчи уже применены» и падал с неверным сообщением; обратная комбинация падала на `--check` | функция `apply_once` на каждый патч (воспроизведено: частичное состояние, полный повтор, неподходящий патч) |
| `build-local.sh`: `REF=v5.9.14` на уже собранном `WORK` | дерево с патчами ломало `git checkout` (`Your local changes would be overwritten`) — то есть документированный сценарий не работал | перед checkout дерево и сабмодули сбрасываются (`reset --hard` + `submodule foreach`), если `status --porcelain` не пуст |
| `build-local.sh`: `mktemp -d` без `trap` | любой `die` внутри вендоринга оставлял в `/tmp` копию дерева библиотеки (в workflow trap был) | `trap 'rm -rf "$STAGE"' EXIT`, снимается после успешной уборки |
| `build-local.sh`: `unzip -l … \| head -20`, `java -version \| head -1` | `head` закрывает пайп, писатель получает SIGPIPE (141), `pipefail` валит прогон (механизм воспроизведён; для `unzip -l` на большом AAR это реально) | `sed -n '1,20p'` / `sed -n 1p` |
| `build-local.sh`: `find … -print -quit` для AAR | берёт первый по порядку обхода, а не самый свежий (при переиспользовании `WORK` можно скопировать старый), а при отсутствии `hiddify-core/bin` `find` убивает скрипт до внятного `die` | самый свежий по `-printf '%T@ %p' \| sort -n \| tail -1`; `die`, если свежего нет |
| `build-local.sh`: `FLUTTER_VERSION` объявлена и не использовалась | `FLUTTER_VERSION=… ./build-local.sh` молча ничего не менял | версия сравнивается с фактической, при расхождении — предупреждение |
| `build-local.sh`: в проверке инструментов не было `make` | вместо «не найдено: make» — `make: command not found` на середине прогона | `make` добавлен в список |
| `if make -n build-android-libs` | `-n` выполняет строки с рекурсивным `$(MAKE)` и сообщает их ошибку — цель есть, а ветка уходит в fallback | `make -qp` + `grep '^build-android-libs:'` (вывод через переменную: `\| grep -q` убивает make по SIGPIPE) |
| В тесте-фикстуре `h_openconnect_test.go` (патч `ray2sing-openconnect.patch`) стоял **живой** секрет камуфляжа вашего сервера | после применения патча секрет оказывался в исходниках вашего репозитория, а `go test -v` печатает значения при падении `require.Equal` — то есть он же попадал в лог CI и в артефакт с логами | в фикстуре теперь `s3cret-demo`; структура патча не изменилась (`git apply --numstat` до и после совпадает), логика теста тоже |
| Поле `--json prerelease` в r14 | в r14 я починил `join`, но взял имя поля из REST API, а `gh` называются иначе (`isPrerelease`) — шаг падал на самой последней строке, уже после публикации; нашлось на первом же реальном прогоне r14 | в r15 — `tagName,isPrerelease,assets`; на APK и релиз падение не влияло никогда |
| `gh release view` в `if` перед загрузкой | сетевой сбой «релиза нет» приводил к `create` и ошибке `already exists` | сначала `gh release upload --clobber`, `create` — только если загрузка не удалась |

### Проверено, претензий нет

- `set -e` и AND-OR: `[ -n … ] && [ -f … ] \|\| die`, `grep -qs X f && die` — не роняют
  скрипт на «хорошем» исходе (`false && echo` не абортит). Проверено отдельным прогоном.
- Патчи: все четыре применяются чисто (`git apply --check`, `--whitespace=error`), в
  нужных репозиториях/каталогах; патч sing-openconnect — во временном каталоге вне git
  (внутри репозитория `git apply` резолвит пути от корня и молча ничего не делает).
- `cp -r "$STAGE" "$VENDOR"` после `rm -rf` даёт правильную раскладку, вендоринг
  идемпотентен; кэш Go не может подсунуть старое дерево (ключ — `go.sum`, дерево
  создаётся заново каждый прогон).
- Гейт `-run 'OpenConnect'` действительно матчит все пять тестов (`…Link`,
  `…LinkMinimal`, `…LinkErrors`, `…InConfig`, `…CamouflageSecret`) — «no tests to run» не
  случится.
- `replace` в `go.mod` идемпотентен и добавляется в главный модуль (`hiddify-core`) —
  так, как требует Go.
- Дублирующиеся шаги в `verify` и `build` сейчас синхронны: три идентичны, четвёртый
  (`Fetch the submodules…`) отличается только комментариями. Это риск дрейфа, а не
  поломка: правку в одном месте надо повторять в другом.
- `splits { abi { universalApk true } }` в `android/app/build.gradle` действительно даёт
  `app-<abi>-release.apk` + `app-release.apk`; `build-android-libs` в `Makefile` тега
  v5.9.15 действительно перезаписывает `android/app/libs/hiddify-core.aar`
  (`mv hiddify-core/bin/hiddify-core.aar`), а `android-libs` тянет тот же файл из релиза
  ядра — двойного AAR в `libs/` не возникает.
- `ProxyType` в приложении сопоставляется по имени (`fromJson` через `name`), поэтому
  вставка `openconnect` в середину enum не ломает сохранённые профили.
- YAML валиден, каждый блок `run:` проходит `bash -n` (24 блока), артефакты и права
  (`contents: write` только в `build`) — на месте.

### Что осознанно не менял

- `camouflageSecretRoundTripper` мутирует `request.URL.RawQuery` на месте. Для `http.Client`
  это значит: при внутреннем повторе запроса без тела (оборванный keep-alive) секрет
  допишется второй раз (`?secret&secret`) — ocserv это переживает, но чище копировать URL.
  Плюс секрет уходит на **любой** хост через этот транспорт, включая внешний OIDC-провайдер
  (у нас используется только пароль, так что не проявляется). Патч проверен на живой
  сборке, и менять его ради косметики перед прогоном не стал: правка — отдельным шагом.
- Имя артефакта содержит `ref` как есть: ветка с `/` (например `feature/x`) в имени
  артефакта может не понравиться `upload-artifact`. Это гипотеза (на раннере не
  проверял), а для тегов вида `v5.9.15` неважно.

## 6a. Индикатор состояния: карта из исходников и правка r16

Разобрано по тегу `v5.9.15` (коммит `365a2f5`) и по ядру, которое этот тег пинит
(`hiddify-core` `b736fe9`) — то есть ровно по тому коду, что попадает в APK.

Цепочка: событие ядра `{"status": …}` → `CoreStatus.fromEvent`
(`lib/singbox/model/core_status.dart`) → `ConnectionStatus`
(`lib/features/connection/model/connection_status.dart`) → `_lookOf`
(`lib/features/home/widget/connection_button.dart`) → цвет из темы
(`lib/core/theme/theme_extensions.dart`).

Цветов у кнопки всего два: `idleColor = 0xFF4A4D8B` (сине-фиолетовый, читается как
«бежевый») и `connectedColor = 0xFF44A334` (зелёный).

| событие ядра | статус в приложении | «взгляд» | цвет |
|---|---|---|---|
| `Started` | `Connected` | `connected` | **зелёный** (единственный случай) |
| `Waiting` | `Waiting` | `waiting` | idle |
| `NoAvailableProxies` | `NoAvailableProxies` | `noProxies` | idle |
| `HotReloading` | `HotReloading` | `hotReloading` | idle |
| `Starting` | `Connecting` | `connecting` | idle + пульсация |
| `Stopping` | `Disconnecting` | `disconnecting` | idle |
| `Stopped` | `Disconnected` | `disconnected` | idle |
| `Stopped` + `alert` | `Disconnected(failure)` | `failed` | idle + бейдж ошибки |

Пять разных состояний выглядят одинаково — отсюда ощущение «бежевый = нет связи»: это
значит лишь «не `Connected`».

Когда обновляется (`v2/hcore/connectivity.go` в ядре): пересчёт раз в 2 с, но он **читает
готовые замеры задержки**, а не проверяет туннель. Замер старше `maxPing = 65 s` — это
таймаут; у профиля с одним прокси (ваш ocserv) логика ровно такая: таймаут →
`NoAvailableProxies`, иначе `Waiting`. Замеры идут с интервалом `urlTestInterval`
(по умолчанию 10 минут), а прекращаются вовсе, когда через прокси `3 × интервал` ничего
не проходило (`IdleTimeout: URLTestInterval * 3` в `v2/config/builder.go`).

Отсюда оба симптома:

- **бежевый при работающем туннеле** — TLS-логин и CSTP-согласование ocserv не успевают
  за 65 с на свежей сессии: ядро пишет «все прокси в таймауте», трафик при этом идёт;
- **зелёный после того, как связи уже нет** — на простое тесты прекращаются, и последний
  «живой» результат остаётся статусом навсегда: пересчитывать нечего.

r16 правит оба числа в ядре (`patches/hiddify-core-ping-threshold.patch`; **в r30 обе правки удалены** — `maxPing` 180000 делал мёртвые прокси живыми, потому что провал теста пишется как 65535, а вместо `IdleTimeout` теперь `URLTestTimeout = 20 s`, см. раздел 6g):

- `maxPing` 65 000 → 180 000 мс: медленное согласование ocserv больше не читается как
  мёртвый прокси;
- `IdleTimeout` `интервал × 3` → один час: пока приложение открыто, замеры продолжаются,
  и статус перестаёт быть «замороженным».

**Правка r21 (главная).** Хунки строились вокруг начала файла, а `maxPing` живёт на 115-й
строке двухсотстрочного файла. Последняя правка: этот хунк не содержит контекста вообще
(`@@ -115 +115,3 @@`) и применяется с `--unidiff-zero` — совпадение определяется текстом самой
строки, сдвиг файла учитывается смещением.

**Правка r19.** Предыдущие две ревизии падали на применении этого патча, и оба
раза причина была в том, что его контекст не совпадал с настоящим исходником. Я сверил
оба файла построчно с `hiddify-core` @ `b736fe99` и переписал патч по факту:

| Что было в патче | Что в исходнике на самом деле |
|---|---|
| `// timed out is maxPing or more.` | `// failed is timeoutPing.` |
| после `maxPing` — `pingStep    = 500`, `pingTimeout = 3 * time.Second` | `timeoutPing = int32(monitoring.TimeoutDelay)` |
| блок `MonitoringOptions` с отступом 4 таба | отступ 4 таба есть, но строкой выше стоят `URLs`, `IpInfoURL`, комментарий про IPv6 и `VerifyIPv6` |

Отсюда оба лога: r17 — `No such file or directory` (путь склеивался вдвое),
r18 — `patch does not apply` (искал строки, которых в файле нет). В r19 контекст
обоих хунков скопирован из настоящего файла, а не восстановлен по памяти; проверено на
фрагментах, скачанных из `raw.githubusercontent.com`, — `git apply` сообщает
`Applied patch … cleanly` для обоих файлов, `--numstat` даёт `3/1` и `2/1`, маркеры
`maxPing     = 180000` и `IdleTimeout:    badoption.Duration(time.Hour)` на месте.

**Правка r18 (пути).** В r17 этот патч применялся так:
`git apply --directory=hiddify-core` из каталога `app/hiddify-core`. Git склеивает
`--directory` с текущим каталогом, а не заменяет его, и искал
`app/hiddify-core/hiddify-core/v2/hcore/connectivity.go` — прогон падал с
`error: hiddify-core/v2/hcore/connectivity.go: No such file or directory`, не дойдя до
сборки. В r18 пути в патче приведены к корню репозитория
(`b/hiddify-core/v2/hcore/connectivity.go`), а применение идёт из `app` как есть:
`git -C .. apply` (в CI, из каталога `app/hiddify-core`) и `apply_once "$APP"` (локально).
Заголовок второго хунка был ещё и неверно посчитан (`-1,8` вместо `-1,7`), из-за чего
патч не лёг бы даже на своё место — исправлено и проверено на восстановленных якорях:
`git apply --numstat` даёт `3/1` для `connectivity.go` и `2/5` для `builder.go`.

Что r16 **не** лечит: молча убитую NAT-ом или сервером CSTP-сессию. Приложение не делает
своих проверок туннеля, а отдельного keepalive/DPD в клиентской части нет — такой случай
виден только на следующей попытке записи. Это отдельная задача (патч `sing-openconnect`),
в r16 её нет.

## 6b. Иконка приложения (r17): вариант Eclipse

Из четырёх нарисованных вариантов вы выбрали первый — **Eclipse**: тёмный градиентный фон,
белая круглая кнопка питания в центре и золотое свечение вокруг неё. Он же повторяет
кнопку подключения на главном экране приложения, поэтому иконка и интерфейс выглядят
одной вещью, а не двумя.

Что лежит в ките (`logo/`):

| Файл | Зачем |
|---|---|
| `logo/android/mipmap-{m,h,xh,xxh,xxxh}dpi/ic_launcher.png` | обычная иконка, 48…192 px — её берут лаунчеры без поддержки адаптивных иконок (Android 7 и старше) |
| `…/ic_launcher_round.png` | круглая иконка для лаунчеров, которые её просят |
| `…/ic_launcher_foreground.png` | слой адаптивной иконки: прозрачный фон, кнопка и свечение внутри безопасной зоны |
| `…/ic_launcher_background.png` | нижний слой адаптивной иконки: только градиент, без закруглений |
| `logo/android/mipmap-anydpi-v26/ic_launcher.xml`, `ic_launcher_round.xml` | описание адаптивной иконки (Android 8+); в первом есть `<monochrome>` — слой для тематических иконок Android 13+ |
| `logo/make_icons.py`, `logo/place_icons.py` | скрипты, которыми всё это нарисовано: перерисовываются в любой другой размер без потери резкости |
| `logo/icon-1-eclipse-1024.png`, `logo/preview-final-adaptive.png`, `logo/preview-small-sizes.png` | исходник 1024 px и превью: как выглядит в круге, в «скруглённом квадрате» и на 48 px |

Почему размеры такие: холст адаптивной иконки — 108 dp, но система показывает только
центральные 72 dp (маска может быть кругом, квадратом со скруглением или чем-то ещё),
поэтому кнопка со свечением нарисованы внутри 72 dp, а внешние 18 dp с каждой стороны —
чистый фон. Legacy-файлы (48…192 px) — уже готовый композит с маской-скруглением: там
адаптивного слоя нет, и картинка должна выглядеть законченной сама по себе.

Один подводный камень, на котором r21 упала: Flutter держит свои иконки в `.webp` в тех же
каталогах `mipmap-*`. Имя ресурса — это имя файла без расширения, поэтому `ic_launcher.webp`
рядом с `ic_launcher.png` для aapt2 два ресурса с одним id: `Duplicate resources` и красный
`assembleRelease`. Шаг r22 удаляет `.webp` (и `drawable`-вариант) до копирования, затем сам
проверяет, что в одном каталоге не осталось двух файлов с одним именем.

Как это попадает в APK: новый шаг `The launcher icon is the Eclipse one` (в `build-local.sh` —
блок «Иконка Eclipse») копирует `logo/android/*` в `app/android/app/src/main/res/` и падает,
если после копирования нет файлов `ic_launcher.xml`, `ic_launcher_round.xml`,
`mipmap-xxxhdpi/ic_launcher.png` / `_foreground.png` / `_background.png`, если в
`ic_launcher.xml` нет `@mipmap/ic_launcher_background` или если манифест не ссылается на
`@mipmap/ic_launcher`. Без этих проверок копия могла бы «пройти» незаметно: у Flutter в
`res/` уже есть каталоги `mipmap-*` с тем же именем файла, а резервная иконка приложения
тоже называется `ic_launcher`.

Почему копирование, а не патч: это двоичные PNG. Патч с base64 внутри весил бы столько же,
а применялся бы молча и непроверяемо — «не применился» на двоичном файле не даёт внятной
ошибки. Копирование идёт в обоих сценариях: в CI (job `build`, перед сборкой APK) и локально.

Что осталось за кадром: экран-заставка и картинка в шапке приложения не менялись — вы
просили иконку. Если нужно, чтобы в списке «недавних» и в настройках Android тоже была
новая картинка, это те же mipmap-файлы: Android берёт их оттуда же, отдельных правок не
требуется. Иконки внутри самого интерфейса (например, в шапке) — это уже ассеты Flutter
(`assets/images/`), их можно заменить отдельной ревизией.

## 6c. UDP/DTLS в клиенте (r24): что именно менялось и почему

**Симптом.** На мобильной сети DTLS-канал жил 0–17 секунд и поднимался заново: в журнале
ocserv повторялась пара `setting up DTLS-PSK connection` / `Client closed DTLS session
gracefully`, примерно 16 раз за две минуты. При этом весь трафик шёл по TCP и туннель работал
(163 МБ за сессию), официальный AnyConnect на том же телефоне держал DTLS — значит сеть UDP
пропускает, и дело в клиенте.

**Где смотреть.** `sing-openconnect`, зафиксирован в форке sing-box:
`github.com/sagernet/sing-openconnect v0.1.1-0.20260929151226-29757281a247`
(`hiddify-sing-box/go.mod`). Порядок в `dtls_session.go`, `func (c *anyConnectDTLSChannel) Start()`:

1. `c.connect()` — рукопожатие (сервер пишет `DTLS handshake completed`);
2. `detectAnyConnectDTLSMTU(...)` — проба MTU (`dtls_mtu.go`);
3. только после неё `c.ready.Store(true)` и запуск `readLoop` / `timerLoop`.

Шаг 2 был слабым местом. Проба шлёт DPD-запросы с паддингом и ждёт эхо **точно такой же
длины**, бинарным поиском между `MinimumMTU` и `MTU`. Константы в исходнике:

```go
anyConnectDTLSMTUProbeInterval = 50 * time.Millisecond   // окно ожидания эха
anyConnectDTLSMTUProbeTimeout  = 10 * time.Second
anyConnectDTLSMTUProbeRetries  = 6
```

Окно 50 мс меньше типичного RTT в мобильной сети (30–150 мс), поэтому эхо не успевало
прийти и рабочий размер пакета выглядел непроходимым. Хуже: при ошибке записи или чтения
`detectAnyConnectDTLSMTU` возвращала ошибку, `Start()` делал `conn.Close()` и
`c.terminate(err)`. `conn.Close()` у pion/dtls отправляет `close_notify` — сервер видит
ровно `Client closed DTLS session gracefully`, а клиент через секунду поднимает DTLS заново.

**Что изменено** (`patches/sing-openconnect-dtls-mtu.patch`, один файл — `dtls_mtu.go`):

| Было | Стало | Зачем |
|---|---|---|
| `ProbeInterval = 50ms`, `Retries = 6` | `200ms`, `3` | окно перекрывает мобильный RTT; 3×200 мс на кандидата укладывается в 10-секундный бюджет |
| любая ошибка пробы → `return 0, probeErr` | ошибка = «кандидат не прошёл», поиск продолжается | провал пробы больше не закрывает только что установленный канал |
| при неудаче возвращался `lower` (минимум) | возвращается `0`, то есть «неизвестно» | занижение MTU туннеля из-за недостоверной пробы |
| `E.IsTimeout` при записи → ошибка | `return false, nil` | истёкший дедлайн записи — это непрошедший кандидат, а не приговор каналу |

Правка сознательно **не** трогает `readLoop`, `writePacket` и `timerLoop`: менять семантику
закрытия канала без проверки на живом устройстве рискованно. Если после r24 цикл останется,
следующий шаг — логирование причины закрытия в этих трёх местах (там уже есть
`c.negotiation.Logger`), а не новые догадки.

**Как проверено.** Патч собран против байт-в-байт копии файла из этой ревизии: sha1 git-blob
исходника `034ea3b2da188aa371fd3263540bb8607f29b595`, размер 3374 байта — совпали, и
`git apply --check` на этой копии проходит. В workflow и `build-local.sh` после применения
стоит маркер-проверка `grep -qs 'found := false' "$STAGE/dtls_mtu.go"`, так что молча
непропатченное дерево в сборку не попадёт. Обе копии блока вендоринга (job `verify` и job
`build`) обновлены, YAML разбирается (`js-yaml`), `bash -n` чист.

**Что увидеть в журнале сервера после r24.** Если гипотеза верна — исчезнут пары
`setting up DTLS-PSK connection` / `Client closed DTLS session gracefully`, а
`occtl show users` покажет у пользователя транспорт `DTLS` вместо `TLS`. Если пары останутся
— причина в другом месте, и тогда нужен лог ядра приложения с включённым debug.

## 6d. Диагностика DTLS (r25): что искать в логе и что это значит

Правка r24 (проба MTU) цикл не убрала: в журнале сервера те же пары
`setting up DTLS-PSK connection` / `Client closed DTLS session gracefully`, длительности
0–8 секунд. Значит проба была не единственной и, вероятно, не главной причиной. Дальше нужен
факт, поэтому r25 добавляет журнал.

**Что добавлено** (`patches/sing-openconnect-dtls-fix.py`, применяется к `dtls_session.go`
и `dtls_rekey.go`). Логирование через `c.negotiation.Logger.WarnContext` (в r26 уровень поднят с `info`):
строки видны при настройке логирования `info` и `warn`, включение `debug` не требуется.

| Строка в логе | Что означает |
|---|---|
| `DTLS channel starting: cipher suite …, address …, MTU …, minimum MTU …, DPD …, keepalive …` | с какими параметрами сервер предложил DTLS (полезно сверить с `ocserv.conf`) |
| `DTLS MTU probe result: N of proposed M (0 means no probe passed)` | прошла ли проба и какой размер она нашла; `0` — ни один кандидат не ответил |
| `DTLS read error: …` | чтение из UDP-сокета вернуло ошибку — текст ошибки и есть причина |
| `DTLS write error (N bytes): …` | запись в UDP-сокет не прошла: `EMSGSIZE`, `ENOBUFS`, таймаут и подобное |
| `DTLS timer error: …` | истёк DPD (`DTLS dead peer detection expired`), не записался keepalive, не запросился rekey |
| `DTLS channel closed by the CSTP session` | канал закрыт снаружи, по инициативе CSTP: ошибок в самом DTLS нет |
| `DTLS channel terminated: …` | итоговая причина в единственной точке закрытия; `closed without an error` = штатный `close_notify` |

Порядок строк читается сверху вниз как причина-следствие: сначала `starting`, потом
`probe result`, потом одна из причин, потом `terminated`.

**Проба MTU в r25 отключена совсем.** Её бюджет — до 10 секунд, и это совпадает с
наблюдаемыми циклами (7–8 с); кроме того проба идёт внутри `Start()` до готовности канала.
Поэтому в r25 стоит `anyConnectDTLSMTUProbeDisabled = true` (константа в `dtls_mtu.go`,
вернуть пробу — поменять на `false`). Один прогон отвечает сразу на два вопроса:

- цикл исчез, транспорт `DTLS` — виновата проба, и дальше её надо переписать, а не чинить
  остальное;
- цикл остался — причина в другом месте, и её назовут строки журнала ниже.

Побочный эффект отключения: MTU туннеля остаётся серверным (1406) без проверки пути. На
мобильной сети это может стоить скорости, но не работоспособности.

**Как снять лог.** В приложении открыть журнал ядра (раздел логов в настройках), подключиться,
подождать минуту и скопировать строки, начинающиеся с `DTLS`. В журнале сервера за те же
минуты — `journalctl -u ocserv -n 100 | grep -i dtls`.

**Как это применяется и проверяется.** Скрипт вызывается сборкой сразу после патча MTU, в
обоих job-ах и в `build-local.sh`, с проверкой `grep -qs 'DTLS channel terminated'`. Якоря
сверяются по тексту строк без учёта отступов: отступы в Go на компиляцию не влияют, а любой
изменившийся идентификатор не совпадёт и сборка остановится с сообщением
`upstream rewrote this function`. Прогон на копии функций проверен: правки вставляются,
повторный запуск их не дублирует, изменённый идентификатор даёт внятную ошибку и код 1.

Правка временная: когда причина будет найдена, диагностику надо снять, чтобы не засорять
журнал приложения.

## 6e. `write: message too long` — настоящая причина цикла DTLS (r27)

Симптом в журнале ядра приложения, повторяющийся на каждый цикл:

```
INFO DTLS write error (1341 bytes): write udp 10.15.144.5:52170->104.252.19.204:443:
     write: message too long
INFO DTLS channel terminated: write DTLS packet: … message too long
WARN DTLS unavailable; retrying while CSTP remains active: …
```

`message too long` — это `EMSGSIZE` от ядра: датаграмма не влезает в MTU интерфейса, через
который она уходит. Арифметика однозначна:

| Запись DTLS | + DTLS 13 + UDP 8 + IP 20 | Итог |
|---|---|---|
| 1341 байт (data MTU 1340 + 1 байт CSTP) | 1382 | не влезает |
| 1279 байт | 1320 | не влезает |

Обе не проходят — значит MTU канала меньше 1308, то есть 1280–1300, а не 1406.

**Откуда расхождение.** В `sing-openconnect` два разных поля, и они попадают в разные
заголовки:

```go
// cstp_client.go
baseMTU, tunnelMTU := calculateCSTPRequestMTU(client.options.BaseMTU, client.options.MTU, remoteAddress)
// → "X-CSTP-Base-MTU: <baseMTU>" и "X-CSTP-MTU: <tunnelMTU>"
```

| Поле | Заголовок | Источник | Влияет на размер датаграмм |
|---|---|---|---|
| `BaseMTU` | `X-CSTP-Base-MTU` | константа `cstpDefaultBaseMTU = 1406`, пол 1280 | **да** |
| `MTU` | `X-CSTP-MTU` | ключ `mtu=` в ссылке | нет: ocserv его игнорирует |

ocserv считает размер от `Base-MTU` (в журнале сервера `peer's link MTU is 1406`, затем
`data MTU 1340` = 1406 − 66), а присланный клиентом `X-CSTP-MTU: 1296` не учитывает. Поэтому
`mtu=` в ссылке на ocserv бесполезен, а нужный ключ — `bmtu=`.

**Что сделано в r27.** Разбор ссылки принимает `bmtu` (синонимы `base_mtu`, `baseMTU`) и
кладёт значение в `opts.BaseMTU`; в скрипт диагностики добавлены две строки журнала — какие
MTU клиент отправил и что ответил сервер. Серверный `ocserv.conf` при этом остаётся штатным,
`mtu` в нём задавать не нужно.

**Сколько ставить.** Пол в библиотеке — 1280, ниже она поднимает принудительно:

| `bmtu` | data MTU (сервер) | Датаграмма DTLS | Канал 1280 | IPv6 в туннеле |
|---|---|---|---|---|
| 1406 (по умолчанию) | 1340 | 1382 | ✗ | ✓ |
| 1300 | 1234 | 1276 | ✓ | ✗ (1234 < 1280) |
| 1280 | 1214 | 1256 | ✓ с запасом | ✗ (1214 < 1280) |
| 1346 | 1280 | 1322 | ✗ | ✓ |

UDP и IPv6 вместе на канале 1280 несовместимы: минимум IPv6 (1280 данных) сам требует
датаграммы 1322 байта. Если IPv6 нужен — `?no_udp&bmtu=1346`, там пакеты режет сегментация TCP.

**Проверка.** В журнале приложения ожидаются строки `CSTP request MTU: base 1280, tunnel …` и
`CSTP response MTU: server …, base …, link …`, затем `anyconnect tunnel established using dtls`
без `DTLS write error`. В журнале сервера — `peer's link MTU is 1280`, `data MTU 1214`, и
никаких `setting up DTLS-PSK connection` парами с `closed gracefully`.

## 6f. Автоопределение MTU и обновление sing-openconnect (r29)

**Зачем.** В r27 `EMSGSIZE` лечился ключом `bmtu=` в ссылке — то есть каждый раз, когда
сеть другая, ссылку надо править руками. В r29 клиент спрашивает у ядра MTU интерфейса,
через который уйдут датаграммы, и объявляет серверу его сам.

**Как.** В `cstp_client.go` перед вызовом `calculateCSTPRequestMTU`:

```go
configuredBaseMTU := client.options.BaseMTU
if configuredBaseMTU == 0 && session.ServerURL != nil {
    probePort := session.ServerURL.Port()
    if probePort == "" {
        probePort = "443"
    }
    probeAddress := net.JoinHostPort(session.ServerURL.Hostname(), probePort)
    if detected := detectEgressMTU(client.options.Context, client.options.Dialer, probeAddress); detected > 0 {
        configuredBaseMTU = uint32(detected)
        ...
    }
}
baseMTU, tunnelMTU := calculateCSTPRequestMTU(configuredBaseMTU, client.options.MTU, remoteAddress)
```

`detectEgressMTU` живёт в двух новых файлах: `mtu_egress_linux.go` (сборка
`linux || android`) делает UDP-соединение к серверу (через тот же dialer, что и CSTP, —
иначе после поднятия туннеля замер ушёл бы в туннель и показал его MTU) и читает
`getsockopt(fd, IPPROTO_IP, IP_MTU)`; `mtu_egress_other.go` возвращает 0, и на прочих
системах всё остаётся как было. Порядок и приоритеты сохранены: **явный `bmtu=` главнее
автоопределения**, автоопределение включается только при `BaseMTU == 0`, а нижнюю границу
1280 всё равно навязывает сама библиотека.

**Почему это правильное число.** `EMSGSIZE` — это отказ ядра на *интерфейсе*, а не на пути:
ядро сравнивает датаграмму с MTU интерфейса, и `IP_MTU` возвращает ровно его. При base =
MTU интерфейса сервер считает data MTU = base − 66, а датаграмма выходит data + 58, то есть
на 8 байт меньше MTU — запас есть.

**Что видно в журнале приложения:** строка `egress MTU detected: <число>` и следом
`CSTP request MTU: base <…>, tunnel <…> (from base <…>, mtu <…>)`.

**Обновление библиотеки.** `sing-openconnect` в форке закреплён на `29757281` (29.09.2026).
Upstream с тех пор ушёл на 13 коммитов; голова `89c742e0` (19.12.2026) вендорится теперь по
`env: SING_OPENCONNECT_VERSION`. В этих коммитах `Fix stalled tunnel writes blocking dead peer
detection`, `Fix sessions through proxied dialers`, `Retry sessions ended by the server`,
`Fix AnyConnect authentication loops` — всё это наш профиль (туннель под прокси-диалером
sing-box). Проверено по diff: `options.go` и `oidc.go` (куда встаёт патч камуфляжа) не
менялись; `dtls_mtu.go`, `dtls_session.go`, `dtls_rekey.go` не менялись; в `cstp_client.go`
оба якоря скрипта на месте, а изменившаяся сигнатура
(`calculateCSTPRequestMTU(…, remoteAddress netip.Addr)`) нашу вставку не задевает — она
работает с `session.ServerURL` и `client.options`, а не с `remoteAddress`.

**Что проверить, если сборка упадёт.** Первая ошибка `go get` в шаге вендоринга: новой
ревизии библиотеки нужны более свежие `pion/dtls/v3`, `x/net`, `x/crypto`. Откат — одна
строка: `SING_OPENCONNECT_VERSION: ""` в `env` возвращает прежний пин.

## 6g. Разбор 1.5: что было не так и что исправлено (r30)

**1. `maxPing` (критично).** В r29 `hiddify-core/v2/hcore/connectivity.go` правился так:
`maxPing 65000 -> 180000`. В том же файле:

```go
const (
	maxPing     = 65000
	timeoutPing = int32(monitoring.TimeoutDelay)
)

func pingAlive(delay int32) bool    { return delay > 0 && delay < maxPing }
```

а в `hiddify-sing-box/common/monitoring/outbound_monitoring.go`:
`const TimeoutDelay uint16 = 65535`. То есть провал теста записывается числом 65535
(в uint16 оно и живёт), и при `maxPing = 180000` условие `65535 < 180000` истинно: мёртвый
прокси считается живым, `pingTimedOut` не срабатывает никогда, `NO_AVAILABLE_PROXIES`
недостижим. Правка удалена целиком, файл `connectivity.go` больше не патчится, а сборка
падает, если он изменён или если `maxPing` там не 65000.

Заодно откачен и второй хунк того же патча — `IdleTimeout = 1h`: он действовал на все
профили, а не только на OpenConnect, и гонял URL-тесты каждый час простоя ради статуса.
Правильный рычаг для медленного OpenConnect — таймаут самого теста: в
`option.MonitoringOptions` есть `URLTestTimeout` (`url_test_timeout`), по умолчанию
`defaultURLTestTimeout = 5 * time.Second`. Новый патч
`hiddify-core-url-test-timeout.patch` ставит 20 с.

**2. Проба MTU была выключена.** Скрипт `sing-openconnect-dtls-fix.py` (r25) вставлял
`anyConnectDTLSMTUProbeDisabled = true`, и вместе с ним весь `sing-openconnect-dtls-mtu.patch`
становился мёртвым кодом — вопреки описанию «поведение не меняется». Обе правки-выключателя
удалены: проба работает (окно 200 мс, 3 попытки, ошибка пробы не фатальна — это и было
содержанием патча dtls-mtu). Диагностические строки переведены с `WarnContext` на
`DebugContext`: по умолчанию приложение пишет от warn, поэтому для их появления нужно
поднять уровень журнала до debug.

**3. Секрет камуфляжа.** Было три дефекта в связке `ray2sing` + `sing-openconnect`:

| Было | Стало |
|---|---|
| `query.Get("secret")` декодирует значение: `ab+cd` → `ab cd`, `a%26b%23c` → `a&b#c` (ломает запрос) | значение берётся из `RawQuery` как написано: `openConnectRawQueryValue` |
| голый ключ с `=` (`?YWJjZA==`) отбрасывался условием `strings.ContainsRune(part, '=')` | принимается: токен не похож на имя параметра — значит это секрет |
| опечатка `?no_upd` молча становилась секретом | ошибка `unknown option "no_upd", did you mean "no_udp"?` (редакционное расстояние ≤ 2 до известных имён) |
| `RoundTripper` мутировал исходный `request` | `request.Clone(request.Context())` |
| секрет добавлялся к запросам любого хоста | только к запросам к хосту сервера (`camouflageSecretHost`) |
| `*url.Error` уносит в лог URL вместе с секретом | `camouflageSecretHide` заменяет секрет на `…` в тексте ошибки |

**4. Пароль в сообщении об ошибке.** `OpenConnectSingbox` возвращал
`fmt.Errorf("openconnect link: %w", err)` — а `url.Parse` кладёт в ошибку всю ссылку, вместе
с паролем. Теперь сообщение общее: «openconnect link: not a valid URL — check the user, the
password and the escaping of +, &, %, # and =».

**5. Тег релиза.** Был `openconnect-v5.9.15` на все локальные версии: сборка 1.6 перезаписала
бы файлы 1.5 через `--clobber`, а заголовок и описание остались бы старыми. Теперь тег —
`openconnect-v5.9.15-1.6`.

**6. Подпись.** `signingConfigs.debug` создаёт новый ключ на каждом раннере, и новый APK не
встаёт поверх предыдущего. В самом `android/app/build.gradle` приложения уже есть
поддержка `android/key.properties` (`hasKeyStore`) — патчить gradle не нужно. Новый шаг
`Sign with the permanent key` раскладывает keystore из `secrets.ANDROID_KEYSTORE_BASE64` и
пишет `android/key.properties`; пароль передаётся `keytool` через `-storepass:env`, в
аргументах процесса его нет. Без секретов сборка идёт по-старому и пишет предупреждение.

**Мелочи из того же разбора.** туннель MTU < 1280 — в журнал (debug), без обещания «IPv6 выключен»: клиент IPv6
сам не выключает, при таком MTU IPv6 в туннель не помещается (см. r31 выше). Комментарий к `max-same-clients` в
`ocserv.example.conf` переписан по man ocserv(8): дословно там сказано только «Limit the
number of identical clients… Unset or set to zero for unlimited», а что сервер делает с
третьей сессией — не сказано, поэтому и утверждать «вытесняет» больше нельзя. Проверка
`camouflage_secret` в собранном aar из предупреждения стала ошибкой сборки. Шапка
`build-local.sh` и раздел «больше ничего не менялось» в README приведены в соответствие с
тем, что кит действительно меняет.

**Что осталось не сделано намеренно.** Тесты `hiddify-core` (`v2/hcore`, 17 файлов) и
`sing-openconnect` (отдельный модуль `test/` с testdata) в CI не подключены: они требуют
своего окружения и могут падать по причинам, не связанным с китом. Вместо них инвариант
`maxPing` защищён проверкой на шаге сборки. Если нужно — подключу `cd test && go test ./...`
отдельным шагом.

## 7. Что проверить на месте невозможно

- Прогон Dart-анализатора и полную компиляцию приложения (пункт 3 таблицы выше).
- Что APK ставится и что импорт `openconnect://` доходит до ядра и поднимает туннель.
- Что `make build-android-libs` в этом теге называется именно так: в workflow и в
  `build-local.sh` перед ним стоит проверка `make -n build-android-libs`, и при
  отсутствии цели ядро собирается напрямую (`make -C hiddify-core -f Makefile android`
  + подмена `android/app/libs/hiddify-core.aar`).

## 8. Как получить APK

| Вариант | Что нужно | Время |
|---|---|---|
| **A. GitHub Actions** (рекомендую) | аккаунт GitHub; залить папку в репозиторий, Actions → Run workflow | 40–90 мин, ваше участие — 5 мин |
| **B. Своя Linux-машина** | JDK 17, Android SDK + NDK 28.2.13676358, Flutter 3.38.5, Go, ~20 ГБ, сеть; `./build-local.sh` | 40–90 мин |
| **C. Сеть этой среде** | включить исходящий доступ к github.com, pub.dev, dl.google.com, storage.googleapis.com | после включения сборку прогоню сам и отчитаюсь по шагам |

Вариант C сейчас не активен (см. раздел 1). Если доступ включат — скажите, и я
запущу сборку здесь: `build-local.sh` для этого и написан, он сам клонирует
`hiddify-app`, применяет патчи и собирает.

## 9. Что лежит в папке

- `.github/workflows/build-apk.yml` — CI: быстрый job `verify` (патчи + вендоринг
  sing-openconnect + проверка openconnect в sing-box + сборка конвертера по import-path
  из ядра + `go test` как диагностика) и job `build`
  (официальная последовательность `install-deps` → `prepare` → ядро из исходников
  → `android-apk-release`, артефакт с SHA256SUMS).
- `build-local.sh` — то же самое для своей машины; проверено `bash -n` и веткой
  «нет инструментов» (останавливается с `не найдено: java go flutter ANDROID_HOME`).
- `patches/*.patch` — два исходных патча (`hiddify-app`, `ray2sing`; первый не менялся,
  второй дополнен камуфляжем) и два новых (`hiddify-sing-box-camouflage`,
  `sing-openconnect-camouflage`).
- `logo/` — иконка Eclipse: скрипты отрисовки, превью и готовое дерево ресурсов Android
  (`logo/android/mipmap-*`). В сборку попадает копированием, см. раздел 6b.
- `README.md` — короткая инструкция для варианта A.

Проверка самих файлов: workflow разобран настоящим парсером YAML (js-yaml): 2 job-а,
12 и 20 шагов. Шагов с `run:` — 25, каждый прошёл `bash -n`; табов и хвостовых пробелов
нет, `${{ }}` парные. Схема GitHub Actions отдельным валидатором не прогонялась — только
синтаксис YAML.

## 10. Источники (все — исходники upstream, прочитанные при этой проверке)

- `hiddify/hiddify-app` @ `v5.9.15`: `pubspec.yaml`, `dependencies.properties`,
  `Makefile`, `android/app/build.gradle`, `.github/workflows/build-android.yml`,
  `.github/actions/setup-flutter/action.yml`, `lib/singbox/model/*`,
  `lib/features/proxy/{widget/proxy_type_label.dart,model/proxy_entity.dart}`
- `hiddify/hiddify-core` @ `b736fe99`: `go.mod`
- `hiddify/hiddify-sing-box` @ `a26e58b3`: `constant/proxy.go`,
  `option/openconnect.go`, `protocol/openconnect/client.go` (`buildClientOptions`),
  `option/endpoint.go`
- `SagerNet/sing-openconnect` @ `29757281a247` (коммит, который резолвит
  `hiddify-sing-box/go.mod`, `v0.1.1-0.20260929151226-29757281a247`): `http_client.go`
  (`parseServerURL`, `newHTTPClient`), `oidc.go` (`wrapHTTPTransport`), `options.go`
  (`ClientOptions`), `anyconnect_auth.go` (`newAnyConnectFrontend`,
  `doAuthenticationRequest`), `pinned_http.go`, `anyconnect_csd.go`, `go.mod`; плюс
  ветка `main` — проверено, что запрет query там тот же
- `hiddify/ray2sing` @ `79ec5633`: `ray2sing/{openvpn.go,common.go,spliter.go,test.go,url_schema.go,convert.go}`
  и полный список файлов пакета
