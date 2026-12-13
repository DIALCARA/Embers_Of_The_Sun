"""Lista los textos literales que parecen visibles para el jugador y aún no pasan por tr().
Uso: python tools/i18n_candidates.py [archivos...]   (por defecto core/ y scenes/)"""
import re, sys, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
LIT = re.compile(r'"((?:[^"\\]|\\.)*)"')
SKIP_LINE = re.compile(r'^\s*#|push_error|push_warning|print\(|preload\(|load\(|get_node|has_method|@export')


def texty(s):
    if not re.search(r'[A-Za-zÁÉÍÓÚáéíóúñÑ]', s):
        return False
    if re.search(r'res://|user://|^#[0-9a-fA-F]{3,8}$|^%?[a-z_0-9]+$|^[a-z_]+(\.[a-z_]+)+$', s):
        return False
    return bool(re.search(r'[ áéíóúñÁÉÍÓÚ¡¿…]', s) or re.match(r'[A-ZÁÉÍÓÚ¡¿]', s))


def scan(path):
    out = []
    for n, line in enumerate(path.read_text(encoding='utf-8').splitlines(), 1):
        if SKIP_LINE.search(line):
            continue
        for m in LIT.finditer(line):
            s = m.group(1)
            before = line[:m.start()].rstrip()
            after = line[m.end():].lstrip()
            if '#' in line[:m.start()] and line[:m.start()].count('"') % 2 == 0 and re.search(r'\s#', line[:m.start()]):
                break  # comentario al final de la línea
            if not texty(s):
                continue
            if before.endswith('tr(') or before.endswith('I18n.t('):
                continue
            if after.startswith(':') and not after.startswith('::'):
                continue  # clave de diccionario
            if re.search(r'(==|!=|\bin|has\(|get\(|erase\()\s*$', before):
                continue
            out.append((n, m.start(), s))
    return out


if __name__ == '__main__':
    files = [pathlib.Path(a).resolve() for a in sys.argv[1:]] or sorted(
        list((ROOT / 'core').glob('*.gd')) + list((ROOT / 'scenes').rglob('*.gd')))
    for f in files:
        for n, c, s in scan(f):
            print(f"{f.relative_to(ROOT).as_posix()}:{n}:{c}: {s}")
