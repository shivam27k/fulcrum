"""Writes store/privacy-policy.html from lib/ui/privacy.dart."""
import html, pathlib, re
s = pathlib.Path('lib/ui/privacy.dart').read_text(encoding='utf-8')
rows = re.findall(r"^  \('(.*?)', '(.*)'\),$", s, re.M)
assert len(rows) == 10
body = ''.join(f'<h2>{html.escape(h)}</h2>\n<p>{html.escape(b)}</p>\n' for h, b in rows)
pathlib.Path('store/privacy-policy.html').write_text(f'''<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Fulcrum privacy policy</title>
<style>body{{max-width:42rem;margin:0 auto;padding:2.5rem 1.25rem 4rem;font:1.05rem/1.6 system-ui,sans-serif;color:#0C2E33;background:#fff}}h1{{font-size:2rem;line-height:1.2}}h2{{font-size:1.2rem;margin:2rem 0 .25rem}}p{{margin:0}}</style>
<h1>Fulcrum privacy policy</h1>
<p>This policy covers Fulcrum, the workout app for Android.</p>
{body}</html>
''', encoding='utf-8', newline='\n')
