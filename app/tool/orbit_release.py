#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""Prepare an isolated Android checkout for an Ateyolv Orbit release."""
from pathlib import Path
import json
import subprocess
import sys
import zipfile

APP = Path(__file__).resolve().parents[1]
ANDROID = APP / 'android/app/src'
RES = ANDROID / 'main/res'
KOTLIN = 'kotlin/io/github/ccch1mneyyy/dsh_app'
NAME = 'Ateyolv Orbit'


def replace(path, old, new):
    data = path.read_text()
    if old not in data:
        raise ValueError(f'{path}: missing {old!r}')
    path.write_text(data.replace(old, new))


def identity():
    gradle = APP / 'android/app/build.gradle.kts'
    replace(gradle, 'else -> "DSH Go"', f'else -> "{NAME}"')
    for file in ('i18n/AppStrings.kt', 'icons/PictureShortcutPlugin.kt', 'phone/PhonePromptUi.kt'):
        replace(ANDROID / 'main' / KOTLIN / file, 'DSH Go', NAME)
    icons = ANDROID / 'test' / KOTLIN / 'icons'
    replace(icons / 'PictureShortcutsTest.kt', 'DSH Go', NAME)
    replace(icons / 'LauncherManifestTest.kt', 'DSH Go\\"', NAME + '\\"')
    replace(icons / 'LauncherManifestTest.kt', '"DSH Go", AppStrings.APP_NAME', f'"{NAME}", AppStrings.APP_NAME')
    for folder in ('values', 'values-zh'):
        for path in (RES / folder).glob('*strings.xml'):
            text = path.read_text()
            updated = text.replace('DSH Go', NAME).replace('鲸鱼娘', '星芽').replace('Whale girl', 'Sprig')
            if updated != text:
                path.write_text(updated)
    info = APP / 'lib/state/app_info.dart'
    replace(info, "import '../update/update_config.dart' show updateMirrorOrigin, updateRepo;\n", '')
    replace(info, "name = 'DSH Go'", f"name = '{NAME}'")
    replace(info, "wordmark = 'DSH'", "wordmark = 'Orbit'")
    replace(info, 'The only official download channels for DSH Go.', 'Source and releases of the independently signed build.')
    replace(info, 'officialRepo = updateRepo;', "officialRepo = 'Ateyolv/dsh-Go';")
    replace(info, "officialWebsiteHost = 'go.chimneys.ai';", "officialWebsiteHost = '$officialRepoHost/releases';")
    replace(info, 'officialWebsiteUrl = updateMirrorOrigin;', "officialWebsiteUrl = '$officialRepoUrl/releases';")


def translations():
    strings = {
        'shellOfficialChannelsTitle': ('关于这个版本', 'About this build'),
        'shellOfficialChannelsMessage': ('Ateyolv Orbit 是 DSH Go 的独立修改版，使用不同签名。请从下方仓库下载并核对校验值。', 'Ateyolv Orbit is an independently signed fork of DSH Go. Download it from the repository below and verify the checksum.'),
        'shellOfficialDownloadSection': ('源码和发行版', 'Source and releases'),
        'shellOfficialGithubRepo': ('修改版源代码', 'Fork source code'),
        'shellOfficialWebsite': ('下载发行版', 'Download releases'),
        'shellOfficialAuthorSection': ('DSH Go 原作者 · {author}', 'Original DSH Go author · {author}'),
        'stateAppDisclaimer': ('基于 DSH Go 与 DeepSeek Harness 的独立修改版 · 非官方应用', 'Independent fork of DSH Go, built on DeepSeek Harness · Unofficial app'),
        'appSlogan': ('把灵感带在身边', 'Take your ideas with you'),
        'botsPetDeepy': ('小轨 Orbi', 'Orbi'), 'botsPetWhaleGirl': ('星芽 Sprig', 'Sprig'),
        'botsPetPinkFish': ('橙芒 Lumi', 'Lumi'), 'botsPetSource': ('来自 Ateyolv Orbit', 'From Ateyolv Orbit'),
    }
    for index, locale in enumerate(('zh', 'en')):
        pending = set(strings)
        for path in (APP / 'lib/l10n/parts').glob(f'*_{locale}.arb'):
            data = json.loads(path.read_text())
            changed = False
            for key, value in data.items():
                if not isinstance(value, str) or key.startswith('@'):
                    continue
                if key in strings:
                    value = strings[key][index]
                    pending.remove(key)
                elif key.startswith(('phone', 'access', 'shellUsage', 'engineAccountReturn', 'slimStep', 'systemActions', 'stateDiagnostics', 'updateInstall')) or key == 'hubAbout':
                    value = value.replace('DSH Go', NAME)
                if value != data[key]:
                    data[key] = value
                    changed = True
            if changed:
                path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n')
        if pending:
            raise ValueError(f'Missing translations: {pending}')
    for file in ('pet_pack_test.dart', 'pet_parts_test.dart'):
        path = APP / 'test/pets' / file
        replace(path, 'Deepy 小鲸鱼', '小轨 Orbi')
        replace(path, '鲸娘', '星芽 Sprig')
    replace(APP / 'test/pets/pet_parts_test.dart', '来自 DSH-TUI', '来自 Ateyolv Orbit')
    subprocess.run([sys.executable, 'tool/l10n_merge.py', '--no-gen'], cwd=APP, check=True)


def drawings():
    painter = APP / 'lib/ui/launch/whale_painter.dart'
    painter.write_bytes((APP / 'tool/orbit_launch.dart.in').read_bytes())
    badge = APP / 'lib/ui/settings/voxel_badge.dart'
    source = badge.read_text()
    start = source.index('    // 2. Front Relief:')
    end = source.index('    // 3. 7×5', start)
    source = source[:start] + '''    // Ringed planet in two layers of enamel.
    const planet = [
      '......WWW.......',
      '....WWWWWWW...TT',
      '...WWWWWWWWW.TT.',
      '...WWWWWWW.TTT..',
      '..T.WWW.TTTT....',
      '.TT..TTTT.WW....',
      'TTTTTT..WWW.....',
      'TT...WWWWW......',
      '.......WW.......',
    ];
    for (final (row, line) in planet.indexed) {
      for (var i = 0; i < line.length; i++) {
        if (line[i] == '.') continue;
        final ring = line[i] == 'T';
        setV(3 + i, 13 + row, 3, ring ? _Mat.ledOn : _Mat.stampInk);
        if (ring) setV(3 + i, 13 + row, 4, _Mat.ledOn);
      }
    }

''' + source[end:]
    badge.write_text(source.replace('`deepy-whale` relief', 'planet relief').replace('`DSH`', '`ORBIT`').replace("_stampBackText('DSH',", "_stampBackText('ORBIT',"))


def paths():
    for group in ('pets', 'star', 'whale'):
        yield from (APP / 'assets' / group).rglob('*.*')


def prepare():
    targets = [*paths(), *(APP / 'assets/brand').glob('*.svg'), *RES.glob('mipmap-*/ic_launcher*'),
               *RES.glob('drawable/ic_launcher*'), RES / 'drawable/ic_stat_dsh.xml',
               *RES.glob('drawable-nodpi/companion_widget_*.png'), APP / 'lib/ui/shell/brand_glyph.g.dart']
    before = {p: p.read_bytes() for p in targets}
    for tool in ('orbit_brand.py', 'orbit_art.py'):
        subprocess.run([sys.executable, '-B', APP / 'tool' / tool], check=True)
    for path, original in before.items():
        if original == path.read_bytes():
            raise ValueError(f'Original artwork still present: {path}')
    print('Replaced artwork and manifests:', len(before))
    identity()
    drawings()
    translations()


def verify(apk):
    with zipfile.ZipFile(apk) as archive:
        members = set(archive.namelist())
        expected = {'assets/flutter_assets/' + path.relative_to(APP).as_posix(): path for path in paths()}
        if len(expected) != 80:
            raise ValueError('Unexpected number of Orbit assets')
        for name, path in expected.items():
            if archive.read(name) != path.read_bytes():
                raise ValueError(f'APK asset differs: {name}')
        if any(n.endswith('/companion/whale-girl.zip') for n in members):
            raise ValueError('Licensed companion pack present')
        if {n.split('/')[1] for n in members if n.startswith('lib/') and n.endswith('.so')} != {'arm64-v8a'}:
            raise ValueError('Unexpected ABI')
        for name in ('lib/arm64-v8a/libapp.so', 'lib/arm64-v8a/libflutter.so', 'lib/arm64-v8a/libtawcroot.so', 'assets/runtime/manifest.json'):
            if name not in members:
                raise ValueError(f'Missing {name}')
        print('All 80 Flutter artwork files match. ARM64 runtime and native libraries present.')


if __name__ == '__main__':
    if len(sys.argv) == 1:
        prepare()
    else:
        verify(sys.argv[1])
