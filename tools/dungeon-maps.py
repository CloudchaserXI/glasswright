"""Makes addon/Glasswright/Maps.lua from OpenMap's tables (MIT). Usage: dungeon-maps.py <OpenMap folder>"""
import re, sys, os
from lupa.lua51 import LuaRuntime
at = os.path.join(sys.argv[1], 'Data', 'Forever')
lua = LuaRuntime(unpack_returned_tuples=True); ns = lua.table()
load = lua.eval('function(s, ns) local f = assert(loadstring(s)) setfenv(f, {}) f("x", ns) end')
for f in ('DungeonBosses', 'DungeonMaps'): load(open(os.path.join(at, f + '.lua'), encoding='utf-8').read(), ns)
notice = open(os.path.join(sys.argv[1], 'LICENSE.txt'), encoding='utf-8').read().strip()
q = lambda s: '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'
out = ['-- Glasswright: the game\'s own map of each dungeon, by the number of the place: a name for each floor and the numbers of its twelve pieces,',
  '-- and where the bosses are on it: floor, across and down. The pictures themselves are read from the player\'s own game.',
  '-- Both tables come from OpenMap (https://www.curseforge.com/wow/addons/openmap), used under its licence:', '--[[', notice, ']]', 'local ADDON, LL = ...', 'LL.MAPS = {']
for m, floors in sorted((m, f) for m, f in ns.MapDungeonMaps.items() if isinstance(m, int)):
    out.append(f'  [{m}] = {{ ' + ', '.join('{ ' + q(f.name or '') + ', "' + ','.join(str(t) for t in f.tiles.values()) + '" }' for f in floors.values()) + ' },')
out += ['}', 'LL.PLACES = {']
for m, bosses in sorted((m, b) for m, b in ns.MapDungeonBosses.items() if isinstance(m, int)):
    out.append(f'  [{m}] = {{ ' + ', '.join(f'[{q(n)}] = {{ {p[1]}, {p[2]}, {p[3]} }}' for n, p in sorted(bosses.items(), key=lambda b: (b[1][1], b[0]))) + ' },')
out.append('}')
open(os.path.join(os.path.dirname(__file__), '..', 'addon', 'Glasswright', 'Maps.lua'), 'w', encoding='utf-8', newline='\n').write('\n'.join(out) + '\n')
