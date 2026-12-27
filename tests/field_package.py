"""Compare the private ZIP to the current local library, including every sheet."""
from pathlib import Path
import argparse
import re
import sys
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import pack_field


def verify(assets, archive):
    library = (assets / 'library.lua').read_text()
    parts = set(re.findall(r'"(field-[^"]+-pack-[0-9]+[.]lua)"', library))
    assert parts and '"moveCategories"' in library
    expected = {p.name: p.read_bytes() for p in (pack_field.ROOT / 'field_rush').iterdir()
                if p.suffix in {'.lua', '.json', '.md'}}
    expected['kernel.lua'] = (assets / 'kernel.lua').read_bytes()
    expected['library.lua'] = library.encode()
    for module in pack_field.MODULES:
        name = module + '.lua'
        assert name not in expected, name
        expected[name] = pack_field.module_source(assets, module).encode()
    images = [p.relative_to(assets).as_posix() for folder in ('body', 'effects', 'shiny')
              for p in (assets / 'assets' / folder).glob('*.png')]
    images.extend('assets/' + name for name in ('single-seed.png', 'single-pin.png', 'shiny-stars.png'))
    with ZipFile(archive) as packed:
        assert packed.testzip() is None
        files = set(packed.namelist())
        assert len(files) == len(packed.namelist())
        allowed = set(expected) | parts | set(images) | {'stock_foe.lua'}
        assert files == allowed, files ^ allowed
        for name, code in expected.items():
            assert packed.read(name) == code, name
        for name in [*parts, *images]:
            assert packed.read(name) == (assets / name).read_bytes(), name
    print('PASS package', len(files), 'files,', len(parts), 'data packs,', len(images), 'images')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--assets', type=Path, default=Path.home() / 'Library/Application Support/LOVE/kanto-rush-dev/mods/kanto_field')
    parser.add_argument('--zip', type=Path, default=pack_field.OUTPUT)
    args = parser.parse_args()
    verify(args.assets, args.zip)
