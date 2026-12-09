#!/usr/bin/env python3
"""NAVOD.md -> docs/navod.html (+ docs/IonoTTY-navod.pdf přes headless Chrome).

Použití: python3 tools/build_navod.py [--pdf]
Potřebuje pandoc; pro PDF google-chrome/chromium a fonty Lora + Montserrat.
"""
import re, subprocess, sys, shutil, os, html
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
md, out = os.path.join(root, 'NAVOD.md'), os.path.join(root, 'docs', 'navod.html')
body = subprocess.run(['pandoc', md, '-f', 'gfm', '-t', 'html5', '--section-divs'],
                      check=True, capture_output=True, text=True).stdout
# GitHub alerts (> [!TIP] ...) -> .note / .warning boxy
labels = {'NOTE': ('note', 'Poznámka'), 'TIP': ('note', 'Tip'), 'IMPORTANT': ('note', 'Důležité'),
          'WARNING': ('warning', 'Upozornění'), 'CAUTION': ('warning', 'Pozor')}
def alert(m):
    cls, lab = labels[m.group(1)]
    return f'<div class="{cls}"><span class="label">{lab}</span><p>{m.group(2).strip()}</p></div>'
body = re.sub(r'<blockquote>\s*<p>\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\]\s*(.*?)</p>\s*</blockquote>',
              alert, body, flags=re.S)
body = body.replace('src="docs/', 'src="')   # HTML leží v docs/
title = re.search(r'<h1[^>]*>(.*?)</h1>', body).group(1)
page = f'''<!DOCTYPE html>
<html lang="cs"><head><meta charset="utf-8">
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
if '--pdf' in sys.argv:
    chrome = shutil.which('google-chrome') or shutil.which('chromium') or shutil.which('chromium-browser')
    pdf = os.path.join(root, 'docs', 'IonoTTY-navod.pdf')
    subprocess.run([chrome, '--headless', '--no-sandbox', '--disable-gpu', '--no-pdf-header-footer',
                    '--run-all-compositor-stages-before-draw', '--virtual-time-budget=10000',
                    f'--print-to-pdf={pdf}', 'file://' + out], check=True, capture_output=True)
    print('wrote', pdf)
