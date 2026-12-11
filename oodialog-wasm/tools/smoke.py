import subprocess, sys, time
from playwright.sync_api import sync_playwright
srv = subprocess.Popen(["node","site/serve.mjs","site","--port","8011"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(1.5)
try:
    with sync_playwright() as p:
        b = p.chromium.launch()
        pg = b.new_page()
        pg.on("console", lambda m: print("console:", m.text))
        pg.on("pageerror", lambda e: print("pageerror:", e))
        pg.goto("http://localhost:8011/")
        pg.wait_for_function("document.getElementById('greeting').textContent.startsWith('Hello')", timeout=60000)
        print(pg.inner_text("#greeting"))
        pg.click("#clicker"); pg.click("#clicker"); time.sleep(1)
        print(pg.inner_text("#clicks"))
        b.close()
finally:
    srv.terminate()
