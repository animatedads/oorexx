#!/usr/bin/env python3
"""oodtest.py -- run ooDialog/WASM test programs in headless Chromium.
Architecture: Tom Dyer.  Code: Claude (Fable 5.2).
Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
This program and the accompanying materials are made available under the terms of the
Common Public License v1.0, which accompanies this distribution (file LICENSE), the
licence of ooDialog itself. A copy is also at https://www.oorexx.org/license.html

usage: oodtest.py [--shots] test.rex [test.rex ...]
Each test.rex may have a test.steps file beside it, one step per line:
  wait SELECTOR | click SELECTOR | fill SELECTOR TEXT | press KEY | select SELECTOR LABEL
  shot NAME | sleep MS | eval JS | expect JS ==> VALUE
The program's output is compared with test.expect if that file exists.
Python is used here because this tool drives a browser (Playwright); the
library, its generator and its build are ooRexx.  Progress is logged per step."""
import subprocess, sys, time, os, pathlib, base64
TEXT = ('.rex', '.rc', '.h', '.cls', '.txt', '.dlg', '.inp')
BINARY = ('.bmp', '.ico', '.png', '.gif', '.jpg', '.dll', '.exe', '.res', '.cur')
from playwright.sync_api import sync_playwright
ROOT = pathlib.Path(__file__).resolve().parent.parent
PORT = 8017
def log(*a): print('oodtest:', *a, flush=True)
def start_in_own_dir(pg, rel, files):
    """Run an example with its own directory as the current directory, as its author did."""
    cwd = '/home/rexx/' + str(pathlib.PurePosixPath(rel).parent) if '/' in rel else '/home/rexx'
    mine = dict(files)
    for f in LAYER: mine[cwd + '/' + f] = files['/home/rexx/' + f]
    pg.evaluate('([prog, files, cwd]) => window.oodRun(prog, files, cwd)', [pathlib.PurePosixPath(rel).name, mine, cwd])

def sweep(tree, report):
    """Run every .rex of a tree that requires ooDialog.cls, 5 s each, and classify what happens."""
    import re, json
    for f in LAYER:
        (ROOT / 'site' / f).write_bytes((ROOT / 'dist' / f).read_bytes())
    files = {'/home/rexx/' + f: (ROOT / 'dist' / f).read_text() for f in LAYER}
    progs = []
    for x in sorted(tree.rglob('*')):
        if x.is_file() and x.suffix.lower() in BINARY:
            files['/home/rexx/' + str(x.relative_to(tree))] = {'b64': base64.b64encode(x.read_bytes()).decode()}
        if x.is_file() and x.suffix.lower() in TEXT:
            text = source_text(x)
            files['/home/rexx/' + str(x.relative_to(tree))] = text
            if x.suffix.lower() == '.rex' and re.search(r'::requires\s+["\']ooDialog.cls', text, re.I): progs.append(x)
    srv = subprocess.Popen(['node', str(ROOT / 'site/serve.mjs'), str(ROOT / 'site'), '--port', str(PORT)],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(1.2)
    rows = []
    try:
        with sync_playwright() as p:
            b = getattr(p, ENGINE).launch()
            for n, x in enumerate(progs, 1):
                rel = str(x.relative_to(tree))
                pg = b.new_page(viewport={'width': 1000, 'height': 700})
                pg.goto(f'http://localhost:{PORT}/harness.html')
                start_in_own_dir(pg, rel, files)
                state = 'timeout'
                for _ in range(25):
                    time.sleep(0.2)
                    if pg.evaluate('window.oodDone !== null'): state = 'ended'; break
                    if pg.evaluate("document.querySelector('.ood-dlg:not(.ood-msgbox)') !== null"):
                        time.sleep(0.6); state = 'dialog'; break
                    if pg.evaluate("document.querySelector('.ood-msgbox') !== null"):
                        time.sleep(0.3); state = 'message'; break
                out = ''.join(pg.evaluate('window.oodOut')).replace('\x07', '')   # (a BEL is ooRexx's beep(), which writes it to standard output here: not text)
                m = re.search(r'native function (\w+)', out)
                err = re.search(r'Error (\d+)(?:\.\d+)?:? +(.*)', out)
                todo = pg.evaluate("[...new Set([...document.querySelectorAll('.ood-todo')].map(e => e.textContent.split(' ')[0]))].join(' ')")
                outside = re.search(r'(winsystm\.cls|orexxole\.cls|OLEObject)', out, re.I)   # not ooDialog: Windows system classes and OLE
                if outside and state != 'dialog': verdict = 'outside:' + outside.group(1)
                elif m: verdict = 'native:' + m.group(1)
                elif err and state != 'dialog':
                    detail = re.search(r'Error (\d+\.\d+): +([^\n]*)', out)
                    text = ('Error ' + detail.group(1) + ' ' + detail.group(2)) if detail else out[err.start():err.start() + 90].replace('\n', ' ')
                    # a part of a larger program, started on its own: it names its files from the program's directory
                    verdict = ('component:' if re.search(r'Could not find (file|routine) "[^"]*\\', text) else 'error:') + text[:110]
                elif state == 'dialog': verdict = 'shows' + (' placeholders:' + todo if todo else '') + (' +error' if err else '')
                elif state == 'message': verdict = 'message:' + pg.evaluate("document.querySelector('.ood-msgtext').textContent").replace('\n', ' ')[:90]
                else: verdict = state
                rows.append((rel, verdict)); log(f'{n}/{len(progs)}', rel, '->', verdict[:110])
                pg.close()
            b.close()
    finally:
        srv.terminate()
    report.write_text('\n'.join(f'{a}\t{v}' for a, v in rows) + '\n')
    kinds = {}
    for _, v in rows:
        k = v.split(' ')[0] if v.startswith('native:') else v.split(':')[0].split(' ')[0]
        kinds[k] = kinds.get(k, 0) + 1
    log('sweep summary:', json.dumps(dict(sorted(kinds.items(), key=lambda kv: -kv[1]))))
    return 0

POKE_JS = """
async () => {
  // The probe of one example: use its controls as a person would, one level into the dialogs they open.
  const sleep = (ms) => new Promise(r => setTimeout(r, ms));
  const acts = [];
  const tops = () => [...document.querySelectorAll('.ood-dlg:not(.ood-child):not(.ood-msgbox)')];
  const leave = /^(ok|cancel|exit|close|quit|done|end|leave|bye|stop|finish|no|yes)\\b/i;
  const mouse = (el, type, extra) => { const r = el.getBoundingClientRect(); el.dispatchEvent(new MouseEvent(type, Object.assign({ bubbles: true, cancelable: true, clientX: r.left + Math.min(8, r.width / 2), clientY: r.top + Math.min(6, r.height / 2) }, extra || {}))); };
  const key = (el, k, code) => el.dispatchEvent(new KeyboardEvent('keydown', { key: k, keyCode: code, bubbles: true, cancelable: true }));
  async function run(base, depth) {
    const tidy = async () => {                     // close whatever an action opened; a dialog it opened is used first (one level)
      for (let i = 0; i < 6; i++) {
        await sleep(150);
        const m = [...document.querySelectorAll('.ood-msgbox')].pop();
        if (m) { m.querySelector('button.ood-c').click(); continue; }
        const menu = [...document.querySelectorAll('.ood-menu')].pop();
        if (menu) { const it = [...menu.querySelectorAll('.ood-mi:not(.ood-off)')].find(x => !leave.test(x.textContent.trim()) && !x.querySelector('.ood-sub')); if (it && !menu.dataset.poked) { menu.dataset.poked = '1'; it.click(); acts.push('menuitem'); continue; } document.querySelectorAll('.ood-menu').forEach(x => x.remove()); document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true })); continue; }
        const d = tops();
        if (d.length > base) {
          if (depth < 1 && !d[d.length - 1].dataset.poked) { d[d.length - 1].dataset.poked = '1'; acts.push('opened[' + (d[d.length - 1].querySelector('.ood-title').textContent || '').trim().slice(0, 20) + ']'); await run(d.length, depth + 1); continue; }
          const x = d.pop().querySelector('.ood-x'); if (x && !x.disabled) { x.click(); continue; }
        }
        break;
      }
    };
    const dlg = tops()[base - 1]; if (!dlg) return;
    const all = (sel) => [...dlg.querySelectorAll(sel)].filter(e => e.offsetParent !== null && !e.disabled);
    if (depth === 0) {                             // controls that cannot be seen or used: no size, or wholly outside the dialog
      const cl = dlg.querySelector('.ood-client'), cr = cl.getBoundingClientRect(); let zero = [], out = [];
      for (const e of cl.children) { if (e.offsetParent === null || e.hidden || getComputedStyle(e).visibility === 'hidden') continue; const r = e.getBoundingClientRect(), name = (e.className || e.tagName).toString().split(' ')[0] + (e.dataset.id ? '#' + e.dataset.id : '');
        if (r.width < 1 || r.height < 1) zero.push(name); else if (r.right <= cr.left || r.left >= cr.right || r.bottom <= cr.top || r.top >= cr.bottom) out.push(name); }
      if (zero.length) acts.push('LAYOUT zero-size ' + zero.slice(0, 4).join(','));
      if (out.length) acts.push('LAYOUT outside ' + out.slice(0, 4).join(','));
    }
    for (const b of all('.ood-tabbtn').slice(0, 6)) { b.click(); acts.push('tab'); await tidy(); }
    for (const r of all('.ood-lv tbody tr').slice(0, 2)) { r.click(); acts.push('row'); await tidy(); }
    for (const r of all('.ood-lv tbody tr').slice(0, 1)) { mouse(r, 'dblclick'); acts.push('row2'); await tidy(); mouse(r, 'contextmenu', { button: 2 }); acts.push('rowmenu'); await tidy(); }
    for (const h of all('.ood-lv th').slice(0, 2)) { h.click(); acts.push('column'); await tidy(); }
    for (const l of all('.ood-lv').slice(0, 1)) { l.focus(); key(l, 'ArrowDown', 40); key(l, 'F2', 113); await sleep(100); const ed = l.querySelector('.ood-labeledit'); if (ed) { ed.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true })); acts.push('edit'); } await tidy(); }
    for (const r of all('.ood-tvrow').slice(0, 2)) { r.click(); acts.push('node'); await tidy(); }
    for (const r of all('.ood-tvrow').slice(0, 1)) { mouse(r, 'dblclick'); acts.push('node2'); await tidy(); mouse(r, 'contextmenu', { button: 2 }); acts.push('nodemenu'); await tidy(); }
    for (const t of all('.ood-tvtw').slice(0, 2)) { t.click(); acts.push('twist'); await tidy(); }
    for (const c of all('.ood-check input').slice(0, 6)) { c.click(); acts.push('check'); await tidy(); }
    for (const c of all('input[type=radio]').slice(0, 5)) { c.click(); acts.push('radio'); await tidy(); }
    for (const c of all('input[type=range]').slice(0, 3)) { c.value = String((Number(c.max) + Number(c.min)) / 2); c.dispatchEvent(new Event('input', { bubbles: true })); c.dispatchEvent(new Event('change', { bubbles: true })); acts.push('track'); await tidy(); }
    for (const d of all('.ood-dtp').slice(0, 2)) { d.focus(); key(d, 'ArrowUp', 38); key(d, 'ArrowRight', 39); key(d, 'ArrowDown', 40); acts.push('date'); await tidy(); }
    for (const sel of all('select').slice(0, 4)) { if (sel.options.length) { sel.selectedIndex = Math.min(1, sel.options.length - 1); sel.dispatchEvent(new Event('change', {bubbles: true})); acts.push('select'); await tidy(); } }
    for (const e of all('input.ood-edit:not([readonly]), textarea.ood-edit:not([readonly])').slice(0, 3)) { e.focus(); e.value = '12'; e.dispatchEvent(new Event('input', {bubbles: true})); e.dispatchEvent(new Event('change', {bubbles: true})); acts.push('type'); await tidy(); }
    if (depth === 0) { key(dlg, 'F1', 112); acts.push('f1'); await tidy(); mouse(dlg.querySelector('.ood-client'), 'contextmenu', { button: 2 }); acts.push('dlgmenu'); await tidy(); }
    for (const b of all('.ood-menubar button').slice(0, 5)) { b.click(); await sleep(100); acts.push('menu'); await tidy(); }
    for (const b of all('.ood-tbbtn').slice(0, 5)) { if (!document.body.contains(b) || b.disabled) continue; b.click(); acts.push('toolbar'); await tidy(); }
    for (const b of all('button.ood-c').filter(b => !leave.test(b.textContent.trim())).slice(0, depth ? 5 : 12)) {
      if (!document.body.contains(b) || b.disabled) continue;
      b.click(); acts.push('button:' + b.textContent.trim().slice(0, 14)); await tidy();
      if (tops().length < base) return;
    }
    const d2 = tops()[base - 1];
    if (d2) { const x = d2.querySelector('.ood-x'); if (x && !x.disabled) { x.click(); acts.push('close'); } if (depth === 0) await tidy(); else await sleep(200); }
  }
  await run(tops().length, 0);
  return acts;
}
"""

def poke(tree, lo, hi):
    """Depth probe: for each example that shows a dialog (sweep.tsv), use its controls and record what goes wrong."""
    import re, json
    files = {'/home/rexx/' + f: (ROOT / 'dist' / f).read_text() for f in LAYER}
    for x in sorted(tree.rglob('*')):
        if x.is_file() and x.suffix.lower() in BINARY:
            files['/home/rexx/' + str(x.relative_to(tree))] = {'b64': base64.b64encode(x.read_bytes()).decode()}
        if x.is_file() and x.suffix.lower() in TEXT:
            files['/home/rexx/' + str(x.relative_to(tree))] = source_text(x)
    progs = [l.split('\t')[0] for l in (ROOT / 'sweep.tsv').read_text().splitlines() if l.split('\t')[1].startswith(('shows', 'message'))][lo:hi]
    for f in LAYER:
        (ROOT / 'site' / f).write_bytes((ROOT / 'dist' / f).read_bytes())
    srv = subprocess.Popen(['node', str(ROOT / 'site/serve.mjs'), str(ROOT / 'site'), '--port', str(PORT)],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(1.2)
    rows = []
    try:
        with sync_playwright() as p:
            b = getattr(p, ENGINE).launch()
            for n, rel in enumerate(progs, lo + 1):
                pg = b.new_page(viewport={'width': 1000, 'height': 700})
                perr = []
                pg.on('pageerror', lambda e: perr.append(str(e)[:120]))
                pg.goto(f'http://localhost:{PORT}/harness.html')
                start_in_own_dir(pg, rel, files)
                try:
                    pg.wait_for_selector('.ood-dlg', timeout=8000); time.sleep(0.5)
                    for _ in range(4):                   # a program may open with message boxes
                        if pg.evaluate("document.querySelector('.ood-dlg:not(.ood-msgbox)') !== null"): break
                        if pg.evaluate("(() => { const m = document.querySelector('.ood-msgbox'); if (m) m.querySelector('button.ood-c').click(); return !!m; })()"): time.sleep(0.8)
                        else: time.sleep(0.5)
                    if os.environ.get('OODPOKE_SHOTS'):       # a picture of each example before it is used, to look at
                        os.makedirs(os.environ['OODPOKE_SHOTS'], exist_ok=True); pg.screenshot(path=os.path.join(os.environ['OODPOKE_SHOTS'], '%03d.png' % n))
                    todo = pg.evaluate("[...new Set([...document.querySelectorAll('.ood-todo')].map(e => e.textContent.split(' ')[0]))].join(' ')")
                    acts = pg.evaluate(POKE_JS)
                except Exception as e:
                    todo, acts = '', ['PROBE FAILED ' + str(e).splitlines()[0][:80]]
                ended = False
                for _ in range(150):                     # close whatever is still open, topmost first, until the program ends (up to a minute: queued clicks may each open another dialog)
                    if pg.evaluate('window.oodDone !== null'): ended = True; break
                    pg.evaluate("""(() => {
                      const m = [...document.querySelectorAll('.ood-msgbox')].pop();
                      if (m) { m.querySelector('button.ood-c').click(); return; }
                      const tried = (window.__tried = window.__tried || new WeakSet());   // each way out is tried once
                      const ds = [...document.querySelectorAll('.ood-dlg:not(.ood-child)')].sort((a, b) => Number(b.style.zIndex) - Number(a.style.zIndex));
                      for (const d of ds) {                // topmost first; a dialog that refuses to close is passed over for its owner
                        const x = d.querySelector('.ood-x');
                        if (x && !x.disabled && !tried.has(x)) { tried.add(x); x.click(); return; }
                        const b = [...d.querySelectorAll('button.ood-c')].find(b => !b.disabled && !tried.has(b) && /^(ok|cancel|exit|close|quit|done|end|finish)/i.test(b.textContent.trim()));
                        if (b) { tried.add(b); b.click(); return; }
                        if (!tried.has(d)) { tried.add(d); d.dispatchEvent(new KeyboardEvent('keydown', {key: 'Escape', bubbles: true})); return; }
                      }
                    })()""")
                    time.sleep(0.4)
                out = ''.join(pg.evaluate('window.oodOut')).replace('\x07', '')   # (a BEL is ooRexx's beep(), which writes it to standard output here: not text)
                unknown = pg.evaluate("window.__ood ? [...new Set(window.__ood.log)].join(' | ') : ''")
                probs = []
                for m in re.finditer(r'native function (\w+)', out): probs.append('native:' + m.group(1))
                for m in re.finditer(r'ooDialog/WASM: ([^\n]*?) is connected but is not produced yet', out): probs.append('event-not-produced: ' + m.group(1))   # (names the event, so the list says what to port)
                for m in re.finditer(r'Error (\d+\.\d+): +([^\n]{0,70})', out):
                    if 'native function' not in m.group(2): probs.append('error ' + m.group(1) + ' ' + m.group(2).strip())
                for m in re.finditer(r'ooDialog: error in event method (\S+): rc[^\n]*\n\s*([^\n]{0,90})', out): probs.append('handler-error ' + m.group(1) + ' ' + m.group(2).strip())   # (an error inside an event method is reported and the dialog goes on: it has no "Error n.n" line)
                for m in re.finditer(r'ooDialog/WASM: error in event method (\S+) *([^\n]{0,90})', out): probs.append('handler-error ' + m.group(1) + ' ' + m.group(2).strip())
                for m in re.finditer(r'ooDialog/WASM: ([^\n]{0,90})', out):
                    if 'is connected but' not in m.group(1) and 'error in event method' not in m.group(1): probs.append('layer: ' + m.group(1).strip())
                for a in acts:
                    if a.startswith('LAYOUT'): probs.append(a.lower())
                for u in unknown.split(' | '):
                    if u: probs.append('unhandled ' + u)
                if todo: probs.append('placeholder ' + todo)
                for e in perr: probs.append('pageerror ' + e)
                if not ended:
                    left = pg.evaluate("[...document.querySelectorAll('.ood-dlg:not(.ood-child)')].map(e => (e.classList.contains('ood-msgbox') ? 'msgbox: ' + e.querySelector('.ood-msgtext').textContent.slice(0, 60) : 'dialog: ' + ((e.querySelector('.ood-title span') || {}).textContent || '')) + (e.querySelector('.ood-x') && e.querySelector('.ood-x').disabled ? ' [close disabled]' : '')).join(' / ')")
                    probs.append('did-not-end, left open: ' + (left or 'nothing').replace('\n', ' '))
                probs = sorted(set(probs))
                rows.append((rel, len(acts), probs))
                log(f'{n}', rel, 'actions', len(acts), '->', ('; '.join(probs))[:150] if probs else 'clean')
                if os.environ.get('OODPOKE_VERBOSE'):
                    log('   actions:', ' '.join(acts)[:300])
                    for l in out.splitlines()[:25]: log('   |', l[:170])
                pg.close()
            b.close()
    finally:
        srv.terminate()
    with open(ROOT / 'poke.tsv', 'a') as o:
        for rel, n, probs in rows: o.write(rel + '\t' + str(n) + '\t' + ' ; '.join(probs) + '\n')
    return 0

# A program's text.  UTF-8 where the file is UTF-8 (v0.43.0: it was read as Latin-1 always, which
# turned a UTF-8 program's "Grüße" into four wrong characters); otherwise byte for byte as Latin-1,
# which keeps upstream's samples written in a Windows code page as they are.
def source_text(path):
    data = path.read_bytes()
    try: return data.decode('utf-8')
    except UnicodeDecodeError: return data.decode('latin-1')

# The layer's files, put into the interpreter's file system for every program.
LAYER = ('ooDialog.cls', 'oodWeb.cls', 'ooShapes.cls', 'oodPrint.cls', 'winsystm.cls', 'oodKdeIcons.txt')

# The browser engine: chromium (default), firefox or webkit.  --browser NAME, or the
# environment variable OODTEST_BROWSER (so tools/oodsuite.sh runs a whole suite on one).
ENGINE = os.environ.get('OODTEST_BROWSER', 'chromium')

def main():
    global ENGINE
    args = sys.argv[1:]
    if '--browser' in args:
        i = args.index('--browser'); ENGINE = args[i + 1]; del args[i:i + 2]
    if ENGINE not in ('chromium', 'firefox', 'webkit'):
        sys.exit('oodtest: --browser is chromium, firefox or webkit')
    if '--poke' in args:
        i = args.index('--poke')
        return poke(pathlib.Path(args[i + 1]), int(args[i + 2]), int(args[i + 3]))
    if '--sweep' in args:
        i = args.index('--sweep')
        return sweep(pathlib.Path(args[i + 1]), ROOT / 'sweep.tsv')
    shots = '--shots' in args
    tree = None
    if '--tree' in args:
        i = args.index('--tree'); tree = pathlib.Path(args[i + 1]); del args[i:i + 2]
    tests = [a for a in args if not a.startswith('--')]
    for f in LAYER:
        (ROOT / 'site' / f).write_bytes((ROOT / 'dist' / f).read_bytes())
    srv = subprocess.Popen(['node', str(ROOT / 'site/serve.mjs'), str(ROOT / 'site'), '--port', str(PORT)],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(1.2)
    failed = 0
    try:
        with sync_playwright() as p:
            b = getattr(p, ENGINE).launch()
            for t in tests:
                tp = pathlib.Path(t)
                pg = b.new_page(viewport={'width': 1000, 'height': 700})
                pg.on('pageerror', lambda e: log('PAGEERROR', e))
                pg.on('console', lambda m: log('console', m.text) if m.type == 'error' else None)
                pg.goto(f'http://localhost:{PORT}/harness.html')
                files = {'/home/rexx/' + f: (ROOT / 'dist' / f).read_text() for f in LAYER}
                extra = tp.parent / (tp.stem + '.files')
                if extra.is_dir():
                    for x in sorted(extra.rglob('*')):   # files beside the test, with sub-directories; binaries go as bytes
                        if not x.is_file(): continue
                        name = '/home/rexx/' + x.relative_to(extra).as_posix()
                        if x.suffix.lower() in BINARY: files[name] = {'b64': base64.b64encode(x.read_bytes()).decode()}
                        else: files[name] = source_text(x)
                if tree:                     # a whole directory, with its subdirectories; images go as base64
                    for x in tree.rglob('*'):
                        if x.is_file() and x.suffix.lower() in TEXT:
                            files['/home/rexx/' + str(x.relative_to(tree))] = source_text(x)
                        elif x.is_file():   # any other file goes as bytes (it was skipped before, so a .pdf was missing)
                            files['/home/rexx/' + str(x.relative_to(tree))] = {'b64': base64.b64encode(x.read_bytes()).decode()}
                files['/home/rexx/' + tp.name] = source_text(tp)
                log('RUN', tp.name)
                pg.evaluate('([prog, files]) => window.oodRun(prog, files)', [tp.name, files])
                steps = tp.with_suffix('.steps')
                ok = True
                if steps.exists():
                    for line in steps.read_text().splitlines():
                        line = line.strip()
                        if not line or line.startswith('#'): continue
                        verb, _, rest = line.partition(' ')
                        try:
                            if verb == 'wait': pg.wait_for_selector(rest, timeout=30000)
                            elif verb == 'click': pg.click(rest, timeout=15000)
                            elif verb == 'fill':
                                sel, _, text = rest.partition(' => '); pg.fill(sel, text, timeout=15000)
                            elif verb == 'select':
                                sel, _, text = rest.partition(' => '); pg.select_option(sel, label=text, timeout=15000)
                            elif verb == 'press': pg.keyboard.press(rest)
                            elif verb == 'type': pg.keyboard.type(rest)      # into whatever has the focus
                            elif verb == 'mouse':             # mouse move|glide|down|up|wheel|click|rclick|dblclick: at "selector @ dx dy" (from the element's top left); wheel takes the delta last
                                what, _, where = rest.partition(' ')
                                sel, _, offs = where.rpartition(' @ ')
                                if offs.startswith('='): offs = str(pg.evaluate(offs[1:]))   # "@ =JS": the offsets are worked out in the page
                                nums = [float(n) for n in offs.split()]
                                box = None
                                for _ in range(30):           # (an element rebuilt by the page while it is looked up has no box for a moment: look again)
                                    box = pg.locator(sel).first.bounding_box(timeout=15000)
                                    if box is not None: break
                                    pg.wait_for_timeout(100)
                                if box is None: raise RuntimeError('no box for ' + sel)
                                x = box['x'] + nums[0] + (box['width'] if offs.split()[0][0] in '-+' else 0)    # an offset with a sign is from the right or bottom edge: -4 inside, +30 outside
                                y = box['y'] + nums[1] + (box['height'] if offs.split()[1][0] in '-+' else 0)
                                if what == 'glide':           # to the place at a set, slow pace: 4 pixels every 40 ms (0.1 pixel a millisecond).  Each move
                                    x0, y0 = getattr(pg, '_ood_xy', (x, y))   # is further than 30 ms from the last, so the page sends every one of them; and the steps are
                                    n = max(1, int(max(abs(x - x0), abs(y - y0)) // 4))   # short, so a program that times moves by their arrival still reads a slow hand when two arrive close together
                                    for i in range(1, n + 1):
                                        pg.mouse.move(x0 + (x - x0) * i / n, y0 + (y - y0) * i / n); pg.wait_for_timeout(40)
                                elif what == 'move': pg.mouse.move(x, y, steps=6)
                                elif what == 'down': pg.mouse.move(x, y); pg.mouse.down()
                                elif what == 'up': pg.mouse.move(x, y, steps=6); pg.mouse.up()
                                elif what == 'wheel': pg.mouse.move(x, y); pg.mouse.wheel(0, nums[2])
                                elif what == 'click': pg.mouse.click(x, y)
                                elif what == 'rclick': pg.mouse.click(x, y, button='right')
                                elif what == 'dblclick': pg.mouse.dblclick(x, y)
                                pg._ood_xy = (x, y)
                            elif verb == 'sleep': time.sleep(int(rest) / 1000)
                            elif verb == 'eval': log('  eval ->', pg.evaluate(rest))
                            elif verb == 'expect':
                                js, _, want = rest.rpartition(' ==> ')
                                got = str(pg.evaluate(js))
                                if got != want: raise Exception(f'expected {want!r}, got {got!r}')
                            elif verb == 'viewport':   # viewport WIDTH HEIGHT: the window changes size (a phone is turned)
                                vw, vh = rest.split()
                                pg.set_viewport_size({'width': int(vw), 'height': int(vh)})
                            elif verb == 'pdf':    # pdf EXPR ==> PAGES ; text ; text ...   EXPR gives a PDF's bytes as hex (may be a promise).
                                # The file is read by pdfinfo and pdftotext, programs that have nothing to do with the writer.
                                expr, _, want = rest.partition(' ==> ')
                                data = bytes.fromhex(pg.evaluate(expr))
                                import tempfile
                                with tempfile.NamedTemporaryFile(suffix='.pdf', delete=False) as tf: tf.write(data)
                                info = subprocess.run(['pdfinfo', tf.name], capture_output=True, text=True)
                                text = ' '.join(subprocess.run(['pdftotext', '-layout', tf.name, '-'], capture_output=True, text=True).stdout.split())
                                os.unlink(tf.name)
                                parts = [x.strip() for x in want.split(' ; ')]
                                pages = [l.split()[1] for l in info.stdout.splitlines() if l.startswith('Pages:')]
                                if info.returncode != 0 or pages != [parts[0]]: raise Exception(f'pdfinfo: rc {info.returncode}, pages {pages}, expected {parts[0]}: {info.stderr.strip()[:120]}')
                                at = 0
                                for frag in parts[1:]:
                                    found = text.find(frag, at)
                                    if found < 0: raise Exception(f'pdftotext: {frag!r} not found (in order) in {text[:300]!r}')
                                    at = found + len(frag)
                            elif verb == 'shot':
                                pg.screenshot(path=str(ROOT / 'shots' / (rest + '.png')))
                            else: raise Exception('unknown step: ' + verb)   # (a step that does nothing must not pass)
                            log('  step', line[:90])
                        except Exception as e:
                            log('  STEP FAILED', line, '::', ' | '.join(str(e).splitlines()[:12])[:900]); ok = False; break
                try:
                    pg.wait_for_function('window.oodDone !== null', timeout=30000 if ok else 3000)
                except Exception:
                    log('  program did not end'); ok = False
                    pg.screenshot(path=str(ROOT / 'shots' / (tp.stem + '_stuck.png')))
                out = ''.join(pg.evaluate('window.oodOut')).replace('\x07', '')   # (a BEL is ooRexx's beep(), which writes it to standard output here: not text)
                done = pg.evaluate('window.oodDone')
                exp = tp.with_suffix('.expect')
                if exp.exists() and out.strip() != exp.read_text().strip():
                    ok = False; log('  OUTPUT DIFFERS from', exp.name)
                if not ok or not exp.exists():
                    for l in out.splitlines()[:60]: log('  |', l[:200])
                if done and done.get('rc') not in (0, None) and not exp.exists():
                    ok = False               # an error ended the program
                log('PASS' if ok else 'FAIL', tp.name, done)
                failed += 0 if ok else 1
                pg.close()
            b.close()
    finally:
        srv.terminate()
    log('summary:', len(tests) - failed, 'passed,', failed, 'failed, of', len(tests))
    return 1 if failed else 0
sys.exit(main())
