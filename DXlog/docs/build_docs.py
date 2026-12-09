#!/usr/bin/env python3
"""INSTALL.md / INSTALL_cs.md / INSTALL_de.md -> install*.html (+ INSTALL*.pdf with --pdf).
Needs pandoc; PDF needs Chrome/Chromium.
Usage: python3 build_docs.py [--pdf]   (run from any folder)"""
import os, re, shutil, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__))
LANGS = [
    ('INSTALL.md', 'install.html', 'INSTALL.pdf', 'en',
     {'NOTE': 'Note', 'TIP': 'Tip', 'IMPORTANT': 'Important', 'WARNING': 'Warning', 'CAUTION': 'Caution'}),
    ('INSTALL_cs.md', 'install_cs.html', 'INSTALL_cs.pdf', 'cs',
     {'NOTE': 'Poznámka', 'TIP': 'Tip', 'IMPORTANT': 'Důležité', 'WARNING': 'Upozornění', 'CAUTION': 'Pozor'}),
    ('INSTALL_de.md', 'install_de.html', 'INSTALL_de.pdf', 'de',
     {'NOTE': 'Hinweis', 'TIP': 'Tipp', 'IMPORTANT': 'Wichtig', 'WARNING': 'Warnung', 'CAUTION': 'Achtung'}),
]
LINKS = {l[0]: l[1] for l in LANGS}
CLS = {'NOTE': 'note', 'TIP': 'note', 'IMPORTANT': 'note', 'WARNING': 'warning', 'CAUTION': 'warning'}


def build(md, html_name, pdf_name, lang, labels, want_pdf):
    body = subprocess.run(['pandoc', os.path.join(here, md), '-f', 'gfm', '-t', 'html5', '--section-divs'],
                          check=True, capture_output=True, text=True).stdout
    body = re.sub(r'<blockquote>\s*<p>\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\]\s*(.*?)</p>\s*</blockquote>',
                  lambda m: f'<div class="{CLS[m.group(1)]}"><span class="label">{labels[m.group(1)]}</span><p>{m.group(2).strip()}</p></div>',
                  body, flags=re.S)
    for k, v in LINKS.items():
        body = body.replace(f'href="{k}"', f'href="{v}"')
    title = re.sub('<[^>]+>', '', re.search(r'<h1[^>]*>(.*?)</h1>', body).group(1))
    page = f'''<!DOCTYPE html>
<html lang="{lang}"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Lora:wght@500;600&family=Montserrat:ital,wght@0,400;0,600;0,700;1,400&display=swap">
<link rel="stylesheet" href="style.css">
</head><body>
{body}
</body></html>
'''
    out = os.path.join(here, html_name)
    open(out, 'w', encoding='utf-8').write(page)
    print('wrote', out)
    if want_pdf:
        chrome = shutil.which('google-chrome') or shutil.which('chromium') or shutil.which('chromium-browser')
        pdf = os.path.join(here, pdf_name)
        subprocess.run([chrome, '--headless', '--no-sandbox', '--disable-gpu', '--no-pdf-header-footer',
                        '--run-all-compositor-stages-before-draw', '--virtual-time-budget=10000',
                        f'--print-to-pdf={pdf}', 'file://' + out], check=True, capture_output=True)
        print('wrote', pdf)


for l in LANGS:
    build(*l, '--pdf' in sys.argv)
