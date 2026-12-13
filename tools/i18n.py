"""Tablas de idiomas: extrae los textos del juego y sincroniza locale/<código>.json.
  python tools/i18n.py            -> añade las claves nuevas (vacías), quita las que ya no existen
                                     y dice cuántas faltan por traducir en cada idioma
  python tools/i18n.py --missing en  -> lista las claves sin traducir de un idioma
De dónde salen los textos (en español, que es el idioma fuente):
  - tr("...") e I18n.t("...") en core/ y scenes/
  - datos en constantes que se traducen al mostrarse (DATA_KEYS en los archivos de DATA_FILES)
  - text = "..." de las escenas .tscn
  - los textos del tema principal (themes/excavadora.json)"""
import json, re, sys, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
LOCALE = ROOT / 'locale'
LANGS = ['en', 'pt', 'fr', 'it', 'de', 'ru', 'tr', 'id', 'ja', 'ko', 'zh_CN', 'zh_TW']
STR = r'"((?:[^"\\]|\\.)*)"'
CALL = re.compile(r'(?:\btr|I18n\.t)\(' + STR)
DATA_FILES = ['core/achievement.gd', 'core/game_state.gd', 'core/shop.gd', 'scenes/mine/planets.gd',
              'scenes/combat/expedition_popup.gd', 'scenes/combat/descent_run.gd', 'scenes/missions_popup.gd', 'core/workshop.gd', 'scenes/inventory_popup.gd']
DATA_KEYS = re.compile(r'"(?:name|boss|style_name|kind|title|desc|line|text|effect)":\s*' + STR)
# pares [título, texto] en una línea (p. ej. Workshop.CHAPTERS)
TEXT_PAIRS = re.compile(r'^\t\t\[' + STR + r',\s*' + STR + r'\],?\s*$', re.M)
# listas de frases sueltas, una por línea (p. ej. Workshop.PAGES)
LIST_FILES = ['core/workshop.gd', 'scenes/intro/intro_cinematic.gd', 'scenes/story/prestige_cinematic.gd', 'scenes/story/gea_cinematic.gd', 'scenes/story/rescue_cinematic.gd', 'scenes/story/earth_end_cinematic.gd']
LIST_LINES = re.compile(r'^	' + STR + r',\s*$', re.M)
DATA_PAIRS = re.compile(r'\[[0-9e.]+,\s*' + STR + r'\]|\b\d+:\s*' + STR + r'|\["[a-z_]+",\s*' + STR + r'\]')
THEME = 'themes/excavadora.json'
SKIP_DATA = {'click_add', 'click_mult', 'click_pps', 'global_mult', 'minero', 'cantera', 'Vectorial', 'paid', 'gold', 'gems', 'frenzy', 'Idle', 'Generador', 'Tienes 0', '0 logros'}


def unescape(s):
    return s.replace('\\n', '\n').replace('\\t', '\t').replace('\\"', '"').replace('\\\\', '\\')


def needs_translation(s):
    """Sin palabras (solo formatos, números y símbolos) no hace falta traducir."""
    return bool(re.search(r'[A-Za-zÀ-ÿ]{2,}', re.sub(r'%[-+0-9.]*[sdf%]', '', s)))


def collect():
    keys = []

    def add(s):
        s = unescape(s)
        if s and needs_translation(s) and s not in keys and s not in SKIP_DATA:
            keys.append(s)

    for f in sorted(list((ROOT / 'core').glob('*.gd')) + list((ROOT / 'scenes').rglob('*.gd'))):
        rel = f.relative_to(ROOT).as_posix()
        text = f.read_text(encoding='utf-8')
        for m in CALL.finditer(text):
            add(m.group(1))
        if rel in DATA_FILES:
            for m in DATA_KEYS.finditer(text):
                add(m.group(1))
            for m in DATA_PAIRS.finditer(text):
                add(m.group(1) or m.group(2) or m.group(3))
        if rel in LIST_FILES:
            for m in LIST_LINES.finditer(text):
                add(m.group(1))
            for m in TEXT_PAIRS.finditer(text):
                add(m.group(1))
                add(m.group(2))
    for f in sorted((ROOT / 'scenes').rglob('*.tscn')):
        for m in re.finditer(r'^text = ' + STR, f.read_text(encoding='utf-8'), re.M):
            if re.search(r'[a-z]{3,}', m.group(1)):
                add(m.group(1))
    theme = json.loads((ROOT / THEME).read_text(encoding='utf-8'))
    add(theme['name'])
    add(theme['currency']['name'])
    add(theme['click']['label'])
    for k in ('currency', 'action', 'description'):
        add(theme['prestige'][k])
    for g in theme['generators']:
        add(g['name'])
        for n in g.get('upgrade_names', []):
            add(n)
    for u in theme.get('upgrades', []):
        add(u['name'])
        if 'description' in u:
            add(u['description'])
    return keys


def sync(keys):
    LOCALE.mkdir(exist_ok=True)
    report = []
    for lang in LANGS:
        path = LOCALE / f'{lang}.json'
        old = json.loads(path.read_text(encoding='utf-8')) if path.exists() else {}
        new = {k: old.get(k, '') for k in keys}
        path.write_text(json.dumps(new, ensure_ascii=False, indent='\t') + '\n', encoding='utf-8', newline='\n')
        missing = sum(1 for v in new.values() if not v)
        gone = len([k for k in old if k not in new])
        report.append(f'{lang:6} {len(keys) - missing:4}/{len(keys)} traducidas' + (f'  ({gone} obsoletas quitadas)' if gone else ''))
    return report


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    keys = collect()
    if len(sys.argv) > 3 and sys.argv[1] == '--fill':
        # --fill <idioma> <archivo.txt>: una traducción por línea, en el orden de las claves (\n escrito como \\n)
        lines = pathlib.Path(sys.argv[3]).read_text(encoding='utf-8').rstrip('\n').split('\n')
        if len(lines) != len(keys):
            sys.exit(f'{len(lines)} líneas para {len(keys)} claves')
        fmt = re.compile(r'%[-+0-9.]*[sdf%]')
        bad = 0
        for k, v in zip(keys, lines):
            v = v.replace('\\n', '\n')
            spec = lambda t: [f for f in fmt.findall(t) if f != '%%']  # el % literal puede ir delante (turco: %10)
            if spec(k) != spec(v.replace('%%', '')) or k.count('%%') != v.count('%%'):
                print(f'FORMATO distinto: {k!r} -> {v!r}')
                bad += 1
        if bad:
            sys.exit(1)
        path = LOCALE / f'{sys.argv[2]}.json'
        def edges(k, v):  # los espacios de los bordes se pierden fácil al escribir: se copian del español
            v = v.replace('\\n', '\n').strip(' ')
            return k[:len(k) - len(k.lstrip(' '))] + v + k[len(k.rstrip(' ')):]
        data = {k: edges(k, v) for k, v in zip(keys, lines)}
        path.write_text(json.dumps(data, ensure_ascii=False, indent='\t') + '\n', encoding='utf-8', newline='\n')
        print(f'{sys.argv[2]}: {len(data)} traducciones')
    elif len(sys.argv) > 2 and sys.argv[1] == '--merge':
        # --merge <archivo.json>: {"texto en español": {"en": "...", "pt": "...", ...}, ...}
        fmt = re.compile(r'%[-+0-9.]*[sdf%]')
        spec = lambda t: [f for f in fmt.findall(t.replace('%%', '')) if f != '%%']
        new = json.loads(pathlib.Path(sys.argv[2]).read_text(encoding='utf-8'))
        bad = [(k, l) for k, tr in new.items() for l, v in tr.items()
               if spec(k) != spec(v) or k.count('%%') != v.count('%%') or k not in keys]
        for k, l in bad:
            print(f'MAL ({l}): {k!r} -> {new[k][l]!r}' + ('' if k in keys else '  (no es una clave del juego)'))
        if bad:
            sys.exit(1)
        for lang in LANGS:
            path = LOCALE / f'{lang}.json'
            data = json.loads(path.read_text(encoding='utf-8'))
            for k, tr in new.items():
                if lang in tr:
                    data[k] = tr[lang]
            path.write_text(json.dumps(data, ensure_ascii=False, indent='\t') + '\n', encoding='utf-8', newline='\n')
        print('\n'.join(sync(keys)))
    elif len(sys.argv) > 2 and sys.argv[1] == '--missing':
        data = json.loads((LOCALE / f'{sys.argv[2]}.json').read_text(encoding='utf-8'))
        for k, v in data.items():
            if not v:
                print(json.dumps(k, ensure_ascii=False))
    else:
        print(f'{len(keys)} textos')
        print('\n'.join(sync(keys)))
