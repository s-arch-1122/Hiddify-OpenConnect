# Hiddify v5.9.15 + OpenConnect: сборка APK

Перед запуском стоит прочитать `BUILD-REPORT.md`: там список мест, где патчи и
сборка могут разойтись с тегом (в первую очередь — есть ли openconnect в
завендоренном sing-box), и как это проверить за пару минут.

1. Создайте на GitHub новый репозиторий (публичный удобнее: у публичных
   репозиториев минуты Actions бесплатны и не тратят квоту) и загрузите в него
   содержимое этой папки (`.github/`, `patches/` и `logo/`; из `logo` сборке нужен
   только каталог `android` — это иконка приложения).
2. Вкладка **Actions** → **Build patched Hiddify APK** → **Run workflow**.
   Сначала отработает быстрая проверка `Verify the patches` (3–5 минут): она
   применяет патчи, убеждается, что ядро знает openconnect, собирает конвертер и
   гоняет его тесты. Если она красная — полная сборка не начнётся, и это
   сэкономит час ожидания.
3. Через 40–90 минут на странице запуска появится артефакт
   `hiddify-openconnect-apk-<ref>-<sha>`. Внутри:
   - `Hiddify-openconnect-arm64.apk` — для телефонов (почти все современные);
   - `Hiddify-openconnect-arm7.apk` — для старых 32-битных ARM;
   - `Hiddify-openconnect-x86_64.apk` — для эмулятора;
   - `Hiddify-openconnect-universal.apk` — все архитектуры в одном файле, если не
     уверены, что нужно;
   - те же файлы под исходными именами сборки (`app/build/...`), `SHA256SUMS` и
     `toolchain.txt` с версиями инструментов.

   Скачайте артефакт, распакуйте и поставьте нужный APK. Тот же APK начиная с r12
   попадает в **Releases** под тегом `openconnect-v5.9.15` — там постоянная ссылка,
   файл не удаляется через 14 дней, а повторный прогон заменяет файл в том же релизе.
   Для этого в настройках репозитория должно быть разрешено
   Settings → Actions → General → **Read and write permissions**.

Собирать без GitHub Actions, на своей Linux-машине: `./build-local.sh`
(проверит, что установлено, и пройдёт те же шаги). Пошаговая инструкция с
установкой JDK 17, Android SDK/NDK, Go и Flutter, разбором лога и таблицей
типичных ошибок — в `SETUP-LOCAL.md`.

APK подписан debug-ключом: при установке разрешите «установку из неизвестных источников».
Его нельзя поставить поверх официального Hiddify (другая подпись), сначала удалите тот.

Формат ссылки для импорта (из буфера обмена или QR):
`openconnect://user:pass@vpn.example.com:443?flavor=anyconnect&group=staff&insecure=0#Имя`
Параметры: flavor (anyconnect, gp, fortinet, f5, pulse, nc), group, cookie, sni, insecure,
fingerprint, no_udp, pfs, mtu, user_agent, os, hostname, ipv6_off, secret.
Синонимы, которые понимает парсер: `protocol` = flavor, `user`/`password` можно передать
в query вместо userinfo, `pin` = fingerprint, `no_ipv6` = ipv6_off.

Флаги (`insecure`, `no_udp`, `pfs`, `ipv6_off`, `no_ipv6`) можно писать без значения:
`?no_udp&pfs` — то же, что `?no_udp=1&pfs=1`. Явный `=0` (или `false`) выключает флаг,
поэтому `?insecure=0` означает «проверять сертификат».

Если на сервере ocserv включён камуфляж (`camouflage = true`), в ссылку добавляется
секрет — так же, как он входит в URL сервера:

```
openconnect://ПОЛЬЗОВАТЕЛЬ:ПАРОЛЬ@server.com:443?flavor=anyconnect&secret=СЕКРЕТ
openconnect://ПОЛЬЗОВАТЕЛЬ:ПАРОЛЬ@server.com:443?secret=12345678&insecure=1 # insecure=1 - разрешены ненадёжные сервера
openconnect://ПОЛЬЗОВАТЕЛЬ:ПАРОЛЬ@server.com:443?СЕКРЕТ          # как https://host/?СЕКРЕТ
```

Голый ключ в query (`?...&СЕКРЕТ`) распознаётся как секрет, только если это не имя
известного параметра. Секрет подмешивается в query каждого запроса к серверу, а в самом
поле server его нет. Это требует патча sing-box и вендоренного sing-openconnect —
подробности и ограничения в `BUILD-REPORT.md`, раздел «Камуфляж ocserv».
