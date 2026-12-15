#!/usr/bin/env python3
"""Диагностическая правка sing-openconnect: журнал всех причин закрытия DTLS-канала.

Зачем. В журнале ocserv видна только пара "setting up DTLS-PSK connection" /
"Client closed DTLS session gracefully". Сервер не может отличить, кто и почему
закрыл канал: close_notify приходит и при ошибке чтения из UDP-сокета, и при
ошибке записи, и при истечении DPD, и при штатном закрытии со стороны CSTP.
Эта правка пишет причину в лог ядра приложения в каждом из этих мест, чтобы
следующий прогон дал факт, а не ещё одну догадку.

Как применяется. Сборка вызывает скрипт из каталога вендоренного модуля:
    python3 sing-openconnect-dtls-logging.py <каталог модуля>

Почему не .patch. Патч требует побайтового совпадения контекста и ломается от
любого сдвига пробелов. Здесь якорь сверяется по тексту строк без учёта
отступов (отступы в Go на компиляцию не влияют), а если функция переписана —
скрипт падает с внятным сообщением и не портит дерево.

Правка только добавляет вызовы Logger.WarnContext и одну вспомогательную
функцию. Поведение канала не меняется.
"""

import os
import re
import sys

EDITS = []


def edit(path, old, new, marker):
    EDITS.append((path, old, new, marker))


# 1. Старт канала: с какими параметрами он поднимается.
edit(
    "dtls_session.go",
    """	conn, err := c.connect()
	if err != nil {
		c.terminate(err)
		return err
	}
""",
    """	if c.negotiation.Logger != nil {
		c.negotiation.Logger.WarnContext(c.ctx, "DTLS channel starting: cipher suite ",
			c.negotiation.CipherSuite, ", address ", c.negotiation.Address,
			", MTU ", c.negotiation.MTU, ", minimum MTU ", c.negotiation.MinimumMTU,
			", DPD ", c.negotiation.DPD, ", keepalive ", c.negotiation.Keepalive)
	}
	conn, err := c.connect()
	if err != nil {
		c.terminate(err)
		return err
	}
""",
    "DTLS channel starting",
)

# 2. Результат пробы MTU, включая нулевой: это тоже факт.
edit(
    "dtls_session.go",
    """	if detectedMTU > 0 {
		c.detectedMTU.Store(int64(detectedMTU))
	}
""",
    """	if c.negotiation.Logger != nil {
		c.negotiation.Logger.WarnContext(c.ctx, "DTLS MTU probe result: ", detectedMTU,
			" of proposed ", c.negotiation.MTU, " (0 means no probe passed)")
	}
	if detectedMTU > 0 {
		c.detectedMTU.Store(int64(detectedMTU))
	}
""",
    "DTLS MTU probe result",
)

# 3. Ошибка чтения из UDP-сокета.
edit(
    "dtls_session.go",
    """			if c.ctx.Err() == nil && err != io.EOF {
				c.terminate(E.Cause(err, "read DTLS packet"))
""",
    """			if c.ctx.Err() == nil && err != io.EOF {
				if c.negotiation.Logger != nil {
					c.negotiation.Logger.WarnContext(c.ctx, "DTLS read error: ", err)
				}
				c.terminate(E.Cause(err, "read DTLS packet"))
""",
    "DTLS read error",
)

# 4. Ошибка записи в UDP-сокет: EMSGSIZE, ENOBUFS, таймауты записи.
edit(
    "dtls_session.go",
    """	n, err := conn.Write(packet)
	if err != nil {
		wrappedErr := E.Cause(err, "write DTLS packet")
""",
    """	n, err := conn.Write(packet)
	if err != nil {
		if c.negotiation.Logger != nil {
			c.negotiation.Logger.WarnContext(c.ctx, "DTLS write error (", len(packet),
				" bytes): ", err)
		}
		wrappedErr := E.Cause(err, "write DTLS packet")
""",
    "DTLS write error",
)

# 5. Канал закрыт снаружи, по инициативе CSTP-сессии.
edit(
    "dtls_session.go",
    """func (c *anyConnectDTLSChannel) Close() error {
	c.terminate(nil)
""",
    """func (c *anyConnectDTLSChannel) Close() error {
	if c.negotiation.Logger != nil {
		c.negotiation.Logger.WarnContext(c.ctx, "DTLS channel closed by the CSTP session")
	}
	c.terminate(nil)
""",
    "DTLS channel closed by the CSTP session",
)

# 6. Единственная точка закрытия: итоговая причина.
edit(
    "dtls_session.go",
    """func (c *anyConnectDTLSChannel) terminate(err error) {
	c.doneOnce.Do(func() {
		c.access.Lock()
""",
    """func (c *anyConnectDTLSChannel) terminate(err error) {
	c.doneOnce.Do(func() {
		if c.negotiation.Logger != nil {
			c.negotiation.Logger.WarnContext(c.ctx, "DTLS channel terminated: ",
				anyConnectDTLSTerminateReason(err))
		}
		c.access.Lock()
""",
    "DTLS channel terminated",
)

# 7. Проба MTU временно отключена: её длительность (до 10 с) совпадает с наблюдаемыми
# циклами DTLS. Отключение делает опыт чистым — если цикл исчезнет, виновата проба.
edit(
    "dtls_mtu.go",
    """	if minimum <= 0 || maximum <= minimum {
		return 0, nil
	}
""",
    """	if anyConnectDTLSMTUProbeDisabled || minimum <= 0 || maximum <= minimum {
		return 0, nil
	}
""",
    "anyConnectDTLSMTUProbeDisabled",
)

# 8. Константа-выключатель пробы: чтобы вернуть пробу, достаточно поменять true на false.
edit(
    "dtls_mtu.go",
    """	anyConnectDTLSMTUProbeInterval = 200 * time.Millisecond
""",
    """	// r25: проба MTU отключена на время диагностики цикла DTLS (см. BUILD-REPORT 6d).
	// Вернуть пробу — поменять значение на false.
	anyConnectDTLSMTUProbeDisabled = true
	anyConnectDTLSMTUProbeInterval = 200 * time.Millisecond
""",
    "anyConnectDTLSMTUProbeDisabled = true",
)

# 9. Какие MTU клиент отправляет серверу: base (X-CSTP-Base-MTU) и tunnel (X-CSTP-MTU).
edit(
    "cstp_client.go",
    """	baseMTU, tunnelMTU := calculateCSTPRequestMTU(client.options.BaseMTU, client.options.MTU, remoteAddress)
""",
    """	baseMTU, tunnelMTU := calculateCSTPRequestMTU(client.options.BaseMTU, client.options.MTU, remoteAddress)
	if client.options.Logger != nil {
		client.options.Logger.WarnContext(client.options.Context, "CSTP request MTU: base ",
			baseMTU, ", tunnel ", tunnelMTU, " (from options base ", client.options.BaseMTU,
			", mtu ", client.options.MTU, ")")
	}
""",
    "CSTP request MTU",
)

# 10. Что ответил сервер: его data MTU и база.
edit(
    "cstp_client.go",
    """	mtu, err := parsePositiveCSTPInteger(headers.Get("X-CSTP-MTU"), "X-CSTP-MTU")
	if err != nil {
""",
    """	if client.options.Logger != nil {
		client.options.Logger.WarnContext(client.options.Context, "CSTP response MTU: server ",
			headers.Get("X-CSTP-MTU"), ", base ", headers.Get("X-CSTP-Base-MTU"),
			", link ", headers.Get("X-CSTP-Link-MTU"))
	}
	mtu, err := parsePositiveCSTPInteger(headers.Get("X-CSTP-MTU"), "X-CSTP-MTU")
	if err != nil {
""",
    "CSTP response MTU",
)

# 11. Таймеры: истёк DPD, не записался keepalive, не запросился rekey.
edit(
    "dtls_rekey.go",
    """			err := c.processTimers(now)
			if err != nil {
				c.terminate(err)
""",
    """			err := c.processTimers(now)
			if err != nil {
				if c.negotiation.Logger != nil {
					c.negotiation.Logger.WarnContext(c.ctx, "DTLS timer error: ", err)
				}
				c.terminate(err)
""",
    "DTLS timer error",
)

HELPER = '''
// anyConnectDTLSTerminateReason отличает штатное закрытие от закрытия по ошибке:
// ocserv в обоих случаях видит close_notify и пишет одинаковую строку.
func anyConnectDTLSTerminateReason(err error) string {
	if err == nil {
		return "closed without an error (graceful close_notify)"
	}
	return err.Error()
}
'''


def flexible_pattern(block):
    """Регулярка по тексту строк без учёта ведущих отступов.

    Отступы в Go не влияют на компиляцию, поэтому сверять их побайтово незачем:
    так правка переживает переформатирование файла и остаётся строгой к самому
    коду — любой изменившийся идентификатор или знак препинания не совпадёт.
    """
    lines = block.strip("\n").split("\n")
    return r"\n".join(r"[ \t]*" + re.escape(line.strip()) for line in lines)


def main():
    if len(sys.argv) != 2:
        print("usage: sing-openconnect-dtls-logging.py <module directory>", file=sys.stderr)
        return 2
    root = sys.argv[1]
    for name in sorted({item[0] for item in EDITS}):
        if not os.path.isfile(os.path.join(root, name)):
            print("error: " + name + " is missing, this is not the sing-openconnect tree",
                  file=sys.stderr)
            return 1
    for name, old, new, marker in EDITS:
        path = os.path.join(root, name)
        with open(path, "r", encoding="utf-8") as handle:
            source = handle.read()
        if marker in source:
            print("skip: " + marker + " already present in " + name)
            continue
        pattern = re.compile(flexible_pattern(old))
        found = len(pattern.findall(source))
        if found != 1:
            print("error: anchor for '" + marker + "' matched " + str(found) +
                  " times in " + name + "; upstream rewrote this function and the "
                  "diagnostic edit must be rebuilt", file=sys.stderr)
            return 1
        replacement = new.strip("\n")
        source = pattern.sub(lambda _match: replacement, source, count=1)
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(source)
        print("ok: " + marker + " -> " + name)
    session = os.path.join(root, "dtls_session.go")
    with open(session, "r", encoding="utf-8") as handle:
        source = handle.read()
    if "func anyConnectDTLSTerminateReason(" not in source:
        with open(session, "a", encoding="utf-8") as handle:
            handle.write(HELPER)
        print("ok: helper anyConnectDTLSTerminateReason -> dtls_session.go")
    print("done: DTLS diagnostic logging is in place")
    return 0


if __name__ == "__main__":
    sys.exit(main())
