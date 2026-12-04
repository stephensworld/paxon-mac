#!/usr/bin/env python3
"""TNC simulator for testing Paxon without hardware.

Speaks the WA8DED hostmode of a TNC2 on a pseudo terminal. A connect on one
channel is looped back to another free channel of the same TNC, so one running
Paxon talks to itself: what it sends on one channel it receives on the other.

    tncsim.py <link> [<logdir>]

<link> becomes a symbolic link to the terminal; enter it as port in Paxon
(registry value 'Port' of the device). With <logdir> the data sent on every
channel is written to <logdir>/chan<n>.bin and a protocol to <logdir>/tnc.log.
"""

import os
import select
import sys
import time
import tty

CHANNELS = 4          # channels 1..4, channel 0 is the monitor / unproto channel


class Tnc:
    def __init__(self, logdir):
        self.logdir = logdir
        self.mycall = {n: 'NOCALL' for n in range(CHANNELS + 1)}
        self.peer = {}                     # channel -> channel it is linked with
        self.path = {}                     # channel -> call shown by 'C'
        self.queue = {n: [] for n in range(CHANNELS + 1)}   # (code, bytes)
        self.monitor = False
        self.count = 0

    def log(self, text):
        if self.logdir:
            with open(os.path.join(self.logdir, 'tnc.log'), 'a') as f:
                f.write('%8.3f %s\n' % (time.time() % 100000, text))

    # --- responses -------------------------------------------------------

    @staticmethod
    def ok():
        return 0, b''

    @staticmethod
    def text(s):
        return 1, s.encode('latin-1')

    @staticmethod
    def error(s):
        return 2, s.encode('latin-1')

    # --- commands --------------------------------------------------------

    def command(self, ch, cmd):
        s = cmd.decode('latin-1')
        if ch == 255 or ch > CHANNELS:
            return self.error('INVALID CHANNEL NUMBER')
        if s == '\x01\x01' or not s:
            return self.error('INVALID COMMAND: ?')
        c, arg = s[0].upper(), s[1:].strip()
        if c == 'G':
            if self.queue[ch]:
                return self.queue[ch].pop(0)
            return self.ok()
        self.log('cmd  ch%d %r' % (ch, s))
        if c == 'V':
            return self.text('TNC2 simulator (Paxon test)')
        if c == '#':
            return self.error('INVALID COMMAND: #')
        if c == 'I':
            if arg:
                self.mycall[ch] = arg.upper()
                return self.ok()
            return self.text(self.mycall[ch])
        if c == 'L':
            status = sum(1 for q in self.queue[ch] if q[0] == 3)
            frames = sum(1 for q in self.queue[ch] if q[0] == 7)
            state = 4 if ch in self.peer else 0
            return self.text('%d %d 0 0 0 %d' % (status, min(frames, 9), state))
        if c == '@':
            if arg.upper().startswith('B'):
                return self.text('1000')
            return self.ok()
        if c == 'O':
            return self.text('4') if not arg else self.ok()
        if c == 'F':
            return self.text('40') if not arg else self.ok()
        if c == 'M':
            self.monitor = arg.upper() not in ('N', '')
            return self.ok()
        if c == 'C':
            return self.connect(ch, arg)
        if c == 'D':
            return self.disconnect(ch)
        return self.ok()

    def connect(self, ch, arg):
        if not arg:
            if ch in self.peer:
                return self.text(self.path[ch])
            return self.text('CHANNEL NOT CONNECTED')
        if ch == 0:
            return self.ok()               # unproto destination
        if ch in self.peer:
            return self.error('CHANNEL ALREADY CONNECTED')
        if ':' in arg[:3]:
            arg = arg.split(':', 1)[1]
        call = arg.split()[0].upper()
        free = [m for m in range(1, CHANNELS + 1) if m != ch and m not in self.peer]
        if not free:
            self.queue[ch].append((3, ('(%d) BUSY fm %s' % (ch, call)).encode()))
            return self.ok()
        m = free[0]
        self.peer[ch], self.peer[m] = m, ch
        self.path[ch], self.path[m] = call, self.mycall[ch]
        self.mycall[m] = call
        self.queue[ch].append((3, ('(%d) CONNECTED to %s' % (ch, call)).encode()))
        self.queue[m].append((3, ('(%d) CONNECTED to %s' % (m, self.mycall[ch])).encode()))
        self.log('link ch%d <-> ch%d' % (ch, m))
        return self.ok()

    def disconnect(self, ch):
        if ch in self.peer:
            m = self.peer.pop(ch)
            self.peer.pop(m, None)
            self.queue[ch].append((3, ('(%d) DISCONNECTED fm %s' % (ch, self.path[ch])).encode()))
            self.queue[m].append((3, ('(%d) DISCONNECTED fm %s' % (m, self.path[m])).encode()))
            self.log('unlink ch%d, ch%d' % (ch, m))
        return self.ok()

    # --- data ------------------------------------------------------------

    def data(self, ch, payload):
        if ch > CHANNELS:
            return self.error('INVALID CHANNEL NUMBER')
        if ch not in self.peer:
            if ch == 0:
                return self.ok()           # unproto frame: sent into the void
            return self.error('CHANNEL NOT CONNECTED')
        m = self.peer[ch]
        self.queue[m].append((7, payload))
        if self.logdir:
            with open(os.path.join(self.logdir, 'chan%d.bin' % ch), 'ab') as f:
                f.write(payload)
        if self.monitor:
            self.count = (self.count + 1) % 8
            head = 'fm %s to %s ctl I%d%d pid F0' % (self.mycall[ch], self.path[ch], self.count, self.count)
            self.queue[0].append((5, head.encode()))
            self.queue[0].append((6, payload))
        return self.ok()


def frame(ch, code, payload):
    if code == 0:
        return bytes([ch, 0])
    if code in (6, 7):
        return bytes([ch, code, len(payload) - 1]) + payload
    return bytes([ch, code]) + payload + b'\0'


def main():
    link = sys.argv[1]
    logdir = sys.argv[2] if len(sys.argv) > 2 else None
    if logdir:
        os.makedirs(logdir, exist_ok=True)
    master, slave = os.openpty()
    tty.setraw(slave)
    if os.path.islink(link):
        os.unlink(link)
    os.symlink(os.ttyname(slave), link)
    tnc = Tnc(logdir)
    tnc.log('terminal ' + os.ttyname(slave))
    buf = b''
    while True:
        r, _, _ = select.select([master], [], [], 1.0)
        if not r:
            # an incomplete frame that is not continued is noise (resync bytes)
            buf = b''
            continue
        try:
            chunk = os.read(master, 4096)
        except OSError:
            time.sleep(0.05)
            continue
        if not chunk:
            time.sleep(0.05)
            continue
        buf += chunk
        while len(buf) >= 3:
            ch, flag, n = buf[0], buf[1], buf[2] + 1
            if flag > 1:                   # not a hostmode frame: terminal mode input
                buf = buf[1:]
                continue
            if len(buf) < 3 + n:
                break
            payload, buf = buf[3:3 + n], buf[3 + n:]
            if flag == 1:
                code, answer = tnc.command(ch, payload)
            else:
                code, answer = tnc.data(ch, payload)
            os.write(master, frame(ch, code, answer))


if __name__ == '__main__':
    main()
