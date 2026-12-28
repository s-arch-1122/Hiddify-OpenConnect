# Вариант A: сборка APK в GitHub Actions

Инструкция к архиву `hiddify-openconnect-apk.zip`. Кликов — примерно на 5 минут,
дальше ждём 40–90 минут без вашего участия.

**Секреты не нужны.** Пакет подписывается debug-ключом, который создаёт сам
Gradle: в `android/app/build.gradle` при отсутствии `key.properties` стоит
`signingConfig signingConfigs.debug`.

## Что понадобится

- аккаунт GitHub (бесплатного плана достаточно);
- ~250 МБ трафика на скачивание артефакта;
- ничего устанавливать локально не нужно (кроме `git`, если пойдёте путём git).

## Шаг 1. Создать репозиторий

1. Откройте <https://github.com/new>.
2. **Repository name:** `hiddify-openconnect-apk` (любое).
3. **Public** — на публичных репозиториях минуты Actions бесплатны. Приватный тоже
   подойдёт: сборка съест 60–90 минут из квоты плана.
4. **Не** ставьте галочки «Add a README file», «Add .gitignore», «Choose a license» —
   чтобы не было лишнего коммита и конфликтов при первой загрузке.
5. **Create repository.**

## Шаг 2. Загрузить файлы

Сначала распакуйте архив у себя: `unzip hiddify-openconnect-apk.zip -d hiddify-oc`.

### Путь git (рекомендую: `.github` сохраняется гарантированно)

```bash
cd hiddify-oc
git init -b main
git add -A
git commit -m "Hiddify v5.9.15 with openconnect:// support"
git remote add origin https://github.com/ВАШ_ЛОГИН/hiddify-openconnect-apk.git
git push -u origin main
```

Если GitHub просит пароль — это не пароль аккаунта, а personal access token
(Settings → Developer settings → Personal access tokens → Fine-grained, права
`Contents: read and write` на этот репозиторий), либо используйте `gh auth login`.

Одной командой через GitHub CLI:

```bash
cd hiddify-oc
gh repo create hiddify-openconnect-apk --public --source=. --push
```

### Путь «только браузер»

`Add file` → `Upload files` → перетащите **содержимое** папки (`README.md`,
`BUILD-REPORT.md`, `SETUP-LOCAL.md`, `build-local.sh`, папки `patches` и `logo`) →
`Commit changes`. Папка `logo` нужна не для красоты: из неё сборка берёт иконку
приложения (см. Шаг 3).

**Подвох:** веб-загрузка часто теряет скрытые файлы и папки — а `.github` скрытая.
Если после коммита в списке файлов нет `.github`, создайте файл вручную:
`Add file` → `Create new file` → в поле имени введите целиком
`.github/workflows/build-apk.yml` → вставьте содержимое одноимённого файла из
архива → `Commit changes`. Без этого workflow не появится в Actions.

## Шаг 3. Проверить, что структура на месте

В корне репозитория должно быть ровно это:

```
.github/workflows/build-apk.yml
patches/hiddify-app-openconnect.patch
patches/ray2sing-openconnect.patch
patches/hiddify-sing-box-camouflage.patch
patches/sing-openconnect-camouflage.patch
patches/hiddify-core-url-test-timeout.patch
fork/make-fork.sh
logo/android/mipmap-anydpi-v26/ic_launcher.xml
logo/android/mipmap-xxxhdpi/ic_launcher.png
README.md
BUILD-REPORT.md
SETUP-LOCAL.md
build-local.sh
```

Каталог `logo` целиком (скрипты и превью) заливать не обязательно — сборке нужен только
`logo/android`, но проще залить всё: тогда картинку можно перерисовать прямо в репозитории.

Проверить одной ссылкой, что иконка на месте:
`https://github.com/ВАШ_ЛОГИН/hiddify-openconnect-apk/blob/main/logo/android/mipmap-anydpi-v26/ic_launcher.xml`
— должен открыться XML с тегом `<adaptive-icon>`.

Быстрая проверка одной ссылкой — откройте
`https://github.com/ВАШ_ЛОГИН/hiddify-openconnect-apk/blob/main/.github/workflows/build-apk.yml`
— файл должен открыться и начинаться с комментария «Builds Hiddify (a version tag
of hiddify/hiddify-app) with OpenConnect link support».

## Шаг 4. Убедиться, что Actions включены

Вкладка **Actions** в репозитории. Слева должен быть workflow
**Build patched Hiddify APK**.

Если вкладки нет: **Settings** → **Actions** → **General** → **Allow all actions
and reusable workflows** → **Save**.

## Шаг 5. Запустить

1. Вкладка **Actions** → слева **Build patched Hiddify APK**.
2. Справа **Run workflow** (кнопка появляется, когда workflow есть в ветке по
   умолчанию).
3. **Use workflow from:** `main`.
4. **Version of hiddify/hiddify-app to build:** `v5.9.15` (уже подставлено). Это тег
   **оригинального** репозитория `hiddify/hiddify-app`, а не имя вашей ветки: своя ветка
   вроде `v5.9.15_OpenConnect` не подходит — ваши патчи и так берутся из вашего
   репозитория, а сюда передаётся только версия приложения, которую надо собрать.
5. **Run workflow**, обновите страницу — появится запуск со статусом «Queued».

Через CLI, если стоит `gh`:

```bash
gh workflow run build-apk.yml -f ref=v5.9.15
gh run watch
```

## Шаг 6. Что происходит и что смотреть в логе

Два job-а, второй стартует только после зелёного первого:

### `Verify the patches` (до 25 минут, обычно 3–5)

| Шаг | Что должно быть в логе |
|---|---|
| The requested ref exists upstream | `ok: v5.9.15 exists in hiddify/hiddify-app` — проверка, что переданный `ref` действительно тег upstream |
| Checkout the patches / Checkout Hiddify | клонирование вашего репозитория и `hiddify/hiddify-app` по тегу, с сабмодулями |
| The resolved commit | `app_sha=` — короткий хеш коммита, попадёт в имя артефакта |
| Apply the patches | пусто (git apply при успехе молчит) — это нормально |
| Patch sing-box and vendor the patched sing-openconnect | `vendoring sing-openconnect from /home/runner/go/pkg/mod/github.com/sagernet/sing-openconnect@v0.1.1-…`, строки `hiddify-core/go.mod` со `replace github.com/sagernet/sing-openconnect => ./hiddify-sing-box/replace/sing-openconnect` и затем `ok: sing-box carries the camouflage secret, sing-openconnect is vendored` |
| The vendored sing-box knows the openconnect endpoint | `sing-box: v1.13.0 in /home/runner/work/.../hiddify-sing-box` и затем `ok: sing-box v1.13.0 carries the openconnect endpoint` |
| The patched converter compiles in the core's dependency graph | `ok: the patched converter compiles` |
| The patched openconnect stack compiles | `ok: sing-box protocol/openconnect and the vendored sing-openconnect compile` — здесь реально компилируются оба новых патча |
| The patched converter passes its tests | пять строк `=== RUN TestOpenConnect…`, затем `--- PASS` и `ok  github.com/hiddify/ray2sing/ray2sing`. Это гейт: упавший тест останавливает сборку — тесты проверяют разбор ссылки (камуфляж, флаги, ошибки), а не что-то внешнее |

Здесь впервые в жизни **реально компилируется** пропатченный Go-конвертер и
прогоняются его тесты — то, что я проверял по исходникам вручную.

### `Build the APK` (до 150 минут, обычно 45–90)

Порядок шагов повторяет официальную сборку приложения: `Free disk space` →
`Set up Java` (Zulu 17) → `Set up the Android SDK` → `Install the Android NDK`
(`28.2.13676358`) → `Toolchain versions` (пишет `toolchain.txt`) →
`Install the build tools` (`make android-apk-install-deps`) →
`Packages, generated code and prebuilt core libraries` (`make android-apk-prepare`)
→ `The patched profile parser passes its test` (Dart-тест патча) →
`Build the Go core from source over the prebuilt one` →
`The launcher icon is the Eclipse one` → `Build the APK`
(`make android-apk-release`) → `Collect the APKs`.

На что смотреть:

- `Install the Android NDK` — каталог `.../ndk/28.2.13676358`;
- `The patched profile parser passes its test` — `+1: All tests passed!`; шаг гоняет
  только добавленный патчем тест (`--plain-name 'an OpenConnect link'`), остальные
  тесты того же файла — забота приложения;
- `Build the Go core…` — две строки с хешами:
  `prebuilt core aar: <хеш>` и `packaged core aar: <хеш>`, хеши обязаны **различаться**
  (шаг падает с `the prebuilt core aar was not replaced`, если ядро осталось
  предсобранным — в нём нет `openconnect://`), плюс `ok: the core aar carries
  camouflage_secret (<N> occurrences)`;
- `The launcher icon is the Eclipse one` — список скопированных файлов, начиная с
  `res/mipmap-anydpi-v26/ic_launcher.xml`, и одна из двух строк: `ok: icon and roundIcon
  both point at the new mipmaps` либо `::warning::the manifest has no android:roundIcon`
  (это не ошибка: лаунчер возьмёт `ic_launcher`); после установки APK иконка на телефоне
  должна быть тёмной с белой кнопкой и золотым свечением;
- `Collect the APKs` — таблицу с контрольными суммами и строку `::error::expected
  exactly one *arm64-v8a*.apk`, если APK для телефона не собрался.

## Шаг 7. Если `Verify` покраснел

Откройте упавший шаг, найдите строку с `::error::` — сообщения писались под
конкретные причины:

| Сообщение | Что значит | Что делать |
|---|---|---|
| `Could not read from remote repository` + `clone of 'ssh://git@github.com/hiddify/hiddify-core' … failed` | в `.gitmodules` сабмодули заданы по SSH, а ключей GitHub у раннера нет | в текущей версии workflow починено (шаг `Fetch the submodules over anonymous HTTPS`): обновите `.github/workflows/build-apk.yml` в своём репозитории и запустите **новый** Run workflow — `Re-run failed jobs` использует старый коммит файла |
| `Syncing repository: hiddify/hiddify-app` → `git fetch … +refs/tags/<ваша_ветка>*` → `The process '/usr/bin/git' failed with exit code 1` (три попытки) | в поле `ref` указано имя ветки **вашего** репозитория, а нужен тег `hiddify/hiddify-app` — экшен честно ищет такую ветку upstream и не находит | запустить с `ref=v5.9.15`; в актуальной версии для этого есть шаг `The requested ref exists upstream`, который говорит прямо и показывает список тегов upstream |
| `error: patch failed: ...` / `does not apply` | тег не тот, на который рассчитаны патчи | запустить с `ref=v5.9.15`; для другого тега патчи надо пересобрать |
| `has no TypeOpenConnect in constant/proxy.go` | в этом теге у форка sing-box нет openconnect | тег слишком старый, нужен v5.9.15 (или новее, где endpoint есть) |
| `has no OpenConnectEndpointOptions in option/openconnect.go` | то же, но по опциям | то же |
| `has no constant/proxy.go` | файлы форка переименованы | сообщите мне — поправлю проверку и патч |
| `Unable to determine Flutter version for channel: prod` | `subosito/flutter-action` берёт канал Flutter из переменной окружения `CHANNEL`, а она была занята под `make`-канал приложения; к тому же ` @v2` тянет свежую 2.4x вместо запиненной upstream 2.21.0 | в актуальной версии `CHANNEL` передаётся только в командную строку `make`, а экшен запинен на `fd55f4c… # v2.21.0`; обновите файл и запустите новый Run workflow |
| сборка падает на `go get` / `go mod download` после обновления sing-openconnect | новой ревизии библиотеки нужны более свежие зависимости (`pion/dtls/v3`, `x/net`, `x/crypto`), и модуль форка их не принимает | в файле обнулите `SING_OPENCONNECT_VERSION: ""` и запустите новый Run workflow — сборка вернётся к ревизии, закреплённой форком `29757281`; пришлите первую ошибку `go get`, подберу совместимую ревизию |
| `--- FAIL` в тестах конвертера | патч не сошёлся по смыслу | пришлите вывод теста, разберу |
| `the sing-openconnect DTLS MTU patch did not apply` | в новой ревизии `sing-openconnect` переписали `dtls_mtu.go`: сместились константы пробы или её тело | пришлите вывод `git apply` — пересоберу патч под эту ревизию. Сборка без него не пойдёт: маркер-проверка `found := false` не даст молча собрать непропатченное дерево |
| `the sing-openconnect auto MTU patch did not apply` / `the sing-openconnect diagnostics patch did not apply` | в `sing-openconnect` переписали `dtls_session.go`, `dtls_rekey.go` или `cstp_client.go`, патчи кита не сошлись | пришлите вывод шага: пересоберу патчи под новую ревизию. Дерево при этом не портится — перед наложением идёт `git apply --check` |
| `unknown option "no_upd", did you mean "no_udp"?` | опечатка в параметре ссылки; раньше такой голый ключ молча становился секретом камуфляжа | исправьте имя параметра или напишите секрет явно: `?secret=…` |
| `camouflage_secret is not in the core aar` | ядро собралось без правки камуфляжа, каждый запрос ушёл бы без секрета | сборка теперь останавливается здесь; пришлите лог шага «Build the Go core from source over the prebuilt one» |
| `maxPing must stay 65000` | в ядро вернулась правка `maxPing` из r29; она делала мёртвые прокси живыми (провал теста — это 65535) | уберите правку `connectivity.go`, патч кита её больше не трогает |
| в журнале приложения `write DTLS packet: … write: message too long` | `EMSGSIZE`: датаграмма DTLS больше MTU канала. С r29 клиент сам берёт MTU интерфейса у ядра (`IP_MTU`) и объявляет его серверу вместо 1406 — на канале 1280 это data MTU 1214 и датаграмма 1256 байт | если строка всё же есть, пришлите две соседние строки журнала: `egress MTU detected: …` (или её отсутствие) и `CSTP request MTU: …`. Ручной запасной путь — `&bmtu=1280` в ссылке (раздел 6e в `BUILD-REPORT.md`), он главнее автоопределения |
| в журнале ocserv повторяются пары `setting up DTLS-PSK connection` / `Client closed DTLS session gracefully` | клиент не удерживает DTLS-канал (в r23 и раньше — проба MTU с окном 50 мс закрывала канал) | поставить APK r24 и проверить `occtl show users`: у пользователя транспорт должен быть `DTLS`, а не `TLS`. Если цикл остался — пришлите лог ядра приложения с включённым debug, добавлю логирование причины закрытия |
| `main module (github.com/hiddify/hiddify-core) does not contain package …/ray2sing` | исполняется старая копия workflow: шаг запускается из `hiddify-core`, где вложенный модуль `ray2sing` не виден | в файле должно быть `go build github.com/hiddify/ray2sing/ray2sing`; обновите файл и запустите **новый** Run workflow (у нового — другой хеш коммита) |
| `not enough arguments in call to readRetry.Wait` / `UDPEgressPoolOptions has no field or method EphemeralPorts` | сборка шла в графе зависимостей модуля `ray2sing`, а не ядра — форк новее его `sing`/`sing-tun` | в актуальной версии проверка идёт по import-path из `hiddify-core`; обновите файл и запустите новый Run workflow |
| `error: pathspec '29757281a247' did not match any file(s) known to git` | исполняется старая копия workflow (r7 и раньше): она брала библиотеку через `git clone` + `git checkout` по SHA, а этот коммит недостижим из ветвей репозитория | в актуальной версии источник — кэш модулей Go; обновите файл и запустите **новый** Run workflow |
| `cannot resolve sing-openconnect in the Go module cache` | Go не смог скачать модуль (сеть/прокси раннера) либо `replace` уже подменяет его раньше времени | перезапустить; если повторяется — пришлите лог шага, посмотрю `go list -m all` |
| `patch does not apply` / `the sing-openconnect camouflage patch did not apply` на `sing-openconnect-camouflage.patch` | форк стал резолвить другую версию библиотеки, и патч разошёлся с новым кодом | пришлите лог, пересоберу патч под новую версию |
| `has no CamouflageSecret` / `transport = &camouflageSecretRoundTripper` не найден в `oidc.go` | патч лёг не туда: форк sing-box или вендоренная библиотека не той версии | пришлите лог шага вендоринга |
| `the old patch variant (client-level) is in effect` | исполняется старая копия workflow (r10 и раньше): обёртка ставилась на клиент `newHTTPClient`, через который XMLPOST не идёт | обновите файл и запустите **новый** Run workflow; в логе первого шага должно быть `workflow revision r11` |
| `gh: Resource not accessible by integration` (HTTP 403) на шаге `Publish the APK as a Release` | токене прогона не разрешили запись: настройки репозитория ограничивают права Actions | Settings → Actions → General → Workflow permissions → **Read and write permissions**, затем новый запуск; APK при этом всё равно лежит в артефактах прогона |
| `release openconnect-v5.9.15-1.6 already exists` | релиз с таким тегом создан вручную | ничего делать не нужно: шаг загружает файлы в существующий релиз через `--clobber`; сообщение появляется только в старых копиях workflow |
| `the prebuilt core aar was not replaced` | `android-apk-prepare` скачало предсобранное ядро, а пересборка его не заменила — в APK ушло бы ядро без `openconnect://` | шаг теперь падает именно на этом (в r13 и раньше сборка в такой ситуации оставалась зелёной); пришлите лог шага `Build the Go core from source over the prebuilt one` |
| `::error::camouflage_secret is not in the core aar` | ядро пересобралось, но в нём нет поля камуфляжа — патч sing-box не попал в сборку ядра | проверьте строки `CamouflageSecret` в логе шага вендоринга; если их нет — обновите файл workflow и запустите новый прогон |
| шаг `Publish the APK as a Release` красный, но релиз на странице **есть**, в логе `cannot iterate over: string`, `could not parse expression` (r13 и раньше) или `Unknown JSON field: "prerelease"` (r14) | финальный информативный вывод падения `gh release view --jq` — он идёт **после** загрузки файлов и ничего не ломает; в r14 сломано было имя поля (`gh` называет его `isPrerelease`) | ничего не перезаливать: APK и `SHA256SUMS` уже в релизе; обновите `.github/workflows/build-apk.yml` (r15 и новее), если нужен зелёный прогон |
| шаг `Patch sing-box and vendor the patched sing-openconnect` красный с `No such file or directory` на `hiddify-core/hiddify-core/v2/hcore/connectivity.go` | исполняется копия workflow **r17**: она запускала `git apply --directory=hiddify-core` из каталога `app/hiddify-core`, и git склеивал два префикса в `app/hiddify-core/hiddify-core/...` | обновите `.github/workflows/build-apk.yml` (r18 и новее) и запустите **новый** Run workflow; в логе первого шага должно быть `workflow revision r18` |
| шаг `Patch sing-box and vendor the patched sing-openconnect` красный с `error: patch failed: hiddify-core/v2/hcore/connectivity.go:1` / `patch does not apply` | исполняется копия workflow **r17–r19**: её хунок искал строки рядом с `maxPing` по контексту, а в настоящем файле `maxPing` стоит на 115-й строке, и окружение там другое | это старая копия workflow: с r30 патч ядра — `patches/hiddify-core-url-test-timeout.patch`, а `connectivity.go` не трогается вовсе | обновите кит и запустите новый Run workflow; в логе первого шага должна быть строка `workflow revision r35` |
| `the launcher icon step failed` / `logo/android is missing in the patches repository` | в репозитории нет каталога `logo` — его не залили (или залили не в корень) | положите `logo/android/` в корень репозитория рядом с `patches/`, закоммитьте и запустите **новый** Run workflow |
| `::error::ic_launcher.xml is not the Eclipse adaptive icon` | в `res/mipmap-anydpi-v26/ic_launcher.xml` подменился файл — например, вы залили свою картинку не в `logo/android`, а прямо в `app`, и она осталась от прошлой сборки | проверьте, что в репозитории `logo/android/mipmap-anydpi-v26/ic_launcher.xml` содержит `@mipmap/ic_launcher_background`; сборка копирует именно этот файл |
| `Error: Duplicate resources` и `[mipmap-hdpi-v4/ic_launcher] …ic_launcher.png` рядом с `…ic_launcher.webp` | исполняется копия workflow **r21**: она положила свои `.png` рядом с иконками Flutter в `.webp`, и aapt2 увидел два ресурса с одним именем | обновите `.github/workflows/build-apk.yml` до r22 — шаг сам удаляет `.webp` перед копированием и падает раньше Gradle, если дубль остался |
| `Unresolved reference 'ic_launcher_foreground'` в `BoxService.kt` (и следом `setCategory`) | исполняется копия workflow **r22**: она удаляла `ic_launcher*` из `drawable*`, а на `R.drawable.ic_launcher_foreground` ссылается код уведомления сервиса | обновите `.github/workflows/build-apk.yml` и папку `logo/android` (в ней появился `drawable-nodpi/ic_launcher_foreground.png`) до r23 |
| иконка на телефоне осталась прежней | лаунчер закэшировал старую картинку, либо APK не переустанавливался | удалите приложение и поставьте APK заново; если не помогло — проверьте в логе шаг `The launcher icon is the Eclipse one` и строку `ok: icon and roundIcon …` |
| `missing go.sum entry for module …` при сборке ядра | граф зависимостей изменился сильнее, чем ожидалось (новая версия зависимости из вендоренной библиотеки) | пришлите лог — добавлю версии в `go.sum` отдельным шагом |

Пока `Verify` красный, `Build` **не начнётся** — это и есть смысл быстрого job-а.

## Шаг 8. Скачать результат

На странице запуска (не в логе, а внизу страницы job-а) раздел **Artifacts**:

- `hiddify-openconnect-apk-v5.9.15-<sha>.zip` — то, что нужно;
- `toolchain-log-v5.9.15-<sha>` — версии инструментов, если понадобится разбираться.

GitHub всегда отдаёт артефакт zip-ом. Внутри:

```
Hiddify-openconnect-arm64.apk        ← для телефона
Hiddify-openconnect-arm7.apk         ← старые 32-битные ARM
Hiddify-openconnect-x86_64.apk       ← эмулятор
Hiddify-openconnect-universal.apk    ← все архитектуры
SHA256SUMS
toolchain.txt
app/build/app/outputs/flutter-apk/…  ← те же APK под исходными именами
```

Хеш в имени артефакта — это коммит `hiddify-app`, из которого собрано: по нему
всегда видно, что именно вы поставили. Артефакты хранятся 14 дней.

### Начиная с r12 тот же APK кладётся в Release

Последний шаг job-а `Build` выполняет `gh release` и создаёт (или обновляет) релиз с
тегом `openconnect-v5.9.15-<номер сборки>` (сейчас `openconnect-v5.9.15-1.6`): файлы `Hiddify-openconnect-arm64.apk`, остальные
архитектуры, `SHA256SUMS`. Отличия от артефакта:

| | Артефакт прогона | Файл релиза |
|---|---|---|
| ссылка | только со страницы прогона, требует входа | постоянная `…/releases/download/openconnect-v5.9.15-1.6/…` |
| срок | 14 дней (`retention-days`) | пока не удалите релиз |
| после нового прогона | появляется новый zip | файлы в том же релизе **заменяются** (`--clobber`), второго релиза не появляется |

Релиз помечен `prerelease` — он не становится «последним релизом» репозитория и
не путается с официальными сборками.

Одно требование к настройкам репозитория: права токена. В **Settings → Actions → General →
Workflow permissions** должно быть выбрано **Read and write permissions** (иначе
шаг упадёт с `Resource not accessible by integration`). В файле это уже
прописано: `permissions: contents: read` по умолчанию и `contents: write`
только у job-а `Build` — больше ни на что права не расширяются.

Если репозиторий **приватный**, прямая ссылка на файл релиза отдаётся только
после входа в GitHub, поэтому телефон по ней ничего не скачает. Варианты: скачать
APK на компьютере и передать на телефон (или `adb install`), либо сделать релиз
в публичном репозитории. В самом APK пароля и секрета нет — они в профиле,
который вы вводите в приложении, — но сам файл сборки станет доступен всем.

### Если публикации в релиз нет (r11 и раньше) — положить руками

1. Со страницы прогона скачать артефакт `hiddify-openconnect-apk-v5.9.15-<sha>.zip`,
   распаковать.
2. В репозитории: **Releases → Draft a new release** → тег `openconnect-v5.9.15-<номер сборки>`
   (сейчас `openconnect-v5.9.15-1.6`)
   (создать из коммита прогона) → загрузить перетаскиванием `Hiddify-openconnect-arm64.apk`
   и `SHA256SUMS` → поставить галочку **Set as a pre-release** → **Publish release**.
3. Тот же результат из консоли (если стоит `gh` и вы залогинены):

```bash
gh release create openconnect-v5.9.15-1.6 out/*.apk out/SHA256SUMS \
  --title "Hiddify v5.9.15 + OpenConnect" --prerelease --generate-notes
```

## Шаг 9. Проверить скачанное

```bash
unzip hiddify-openconnect-apk-v5.9.15-*.zip -d hiddify-out
cd hiddify-out
sha256sum -c SHA256SUMS
```

Если рядом есть Android build-tools (Linux):

```bash
apksigner verify --print-certs Hiddify-openconnect-arm64.apk   # ждём CN=Android Debug
aapt2 dump badging Hiddify-openconnect-arm64.apk | head -3      # ждём package: name='app.hiddify.com'
```

## Шаг 10. Установить

1. **Сначала удалите официальный Hiddify** с телефона: `applicationId` тот же —
   `app.hiddify.com`, — а подпись другая, поэтому установка поверх не пройдёт.
2. Передайте APK на телефон (кабель, облако, Telegram «в сохранённые»).
3. Откройте файл, разрешите установку из этого источника.
4. Если не уверены в архитектуре — ставьте `universal`.

Через adb, если есть:

```bash
adb uninstall app.hiddify.com   # если официальный ещё стоит
adb install -r Hiddify-openconnect-arm64.apk
```

### Чтобы новые APK вставали поверх старых: свой ключ подписи

Без своего ключа каждый запуск Actions подписывает APK заново созданным debug-ключом
раннера. Подпись каждый раз другая, поэтому Android отказывается обновлять приложение —
приходится удалять его, а вместе с ним профили.

Свой ключ заводится один раз:

```bash
keytool -genkeypair -v -keystore hiddify-release.keystore -alias hiddify \
  -keyalg RSA -keysize 4096 -validity 10000 -storepass 'ПАРОЛЬ' -keypass 'ПАРОЛЬ'
base64 -w0 hiddify-release.keystore > hiddify-release.keystore.b64
```

Затем в репозитории: **Settings → Secrets and variables → Actions → New repository secret**,
четыре секрета:

| Секрет | Значение |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | содержимое `hiddify-release.keystore.b64` (одной строкой) |
| `ANDROID_KEYSTORE_PASSWORD` | пароль хранилища (`-storepass`) |
| `ANDROID_KEY_ALIAS` | `hiddify` (имя ключа, `-alias`) |
| `ANDROID_KEY_PASSWORD` | пароль ключа (`-keypass`) |

Файл `hiddify-release.keystore` в репозиторий не кладите и после заведения секретов удалите.
Если секретов нет, сборка идёт как раньше — с предупреждением в логе шага «Sign with the
permanent key». Первый APK с новым ключом ставится только после удаления предыдущего: подпись
у него уже другая.

## Шаг 11. Проверить саму фичу

1. Скопируйте ссылку в буфер обмена:

   ```
   openconnect://user:pass@vpn.example.com:443#Имя
   openconnect://user:pass@vpn.example.com:443?flavor=anyconnect&group=staff&insecure=0#Имя
   ```

2. В приложении: добавление профиля → **из буфера обмена** (или QR-код).
3. Профиль должен появиться в списке с типом **OpenConnect**. Это значит, что
   Dart-часть патча работает.
4. Подключитесь. Если соединение не поднимается — дело уже в параметрах вашего
   сервера (flavor, group, cookie, fingerprint), а не в сборке: смотрите журнал
   ядра в приложении.

**Ссылки для импорта.** Без секрета — обычный сервер, камуфляж выключен. С секретом —
сервер с `camouflage = true`: он принимает клиента только по адресу с секретом и без него
ответит `401` ещё до проверки пароля.

```
# 0. Минимум: адрес и учётные данные, больше ничего.
openconnect://user:pass@vpn.example.com:443#Имя

# 0a. Сертификат сервера самоподписанный:
#     insecure=1 — разрешены ненадёжные сервера.
openconnect://user:pass@vpn.example.com:443?insecure=1#Имя
```

```
# 1. Секрет параметром — понятнее всего и безопасно при любых символах.
openconnect://user:pass@vpn.example.com:443?secret=СЕКРЕТ

# 2. Секрет и самоподписанный сертификат вместе.
openconnect://user:pass@vpn.example.com:443?secret=СЕКРЕТ&insecure=1

# 3. Голый ключ вместо secret= — так секрет стоит в URL сервера, https://host/?СЕКРЕТ.
openconnect://user:pass@vpn.example.com:443?СЕКРЕТ
```

Проверка та же, что для CLI: если `echo | openconnect --protocol=anyconnect
--user=user --passwd-on-stdin 'https://vpn.example.com/?СЕКРЕТ'` подключается, секрет
верный — остаётся перенести его в ссылку для приложения. Ответ `401` в журнале ядра
почти всегда означает, что секрет не тот или ссылка без него: сервер отвечает `401`
ещё до проверки пароля.

Если в журнале ядра `unknown field "camouflage_secret"` — установлен APK, собранный
**до** патча камуфляжа: поле понимает только новая сборка, нужен APK из нового прогона
workflow.

### Самоподписанный сертификат сервера

Если в журнале ядра

```
ERROR endpoint/openconnect[Имя § 0]: client terminated: send AnyConnect authentication request:
Post "https://ХОСТ:443?СЕКРЕТ": tls: failed to verify certificate: x509: certificate signed by unknown authority
```

то секрет уже уходит (он виден в URL), а клиент не доверяет сертификату сервера — так
почти всегда у ocserv на роутере, где стоит самоподписанный сертификат. Два способа:

1. Разрешить любой сертификат — в ссылку добавить `insecure=1`:

   ```
   openconnect://user:pass@ХОСТ:443?secret=СЕКРЕТ&insecure=1#Имя
   ```

   Трафик остаётся зашифрованным, но подлинность сервера не проверяется — годится, когда
   адрес ваш и канал до него не перехватывается.

2. Закрепить сертификат (лучше): `fingerprint=sha256/БАЗА64` — тогда проверка подписи
   пропускается, но сертификат должен совпасть побайтово. Значение берётся так:

   ```bash
   openssl s_client -connect ХОСТ:443 -servername ХОСТ </dev/null 2>/dev/null \
     | openssl x509 -outform der | openssl dgst -sha256 -binary | openssl base64
   ```

### Самая частая опечатка в ссылке: схема написана дважды

Схема в ссылке одна — `openconnect://`. Писать ещё и `https://` перед адресом нельзя:

```
openconnect://user:pass@https://vpn.example.com:443?secret=СЕКРЕТ   ← неверно
openconnect://user:pass@vpn.example.com:443?secret=СЕКРЕТ           ← верно
```

В первом случае адрес сервера определяется как `https://https:` — хостом становится
слово `https`, а настоящий адрес с портом уходит в путь и теряется. Приложение
профиль создаёт, а подключение падает на резолве имени (`no such host` в журнале ядра),
что легко принять за «сервер не отвечает» или «мешает версия сервера». Начиная с этой
версии конвертер такую ссылку отвергает прямо при импорте с текстом
`the address must be host:port without a scheme`, а не отдаёт пустой endpoint.

Отличить «сервер живой, но ссылка кривая» просто: открыть адрес браузере как
`https://ХОСТ:ПОРТ/?СЕКРЕТ`. Если ocserv отвечает XMLом

```xml
<config-auth client="vpn" type="auth-request">
  <auth id="main"><message>Please enter your username.</message>…
```

— сервер работает, TLS на месте и **секрет принят** (с `camouflage = true` без секрета
ответ был бы `401`), и виновата только ссылка или версия приложения на телефоне.

## Шаг 12. Повторные запуски

- **Другой тег:** Run workflow → `ref: v5.9.14`. Патчи рассчитаны на v5.9.15, так
  что `Verify`, скорее всего, отвалится на применении — это ожидаемо и безопасно.
- **Повторить упавшую сборку:** страница запуска → **Re-run failed jobs** (не
  тратит время на уже прошедший `Verify`).
- **Отменить:** новый запуск того же `ref` автоматически отменяет предыдущий
  (в workflow задан `concurrency`), либо **Cancel workflow**.
- **Лимиты:** публичный репозиторий — бесплатно; приватный — минуты плана,
  хранение артефактов 14 дней.

## Чего делать не нужно

- Не добавляйте секреты и signing keys — debug-подписи достаточно.
- Не переименовывайте `build-apk.yml`: на имя файла завязаны команды `gh workflow run`.
- Не удаляйте папку `patches/`: workflow берёт патчи из вашего репозитория, а не из интернета.
- Форк `hiddify-app` не нужен: workflow сам клонирует upstream по тегу.
