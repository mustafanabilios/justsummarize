"""Original music for the campaign videos, synthesised from scratch (no samples, no licences needed).
python3 music.py out.wav <seconds> '{"bpm":104,"gold":[3.1],"hits":[4.6],"end":26.5}'
gold: bell chords on gold-line moments. hits: whooshes on cuts. end: final chord where the end card lands."""
import json, sys, wave
import numpy as np
out, T, cfg = sys.argv[1], float(sys.argv[2]), json.loads(sys.argv[3] if len(sys.argv) > 3 else "{}")
SR = 48000; N = int(SR * T); L = np.zeros(N); R = np.zeros(N)
rng = np.random.default_rng(int(cfg.get("bpm", 104)) * 7 + int(T))
mtof = lambda m: 440 * 2 ** ((m - 69) / 12)
def add(sig, start, pan=0.0, gain=1.0):
    i = int(start * SR)
    if i >= N: return
    j = min(N, i + len(sig)); s = sig[: j - i] * gain
    L[i:j] += s * np.sqrt(0.5 * (1 - pan)); R[i:j] += s * np.sqrt(0.5 * (1 + pan))
def tone(f, dur, kind):
    n = int(dur * SR); t = np.arange(n) / SR
    if kind == "pluck":
        x = np.sin(2*np.pi*f*t) + .35*np.sin(4*np.pi*f*t) + .1*np.sin(6*np.pi*f*t); return x*np.exp(-t*6.5)*np.minimum(1, t/0.004)
    if kind == "bell":
        x = np.sin(2*np.pi*f*t) + .5*np.sin(2*np.pi*2.76*f*t)*np.exp(-t*3) + .25*np.sin(2*np.pi*5.4*f*t)*np.exp(-t*6); return x*np.exp(-t*1.5)
    if kind == "pad":
        x = sum(np.sin(2*np.pi*f*(1+d)*t + p) for d, p in [(-.004, 0), (0, 1), (.005, 2)])/3 + .2*np.sin(4*np.pi*f*t)
        return x*np.clip(np.minimum(t/min(.6, dur/3), (dur-t)/.7), 0, 1)
    if kind == "bass":
        return (np.sin(2*np.pi*f*t) + .2*np.sin(4*np.pi*f*t))*np.exp(-t*2.2)*np.minimum(1, t/.01)
def kick():
    n = int(.35*SR); t = np.arange(n)/SR; f = 50 + 90*np.exp(-t*28); return np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t*9)
def hat(dec=60):
    n = int(.08*SR); x = np.diff(np.concatenate([[0], rng.standard_normal(n)])); return x*np.exp(-np.arange(n)/SR*dec)*.5
def whoosh(dur=.6):
    n = int(dur*SR); x = rng.standard_normal(n); k = 24; x = np.convolve(x, np.ones(k)/k, "same"); t = np.arange(n)/SR
    return x*np.sin(np.pi*t/dur)**2*3
bpm = cfg.get("bpm", 104); beat = 60/bpm; bar = 4*beat
end = cfg.get("end", T - 3.5); golds = cfg.get("gold", []); first = min(golds) if golds else min(2.4, end)
key = [0, 3, 5, 7][int(bpm) % 4]
chords = [[60, 64, 67, 71], [57, 60, 64, 67], [53, 57, 60, 64], [55, 59, 62, 67]]
bass = [36, 33, 29, 31]
# Intro: a rising drone and accelerating ticks up to the first gold moment.
n = int(first*SR); t = np.arange(n)/SR
d = tone(mtof(45+key), first+.2, "pad"); add(d*np.linspace(0.2, 1, len(d)), 0, 0, .3)
tk, gap = 0.0, .34
while tk < first - .05:
    add(hat(55), tk, .3 if int(tk*10) % 2 else -.3, .5); tk += gap; gap = max(.07, gap*.86)
# Groove from the first gold moment to the end card.
k, tp = 0, first
while tp < end:
    ch = [c + key for c in chords[k % 4]]
    add(tone(mtof(ch[0]-12), bar+.4, "pad"), tp, -.2, .15); add(tone(mtof(ch[2]), bar+.4, "pad"), tp, .2, .11)
    add(tone(mtof(bass[k % 4]+key), bar, "bass"), tp, 0, .4); add(tone(mtof(bass[k % 4]+key), beat*1.5, "bass"), tp+2.5*beat, 0, .22)
    arp = [ch[0]+12, ch[1]+12, ch[2]+12, ch[3]+12, ch[2]+12, ch[1]+12, ch[3]+12, ch[2]+12]
    for i, m in enumerate(arp):
        if tp + i*beat/2 < end: add(tone(mtof(m), .5, "pluck"), tp+i*beat/2, -.5 if i % 2 else .5, .15)
    for b in range(4):
        if tp + b*beat < end: add(kick(), tp+b*beat, 0, .48); add(hat(70), tp+b*beat+beat/2, .35, .28)
    k += 1; tp += bar
for g in golds:
    for m, p in [(84, -.4), (88, .4), (91, 0), (95, .2), (72, 0)]: add(tone(mtof(m+key), 3.0, "bell"), g, p, .2)
for h in cfg.get("hits", []): add(whoosh(.55), h - .3, 0, .3)
# End card: an open chord and a bell.
for m, p in [(48, 0), (55, -.3), (60, .3), (64, -.2), (67, .2), (71, 0)]: add(tone(mtof(m+key), T-end+.2, "pad"), end, p, .15)
for m, p in [(84, -.3), (91, .3), (96, 0)]: add(tone(mtof(m+key), 3.2, "bell"), end+.05, p, .18)
add(kick(), end, 0, .6)
fl = int(1.0*SR); fade = np.ones(N); fade[-fl:] = np.linspace(1, 0, fl)**1.5
L *= fade; R *= fade; m = max(np.abs(L).max(), np.abs(R).max(), 1e-9)
L = np.tanh(L/m*1.4)/np.tanh(1.4)*.7; R = np.tanh(R/m*1.4)/np.tanh(1.4)*.7
with wave.open(out, "wb") as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.stack([L, R], 1)*32767).astype("<i2").tobytes())
