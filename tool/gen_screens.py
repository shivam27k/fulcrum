"""Frames raw phone captures for the store (1080x1920; Play rejects taller than 2:1).
Captures come from `flutter build apk -t lib/main_demo.dart`, saved in build/shots."""
import base64, io
from PIL import Image
from gen_logo import shot, IVORY, TOP, LOW
L, D = ('#E6F1EF', '#FFE0CF', '#0C2E33'), (TOP, LOW, IVORY)
for n, (f, text, (a, b, ink)) in enumerate([
    ('d1', 'Your next workout, ready to start', L),
    ('e2', 'See every move in 3D', D),
    ('f1', 'Log a set in one tap', D),
    ('h0', 'Animate your own exercises', L),
    ('d2', '49 exercises with form cues', L),
    ('d3', 'Watch your progress', L),
    ('d4', 'Daily targets that fit you', L),
    ('e1', 'Easy on the eyes at night', D)], 1):
    im = Image.open(f'build/shots/{f}.png').convert('RGB').crop((0, 84, 1080, 2340))
    buf = io.BytesIO(); im.save(buf, 'PNG')
    src = base64.b64encode(buf.getvalue()).decode()
    shot(f'''<div style="position:relative;width:1080px;height:1920px;overflow:hidden;background:linear-gradient({a},{b});font-family:Archivo;color:{ink}">
<div style="position:absolute;left:80px;right:80px;top:84px;height:170px;display:flex;align-items:center;text-wrap:balance;font-size:70px;line-height:1.1;font-weight:800;font-stretch:112%;letter-spacing:-1px"><span>{text}</span></div>
<img src="data:image/png;base64,{src}" style="position:absolute;left:150px;top:310px;width:780px;border-radius:52px 52px;border:10px solid #0C2E33;box-sizing:border-box"></div>''',
         1080, 1920, f'store/graphics/phone-{n}.png')
