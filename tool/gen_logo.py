"""Writes every logo file from one drawing. Run from the project root; needs Chrome for the PNGs."""
import base64, pathlib, subprocess, sys
from PIL import Image
R = pathlib.Path('.')
IVORY, CORAL, TOP, LOW = '#F6EFE3', '#FF8A75', '#0E555C', '#052A30'
# Every slanted edge has the same slope (5 across, 9 down), so the arms and the fulcrum share one angle.
F = 'M36,77 L36,44 A13,13 0 0 1 49,31 L75,31 L70,40 L50,40 A5,5 0 0 0 45,45 L45,49.500 L66,49.500 L61,58.500 L45,58.500 L45,77 Z'
T = 'M66,59 L76,77 L56,77 Z'
RES = R / 'android/app/src/main/res'

def put(p, s):
    p.parent.mkdir(parents=True, exist_ok=True); p.write_text(s, encoding='utf-8', newline='\n')
NS = 'xmlns:android="http://schemas.android.com/apk/res/android"'
def vec(body, dp=108, vp=108): return f'<vector {NS} android:width="{dp}dp" android:height="{dp}dp" android:viewportWidth="{vp}" android:viewportHeight="{vp}">\n{body}</vector>\n'
def path(d, c): return f'    <path android:fillColor="{c}" android:pathData="{d}"/>\n'
def fit(body, s): return f'    <group android:scaleX="{s}" android:scaleY="{s}" android:pivotX="54" android:pivotY="54">\n{body}    </group>\n'

put(RES/'drawable/ic_fg.xml', vec(path(F, IVORY)+path(T, CORAL)))
put(RES/'drawable/ic_mono.xml', vec(path(F, '#FFFFFF')+path(T, '#FFFFFF')))
put(RES/'drawable/ic_notify.xml', vec(fit(path(F, '#FFFFFF')+path(T, '#FFFFFF'), 1.95), 24))
put(RES/'drawable/ic_splash.xml', vec(path(F, IVORY)+path(T, CORAL), 240))
put(RES/'drawable/ic_bg.xml', f'<shape {NS} android:shape="rectangle"><gradient android:angle="270" android:startColor="{TOP}" android:endColor="{LOW}"/></shape>\n')
put(RES/'mipmap-anydpi-v26/ic_launcher.xml', f'<adaptive-icon {NS}>\n    <background android:drawable="@drawable/ic_bg"/>\n    <foreground android:drawable="@drawable/ic_fg"/>\n    <monochrome android:drawable="@drawable/ic_mono"/>\n</adaptive-icon>\n')
put(RES/'mipmap-anydpi/ic_launcher.xml', vec(path('M32,14 h44 a18,18 0 0 1 18,18 v44 a18,18 0 0 1 -18,18 h-44 a18,18 0 0 1 -18,-18 v-44 a18,18 0 0 1 18,-18 z', TOP)+path(F, IVORY)+path(T, CORAL), 48))
put(RES/'values/colors.xml', f'<resources><color name="brand">{TOP}</color></resources>\n')
for d in ('drawable', 'drawable-v21'):
    put(RES/d/'launch_background.xml', f'<layer-list {NS}>\n    <item android:drawable="@color/brand"/>\n    <item android:drawable="@drawable/ic_splash" android:gravity="center"/>\n</layer-list>\n')

grad = f'<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop stop-color="{TOP}"/><stop offset="1" stop-color="{LOW}"/></linearGradient></defs>'
mark = f'<path fill="{IVORY}" d="{F}"/><path fill="{CORAL}" d="{T}"/>'
def icon(r, vb='20 20 68 68'): return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{vb}" width="512" height="512">{grad}<rect x="20" y="20" width="68" height="68" rx="{r}" fill="url(#g)"/>{mark}</svg>'
put(R/'assets/logo.svg', icon(15))
font = base64.b64encode((R/'assets/fonts/Archivo.ttf').read_bytes()).decode()
css = f"@font-face{{font-family:Archivo;font-weight:100 900;font-stretch:62% 125%;src:url(data:font/ttf;base64,{font})}}body{{margin:0}}"

CHROME = r'C:\Program Files\Google\Chrome\Application\chrome.exe'
def shot(html, w, h, out, rgba=False):
    tmp = (R/'build/logo/_s.html').resolve(); put(tmp, f'<meta charset=utf-8><style>{css}</style>{html}')
    out = (R/out).resolve(); out.parent.mkdir(parents=True, exist_ok=True)
    big = tmp.with_suffix('.png')
    subprocess.run([CHROME, '--headless', '--disable-gpu', '--hide-scrollbars', f'--screenshot={big}', f'--window-size={w},{h+200}', tmp.as_uri()], check=True, capture_output=True)
    Image.open(big).convert('RGBA' if rgba else 'RGB').crop((0, 0, w, h)).save(out, optimize=True)

if __name__ == '__main__':
    shot(f'<div style="height:512px">{icon(0)}</div>', 512, 512, 'store/graphics/icon-512.png', True)
    big = f'<svg viewBox="30 24 54 60" style="position:absolute;right:64px;top:95px;height:310px">{mark}</svg>'
    shot(f'''<div style="position:relative;width:1024px;height:500px;background:linear-gradient({TOP},{LOW});overflow:hidden;font-family:Archivo">
{big}<div style="position:absolute;left:72px;top:150px;color:{IVORY}"><div style="font-size:100px;font-weight:800;font-stretch:118%;line-height:1;letter-spacing:-2px">Fulcrum</div>
<div style="font-size:33px;font-weight:450;line-height:1.35;margin-top:26px;width:480px">Plan your training, see every move and log each set.</div></div></div>''', 1024, 500, 'store/graphics/feature-1024x500.png')
