"""Makes addon/Glasswright/Drops.lua from LibForeverLoot's data. Usage: drops.py <LibForeverLoot folder>"""
import json, os, re, sys
here = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'addon', 'Glasswright')
data = json.load(open(os.path.join(sys.argv[1], 'dataset', 'forever-loot.json'), encoding='utf-8'))
notice = open(os.path.join(sys.argv[1], 'LICENSE'), encoding='utf-8').read().strip()
q = lambda s: '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'
known = {int(m) for m in re.findall(r'^  \[(\d+)\] = \{', open(os.path.join(here, 'Bosses.lua'), encoding='utf-8').read(), re.M)}
drops, fights, new, shared = {}, {}, {}, []
for place in data['instances']:
    of = [i for b in place['bosses'] if b['kind'] == 'shared' for i, _ in b['loot'] if data['items'].get(str(i), {}).get('quality', 0) >= 2]
    if of: shared.append((place['name'], of, sorted({c for b in place['bosses'] if b['kind'] in ('boss', 'rare') for c in b.get('creatures', [])})))
    for b in place['bosses']:
        if b['kind'] not in ('boss', 'rare') or not b.get('creatures'): continue
        ids = [i for i, _ in b['loot'] if data['items'].get(str(i), {}).get('quality', 0) >= 2]
        for c in b['creatures']:
            drops.setdefault(c, []).extend(i for i in ids if i not in drops.get(c, []))
        if b.get('encounter'): fights[b['encounter']] = b['creatures']
        if place['map'] not in known: new.setdefault(place['map'], (place['name'], []))[1].append((b['creatures'][0], b['name']))
out = ['-- Glasswright: what each boss drops, by the creature\'s own number, and the bosses of the places that are new in Forever.',
  '-- From LibForeverLoot (https://github.com/Danpiel/LibForeverLoot), cut down to the lists, used under its licence, below. Its drops as players saw them are',
  '-- data from Efficient Games (https://efficient.games), CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/); the rest from AllTheThings,',
  '-- the guild Chain Reaction and, where those have nothing, AtlasLoot Forever\'s lists.', '--[[', notice, ']]', 'local ADDON, LL = ...', 'LL.DROPS = {']
out += [f'  [{c}] = "{",".join(map(str, i))}",' for c, i in sorted(drops.items()) if i]
out += ['}', '-- The game\'s number for a fight, and the creatures it is with: the same in every language.', 'LL.FIGHTS = {']
out += [f'  [{e}] = {{ {", ".join(map(str, c))} }},' for e, c in sorted(fights.items())]
out += ['}', '-- What more than one boss of a place drops, and the bosses there. A wing counts as a place.', 'LL.SHARED = {']
out += [f'  {{ "{",".join(map(str, i))}", {{ {", ".join(map(str, c))} }} }},      -- {n}' for n, i, c in shared]
out.append('}')
for m, (name, bosses) in sorted(new.items()):
    out.append(f'LL.BOSSES[{m}] = {{ ' + ', '.join(f'{{ {i}, {q(n)} }}' for i, n in bosses) + f' }}      -- {name}')
open(os.path.join(here, 'Drops.lua'), 'w', encoding='utf-8', newline='\n').write('\n'.join(out) + '\n')
