#!/usr/bin/env python3
"""Renderiza las pantallas HTML a PNG 1440x900 (2x)."""
import os
from playwright.sync_api import sync_playwright

BASE = os.path.dirname(os.path.abspath(__file__))
SHOTS = ["producto", "checkout", "asistente", "admin-catalogo"]

def launch(p):
    for opts in ({}, {"executable_path": "/usr/bin/chromium"}, {"channel": "chrome"}):
        try:
            return p.chromium.launch(**opts)
        except Exception:
            continue
    raise RuntimeError("No hay Chromium disponible")

with sync_playwright() as p:
    browser = launch(p)
    page = browser.new_page(viewport={"width": 1440, "height": 900}, device_scale_factor=2)
    for name in SHOTS:
        page.goto(f"file://{BASE}/{name}.html")
        page.wait_for_load_state("networkidle")
        page.wait_for_timeout(400)
        out = f"{BASE}/out/{name}.png"
        page.screenshot(path=out)
        h = page.evaluate("document.documentElement.scrollHeight")
        print(f"{name}: {out} (scrollHeight={h})")
    browser.close()
