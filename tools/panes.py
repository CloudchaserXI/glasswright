"""Finds the separate pieces of glass in each class window, and writes them into panel/scripts/glass.js, where worn armour breaks them. Usage: panes.py [folder for check pictures]"""
import cv2, numpy as np, glob, os, sys, re
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'panel')
PARTS = dict(re.findall(r"^    ([A-Z]+): \{(.*?)\},?$", open(ROOT + '/scripts/glass.js', encoding='utf-8').read().split('var PARTS = {')[1].split('};')[0], re.M))
def lights(name):                    # a light lies over the painted window, so the pieces it covers stay whole
    m = np.zeros((664, 520), np.uint8)
    for part, box in re.findall(r"(\w+): \[([^\]]+)\]", PARTS[name]):
        if name == 'PRIEST' and part != 'flame': continue        # these two are the whole window
        x, y, w, h = [round(float(n)) for n in box.split(',')]; a = cv2.imread(f'{ROOT}/art/{name.lower()}-{part}.webp', cv2.IMREAD_UNCHANGED)
        if a is None or a.shape[2] < 4: continue
        a = cv2.resize(a[:, :, 3], (w, h)); X, Y = min(520, x + w), min(664, y + h); m[y:Y, x:X] = np.maximum(m[y:Y, x:X], a[:Y - y, :X - x])
    if name == 'PRIEST': m[450:606, 96:424] = 255        # the open book
    return m > 90
ARCH = np.zeros((664, 520), np.uint8); cv2.ellipse(ARCH, (260, 182), (244, 172), 0, 180, 360, 1, -1); ARCH[182:652, 14:506] = 1
def choose(panes, name, most=15):    # large pieces, well apart, the ones by the rim first
    lit = lights(name); good = []
    for A, p in panes:
        m = np.zeros((664, 520), np.uint8); cv2.fillPoly(m, [np.int32(p)], 1); n = m.sum()
        if not n or (m & lit).sum() > n * .06 or (m & ARCH).sum() < n * .97 or min(cv2.minAreaRect(np.float32(p))[1]) < 24: continue
        good.append((A, p, p.mean(0)))
    if not good: return []
    far = lambda c: np.hypot((c[0] - 260) / 260, (c[1] - 332) / 332); first = max(range(len(good)), key=lambda k: far(good[k][2]) + min(good[k][0], 4000) / 6000); got = [first]
    while len(got) < min(most, len(good)):
        got.append(max((k for k in range(len(good)) if k not in got), key=lambda k: min(np.hypot(*(good[k][2] - good[g][2])) for g in got) / 200 + min(good[k][0], 4000) / 5000 + .3 * far(good[k][2])))
    return [(good[k][0], good[k][1]) for k in got]
out = {}
for f in sorted(glob.glob(ROOT + '/art/class-*.jpg')):
    name = os.path.basename(f)[6:-4].upper(); im = cv2.resize(cv2.imread(f), (1040, 1328)); g = cv2.GaussianBlur(cv2.cvtColor(im, cv2.COLOR_BGR2GRAY), (3, 3), 0)
    hat = cv2.morphologyEx(g, cv2.MORPH_BLACKHAT, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (17, 17)))
    lead = ((hat > np.maximum(9 if name == 'MAGE' else 14, g * (.3 if name == 'MAGE' else .42))) | (g < 26)).astype(np.uint8) * 255
    lead = cv2.morphologyEx(lead, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    n, lab, st, mid = cv2.connectedComponentsWithStats(255 - lead, connectivity=4)
    panes = []
    for k in range(1, n):
        x, y, w, h, a = st[k]
        if a < 2600 or a > 90000 or x < 12 or y < 12 or x + w > 1028 or y + h > 1316: continue
        m = (lab == k).astype(np.uint8); m = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((7, 7), np.uint8)); m = cv2.dilate(m, np.ones((5, 5), np.uint8))
        c, _ = cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
        c = max(c, key=cv2.contourArea); A = cv2.contourArea(c); hull = cv2.contourArea(cv2.convexHull(c))
        if A < 2600 or A / hull < .8: continue
        p = cv2.approxPolyDP(c, 3.2, True)[:, 0] / 2
        if len(p) > 16: continue
        panes.append((A / 4, p))
    panes = out[name] = choose(panes, name)
    if len(sys.argv) > 1:
        v = im.copy(); r = np.random.default_rng(1)
        for A, p in panes: cv2.fillPoly(v, [np.int32(p * 2)], [int(t) for t in r.integers(60, 255, 3)])
        [cv2.putText(v, str(k), tuple(int(t) for t in p.mean(0) * 2), 0, 1.2, (255, 255, 255), 3) for k, (A, p) in enumerate(panes)]; cv2.imwrite(f'{sys.argv[1]}/{name}.png', cv2.resize(cv2.addWeighted(v, .6, im, .4, 0), (520, 664)))
    print(name, len(panes))
text = '  var PANES = {\n' + ',\n'.join('    %s: "%s"' % (n, '|'.join(' '.join('%d,%d' % tuple(np.round(q)) for q in p) for A, p in v)) for n, v in out.items()) + '\n  };\n'
f = ROOT + '/scripts/glass.js'; s = open(f, encoding='utf-8').read(); s, n = re.subn(r'  var PANES = \{\n.*?\n  \};\n', lambda m: text, s, flags=re.S); assert n == 1; open(f, 'w', encoding='utf-8').write(s)
