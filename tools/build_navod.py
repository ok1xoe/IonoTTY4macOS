#!/usr/bin/env python3
"""Guide Markdown -> docs/*.html (+ PDF via headless Chrome), cs/en/de.

NAVOD.md -> docs/navod.html, docs/IonoTTY-navod.pdf
GUIDE.md -> docs/guide.html, docs/IonoTTY-guide.pdf
ANLEITUNG.md -> docs/anleitung.html, docs/IonoTTY-Anleitung.pdf

Použití: python3 tools/build_navod.py [--pdf]
Potřebuje pandoc; pro PDF google-chrome/chromium a fonty Lora + Montserrat.
"""
import re, subprocess, sys, shutil, os, html
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LANGS = [
    ('NAVOD.md', 'navod', 'IonoTTY-navod.pdf', 'cs',
     {'NOTE': 'Poznámka', 'TIP': 'Tip', 'IMPORTANT': 'Důležité', 'WARNING': 'Upozornění', 'CAUTION': 'Pozor'}),
    ('GUIDE.md', 'guide', 'IonoTTY-guide.pdf', 'en',
     {'NOTE': 'Note', 'TIP': 'Tip', 'IMPORTANT': 'Important', 'WARNING': 'Warning', 'CAUTION': 'Caution'}),
    ('ANLEITUNG.md', 'anleitung', 'IonoTTY-Anleitung.pdf', 'de',
     {'NOTE': 'Hinweis', 'TIP': 'Tipp', 'IMPORTANT': 'Wichtig', 'WARNING': 'Warnung', 'CAUTION': 'Achtung'}),
]
LINKS = {'NAVOD.md': 'navod.html', 'GUIDE.md': 'guide.html', 'ANLEITUNG.md': 'anleitung.html'}
CLS = {'NOTE': 'note', 'TIP': 'note', 'IMPORTANT': 'note', 'WARNING': 'warning', 'CAUTION': 'warning'}

def build(mdname, stem, pdfname, lang, labels, want_pdf):
    md, out = os.path.join(root, mdname), os.path.join(root, 'docs', stem + '.html')
    body = subprocess.run(['pandoc', md, '-f', 'gfm', '-t', 'html5', '--section-divs'],
                          check=True, capture_output=True, text=True).stdout
    def alert(m):
        return (f'<div class="{CLS[m.group(1)]}"><span class="label">{labels[m.group(1)]}</span>'
                f'<p>{m.group(2).strip()}</p></div>')
    body = re.sub(r'<blockquote>\s*<p>\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\]\s*(.*?)</p>\s*</blockquote>',
                  alert, body, flags=re.S)
    body = body.replace('src="docs/', 'src="')   # HTML leží v docs/
    for k, v in LINKS.items():
        body = body.replace(f'href="{k}"', f'href="{v}"')
    title = re.search(r'<h1[^>]*>(.*?)</h1>', body).group(1)
    page = f'''<!DOCTYPE html>
<html lang="{lang}"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{re.sub("<[^>]+>", "", title)}</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Lora:wght@500;600&family=Montserrat:ital,wght@0,400;0,600;0,700;1,400&display=swap">
<link rel="stylesheet" href="navod.css">
</head><body>
{body}
</body></html>
'''
    open(out, 'w', encoding='utf-8').write(page)
    print('wrote', out)
    if want_pdf:
        chrome = shutil.which('google-chrome') or shutil.which('chromium') or shutil.which('chromium-browser')
        pdf = os.path.join(root, 'docs', pdfname)
        subprocess.run([chrome, '--headless', '--no-sandbox', '--disable-gpu', '--no-pdf-header-footer',
                        '--run-all-compositor-stages-before-draw', '--virtual-time-budget=10000',
                        f'--print-to-pdf={pdf}', 'file://' + out], check=True, capture_output=True)
        print('wrote', pdf)

for l in LANGS:
    build(*l, '--pdf' in sys.argv)
