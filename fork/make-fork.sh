#!/usr/bin/env bash
# Собирает форк sing-openconnect из upstream и правок кита: один коммит на одну тему.
# Правки берутся из patches/: пять готовых патчей накладываются по порядку.
# Запускать на машине, где есть git, go и gofmt; результат — обычный репозиторий,
# который можно запушить к себе и дальше держать правки коммитами, а не патчами.
#
#   ./make-fork.sh [каталог-назначения]
#
# Каталог по умолчанию — sing-openconnect-fork рядом с китом.
set -euo pipefail

KIT="$(cd "$(dirname "$0")/.." && pwd)"
UPSTREAM="${UPSTREAM:-https://github.com/SagerNet/sing-openconnect}"
REV="${REV:-89c742e0821531676bad77d32587031b117f4351}"
DEST="${1:-$(dirname "$KIT")/sing-openconnect-fork}"

say() { printf '\n== %s\n' "$*"; }
die() { printf 'ошибка: %s\n' "$*" >&2; exit 1; }

command -v git >/dev/null || die "нет git"
command -v gofmt >/dev/null || die "нет gofmt (нужен Go)"

if [ -e "$DEST" ]; then
  die "$DEST уже существует — удалите или укажите другой каталог"
fi

say "клонирование $UPSTREAM @ $REV"
git clone --quiet "$UPSTREAM" "$DEST"
git -C "$DEST" checkout --quiet "$REV"
git -C "$DEST" checkout --quiet -b "kit-1.6"

commit() { # $1 = сообщение
  git -C "$DEST" add -A
  if git -C "$DEST" diff --cached --quiet; then
    die "пустой коммит: $1"
  fi
  git -C "$DEST" -c user.name="kit" -c user.email="kit@localhost" commit --quiet -m "$1"
  printf '   %s\n' "$(git -C "$DEST" log -1 --format='%h %s')"
}

say "0/5 запас в хвосте пакета (из ветки dev)"
git -C "$DEST" apply "$KIT/patches/sing-openconnect-rear-headroom.patch"
commit "Add packet rear headroom (upstream 7a7f321)"

say "1/5 секрет камуфляжа"
git -C "$DEST" apply "$KIT/patches/sing-openconnect-camouflage.patch"
gofmt -w "$DEST/options.go" "$DEST/oidc.go" "$DEST/camouflage_secret_test.go"
commit "camouflage secret: raw query value, sent only to the server host, hidden in errors"

say "2/5 проба MTU DTLS"
git -C "$DEST" apply "$KIT/patches/sing-openconnect-dtls-mtu.patch"
gofmt -w "$DEST/dtls_mtu.go"
commit "DTLS MTU probe: 200 ms window, three tries, a failed probe is not fatal"

say "3/5 автоопределение MTU (поведение)"
git -C "$DEST" apply "$KIT/patches/sing-openconnect-auto-mtu.patch"
gofmt -w "$DEST/cstp_client.go" "$DEST/mtu_egress_linux.go" "$DEST/mtu_egress_other.go"
commit "auto MTU: take the egress interface MTU from the kernel when bmtu is not set"

say "4/5 диагностика (журнал)"
git -C "$DEST" apply "$KIT/patches/sing-openconnect-diagnostics.patch"
gofmt -w "$DEST/dtls_session.go" "$DEST/dtls_rekey.go" "$DEST/cstp_client.go"
commit "diagnostics: log every DTLS exit path, MTU numbers and the IPv6 threshold at debug level"

say "проверка"
( cd "$DEST" && gofmt -l . | sed 's/^/   gofmt: /' ; go vet ./... )
( cd "$DEST" && go test -count=1 ./... )

cat <<EOF

Готово. Коммиты:
$(git -C "$DEST" log --oneline "$REV"..HEAD | sed 's/^/  /')

Дальше:
  1. создайте пустой репозиторий на GitHub (можно приватный) и запушьте:
       git -C "$DEST" remote add fork git@github.com:ВАШ-ЛОГИН/sing-openconnect-fork.git
       git -C "$DEST" push -u fork kit-1.6
  2. пришлите коммит (git -C "$DEST" rev-parse HEAD) — кит переведут на форк:
     в workflow появится SING_OPENCONNECT_FORK, и правка кода скриптом уйдёт из сборки.
EOF
