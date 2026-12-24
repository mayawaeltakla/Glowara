#!/usr/bin/env python3
"""يطبّق هوية Glowara على مجلدي android/ وweb/ المولَّدين بـ `flutter create`.

- ينسخ الأيقونات الجاهزة من tool/icons (انظر tool/generate_icons.py).
- يضبط اسم التطبيق وألوانه في AndroidManifest.xml وweb/manifest.json وweb/index.html.

آمن للتشغيل أكثر من مرة (idempotent)، ويتجاوز بصمت ما لا يجده. لا يحتاج حزمًا
خارجية.

    python3 tool/apply_branding.py
"""
import json
import re
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ICONS = ROOT / 'tool' / 'icons'

APP_NAME = 'Glowara'
DESCRIPTION = 'Glowara — a calm space for worship, planning, study and self-care.'
THEME_COLOR = '#8A4F6E'  # الخوخي البرقوقي (primary في Serene Glow)
BACKGROUND_COLOR = '#FAF6F0'  # كريمي دافئ (canvas في Serene Glow)


def copy_android_icons() -> None:
    res = ROOT / 'android' / 'app' / 'src' / 'main' / 'res'
    if not res.is_dir():
        print('android/ غير موجود: تخطّي أيقونات Android.')
        return
    for source_dir in sorted((ICONS / 'android').glob('mipmap-*')):
        target = res / source_dir.name
        target.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source_dir / 'ic_launcher.png', target / 'ic_launcher.png')
        print(f'android: {target.relative_to(ROOT)}/ic_launcher.png')
    # أي أيقونة تكيفية (adaptive) من القالب تتغلّب على PNG في Android 8+؛ نحذفها
    # ليظهر الشعار كما صُمّم بدل أيقونة Flutter الافتراضية.
    for adaptive in res.glob('mipmap-anydpi*/ic_launcher*.xml'):
        adaptive.unlink()
        print(f'android: حُذفت الأيقونة التكيفية الافتراضية {adaptive.relative_to(ROOT)}')


def patch_android_manifest() -> None:
    manifest = ROOT / 'android' / 'app' / 'src' / 'main' / 'AndroidManifest.xml'
    if not manifest.is_file():
        return
    text = manifest.read_text(encoding='utf-8')
    patched = re.sub(r'android:label="[^"]*"', f'android:label="{APP_NAME}"', text, count=1)
    if patched != text:
        manifest.write_text(patched, encoding='utf-8')
        print(f'android: اسم التطبيق = {APP_NAME}')


LAUNCH_BACKGROUND = """<?xml version="1.0" encoding="utf-8"?>
<!-- شاشة بداية Glowara الأصلية: خلفية كريمية وأيقونة في المنتصف (قبل أن يبدأ Flutter). -->
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@color/glowara_splash_background" />
    <item>
        <bitmap android:gravity="center" android:src="@mipmap/ic_launcher" />
    </item>
</layer-list>
"""

SPLASH_COLORS = """<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="glowara_splash_background">#FAF6F0</color>
</resources>
"""

SPLASH_STYLES_V31 = """<?xml version="1.0" encoding="utf-8"?>
<resources>
    <style name="LaunchTheme" parent="@android:style/Theme.Light.NoTitleBar">
        <item name="android:windowSplashScreenBackground">@color/glowara_splash_background</item>
        <item name="android:windowSplashScreenAnimatedIcon">@drawable/glowara_splash_icon</item>
        <item name="android:windowBackground">@drawable/launch_background</item>
    </style>
</resources>
"""


def patch_android_splash() -> None:
    res = ROOT / 'android' / 'app' / 'src' / 'main' / 'res'
    if not res.is_dir():
        print('android/ غير موجود: تخطّي شاشة البداية.')
        return
    (res / 'values').mkdir(parents=True, exist_ok=True)
    (res / 'values' / 'glowara_splash.xml').write_text(SPLASH_COLORS, encoding='utf-8')
    for drawable in ('drawable', 'drawable-v21'):
        target = res / drawable
        target.mkdir(parents=True, exist_ok=True)
        (target / 'launch_background.xml').write_text(LAUNCH_BACKGROUND, encoding='utf-8')
    # أيقونة شاشة البداية (أندرويد 12+): الشعار داخل الدائرة الآمنة على خلفية شفافة.
    splash_icon = ICONS / 'android' / 'splash' / 'glowara_splash_icon.png'
    if splash_icon.is_file():
        nodpi = res / 'drawable-nodpi'
        nodpi.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(splash_icon, nodpi / 'glowara_splash_icon.png')
    (res / 'values-v31').mkdir(parents=True, exist_ok=True)
    (res / 'values-v31' / 'styles.xml').write_text(SPLASH_STYLES_V31, encoding='utf-8')
    print('android: شاشة البداية (launch_background + values-v31)')


WEB_SPLASH_MARK = 'glowara-splash'
WEB_SPLASH_STYLE = """<style id="glowara-splash-style">
    #glowara-splash{position:fixed;inset:0;z-index:99999;display:flex;flex-direction:column;
      align-items:center;justify-content:center;background:#FAF6F0;transition:opacity .35s ease}
    #glowara-splash img{width:112px;height:112px;border-radius:30px;
      box-shadow:0 10px 28px rgba(212,175,122,.28)}
    #glowara-splash span{margin-top:18px;font:800 24px/1 system-ui,sans-serif;letter-spacing:.4px;color:#8A4F6E}
    #glowara-splash.hide{opacity:0;pointer-events:none}
    @media (prefers-color-scheme:dark){#glowara-splash{background:#191216}}
  </style>"""
WEB_SPLASH_HTML = """<div id="glowara-splash" aria-hidden="true"><img src="icons/Icon-192.png" alt=""><span>Glowara</span></div>
  <script>
    (function () {
      var el = document.getElementById('glowara-splash');
      function done() { if (!el) return; el.classList.add('hide'); setTimeout(function () { if (el && el.parentNode) el.parentNode.removeChild(el); el = null; }, 450); }
      window.addEventListener('flutter-first-frame', done);
      setTimeout(done, 15000);
    })();
  </script>"""


def copy_web_icons() -> None:
    web = ROOT / 'web'
    if not web.is_dir():
        print('web/ غير موجود: تخطّي أيقونات الويب.')
        return
    shutil.copyfile(ICONS / 'web' / 'favicon.png', web / 'favicon.png')
    icons_dir = web / 'icons'
    icons_dir.mkdir(exist_ok=True)
    for icon in sorted((ICONS / 'web' / 'icons').glob('*.png')):
        shutil.copyfile(icon, icons_dir / icon.name)
    print('web: favicon.png و icons/*.png')


def patch_web_manifest() -> None:
    path = ROOT / 'web' / 'manifest.json'
    if not path.is_file():
        return
    data = json.loads(path.read_text(encoding='utf-8'))
    data.update(
        name=APP_NAME,
        short_name=APP_NAME,
        description=DESCRIPTION,
        theme_color=THEME_COLOR,
        background_color=BACKGROUND_COLOR,
    )
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print('web: manifest.json')


def patch_web_index() -> None:
    path = ROOT / 'web' / 'index.html'
    if not path.is_file():
        return
    text = path.read_text(encoding='utf-8')
    original = text
    text = re.sub(r'<title>[^<]*</title>', f'<title>{APP_NAME}</title>', text, count=1)
    text = re.sub(
        r'(<meta name="description" content=")[^"]*(")',
        rf'\g<1>{DESCRIPTION}\g<2>',
        text,
        count=1,
    )
    text = re.sub(
        r'(<meta name="apple-mobile-web-app-title" content=")[^"]*(")',
        rf'\g<1>{APP_NAME}\g<2>',
        text,
        count=1,
    )
    if 'name="theme-color"' not in text:
        text = text.replace(
            '<meta charset="UTF-8">',
            f'<meta charset="UTF-8">\n  <meta name="theme-color" content="{THEME_COLOR}">',
            1,
        )
    if WEB_SPLASH_MARK not in text:
        text = text.replace('</head>', f'  {WEB_SPLASH_STYLE}\n</head>', 1)
        text = re.sub(r'(<body[^>]*>)', lambda m: f'{m.group(1)}\n  {WEB_SPLASH_HTML}', text, count=1)
    if text != original:
        path.write_text(text, encoding='utf-8')
        print('web: index.html')


def main() -> None:
    copy_android_icons()
    patch_android_manifest()
    patch_android_splash()
    copy_web_icons()
    patch_web_manifest()
    patch_web_index()


if __name__ == '__main__':
    main()
