#!/usr/bin/env python3
"""INSTALL.md -> install.html (+ INSTALL.pdf with --pdf). Needs pandoc; PDF needs Chrome/Chromium.
Usage: python3 build_docs.py [--pdf]   (run from any folder)"""
import os, re, shutil, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__))
LABELS = {'NOTE': 'Note', 'TIP': 'Tip', 'IMPORTANT': 'Important', 'WARNING': 'Warning', 'CAUTION': 'Caution'}
CLS = {'NOTE': 'note', 'TIP': 'note', 'IMPORTANT': 'note', 'WARNING': 'warning', 'CAUTION': 'warning'}

body = subprocess.run(['pandoc', os.path.join(here, 'INSTALL.md'), '-f', 'gfm', '-t', 'html5', '--section-divs'],
                      check=True, capture_output=True, text=True).stdout
body = re.sub(r'<blockquote>\s*<p>\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\]\s*(.*?)</p>\s*</blockquote>',
              lambda m: f'<div class="{CLS[m.group(1)]}"><span class="label">{LABELS[m.group(1)]}</span><p>{m.group(2).strip()}</p></div>',
              body, flags=re.S)
body = body.replace('href="INSTALL.md"', 'href="install.html"')
title = re.sub('<[^>]+>', '', re.search(r'<h1[^>]*>(.*?)</h1>', body).group(1))
page = f'''<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Lora:wght@500;600&family=Montserrat:ital,wght@0,400;0,600;0,700;1,400&display=swap">
<link rel="stylesheet" href="style.css">
</head><body>
{body}
</body></html>
'''
out = os.path.join(here, 'install.html')
open(out, 'w', encoding='utf-8').write(page)
print('wrote', out)
if '--pdf' in sys.argv:
    chrome = shutil.which('google-chrome') or shutil.which('chromium') or shutil.which('chromium-browser')
    pdf = os.path.join(here, 'INSTALL.pdf')
    subprocess.run([chrome, '--headless', '--no-sandbox', '--disable-gpu', '--no-pdf-header-footer',
                    '--run-all-compositor-stages-before-draw', '--virtual-time-budget=10000',
                    f'--print-to-pdf={pdf}', 'file://' + out], check=True, capture_output=True)
    print('wrote', pdf)
