#!/usr/bin/env python3
# Copyright (c) 2026 Tom Dyer. All rights reserved.
#
# This program and the accompanying materials are made available under
# the terms of the Common Public License v1.0 which accompanies this
# distribution. A copy is also available at the following address:
# https://www.oorexx.org/license.html
#
# Redistribution and use in source and binary forms, with or
# without modification, are permitted provided that the following
# conditions are met:
#
# Redistributions of source code must retain the above copyright
# notice, this list of conditions and the following disclaimer.
# Redistributions in binary form must reproduce the above copyright
# notice, this list of conditions and the following disclaimer in
# the documentation and/or other materials provided with the distribution.
#
# Neither the name of Tom Dyer nor the names of the contributors
# may be used to endorse or promote products derived from this
# software without specific prior written permission.
#
# THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
# "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
# LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS
# FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
# OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
# SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED
# TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA,
# OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY
# OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING
# NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
# SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

"""dztest.py -- drive the ooDialog Designer page in headless Chromium.
Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

usage: python3 tools/dztest.py [scenario ...]     (after rexx tools/build.rex)
Scenarios: hand, calculator, threads, refuse, saveopen, views, gadgets, libraries, graph, trace, languages, ui_de, plugins, assist, source, bound (default: all).
Python is used here only because this tool drives a browser (Playwright);
the designer's model, generator and reader are ooRexx (src/OodDesigner.cls)
and are tested without a browser by tests/t01_model.rex.  Progress is logged
per step so a run is never a black box."""
import subprocess, sys, time, pathlib, re
from playwright.sync_api import sync_playwright
ROOT = pathlib.Path(__file__).resolve().parent.parent
SITE = ROOT / 'site'
SHOTS = ROOT / 'shots'
PORT = 8032
GHMOCK = 8978                # tests/fixtures/github_mock_server.mjs, for the source scenario
MOCK = 8974                 # tests/fixtures/assist_mock_server.mjs, for the assist scenario
def log(*a): print('dztest:', *a, flush=True)

class Fail(Exception): pass
def expect(what, got, want):
    if got != want: raise Fail(f'{what}: expected {want!r}, got {got!r}')
    log('  ok', what)
def expect_in(what, part, whole):
    if part not in whole: raise Fail(f'{what}: {part!r} not in {whole[:300]!r}')
    log('  ok', what)

def ready(pg):
    pg.goto(f'http://localhost:{PORT}/designer.html')
    pg.wait_for_function("window.oodDesigner && window.oodDesigner.ready === true", timeout=60000)   # in any language
def snap(pg):
    return pg.evaluate('window.oodDesigner.snap')
def status(pg): return pg.inner_text('#status')
def settle(pg, ms=400): time.sleep(ms / 1000)
def drop_kind(pg, label, x, y):
    pg.drag_and_drop(f'#kinds div:text-is("{label}")', '#client', target_position={'x': x, 'y': y}); settle(pg)
def set_prop(pg, prop, value):
    i = pg.locator(f'#props [data-prop="{prop}"]'); i.fill(str(value)); i.press('Enter'); settle(pg)
def pick_event(pg, ctl, ev):
    # the tree starts closed: open the control first if its events are hidden
    if not pg.locator(f'#tree [data-ev="{ctl}.{ev}"]').count():
        pg.click(f'#tree [data-toggle="{ctl}"]'); settle(pg, 200)
    pg.click(f'#tree [data-ev="{ctl}.{ev}"]'); settle(pg)
def type_code(pg, code):
    pg.fill('#code', code); pg.click('#formTitle'); settle(pg, 700)
def run(pg):
    pg.click('#btnRun'); pg.wait_for_selector('.ood-dlg', timeout=60000); settle(pg, 500)
def wait_end(pg):
    pg.wait_for_function('window.oodDone !== null', timeout=30000); return pg.evaluate('window.oodDone')
def press(pg, label, **kw):
    pg.locator('.ood-dlg button', has_text=re.compile('^' + re.escape(label) + '$')).first.click(**kw)
def dlg_text(pg): return pg.inner_text('.ood-dlg').replace('\n', ' ')
def open_example(pg, path):
    pg.select_option('#example', path)
    pg.wait_for_function("document.getElementById('status').textContent.startsWith('Opened')", timeout=30000); settle(pg)
def program_text(pg):
    pg.click('#btnProgram'); pg.wait_for_selector('#programView:not([hidden])'); t = pg.inner_text('#programText')
    pg.click('#btnProgramClose'); return t

def sc_hand(pg):
    """Build a small dialog by hand: drop, rename, style, variable, events, drag an
    action onto the code, move and resize with the mouse, then run it."""
    ready(pg)
    drop_kind(pg, 'Entry field', 40, 30); expect('entry dropped', snap(pg)['controls'][0]['name'], 'txt1')
    set_prop(pg, 'name', 'who')
    drop_kind(pg, 'Push button', 40, 70); set_prop(pg, 'name', 'btnHello'); set_prop(pg, 'text', '&Hello')
    drop_kind(pg, 'Text', 40, 110); set_prop(pg, 'name', 'lblOut'); set_prop(pg, 'w', 150)
    drop_kind(pg, 'Push button', 200, 70); set_prop(pg, 'text', 'OK'); pg.select_option('#props [data-prop="role"]', 'OK'); settle(pg)
    names = [c['name'] for c in snap(pg)['controls']]; expect('four controls named', names, ['who', 'btnHello', 'lblOut', 'btn1'])
    # a variable: an attribute of the dialog
    pg.fill('#newVarName', 'count'); pg.fill('#newVarValue', '0'); pg.click('#btnAddVar'); settle(pg)
    expect('variable added', [v['name'] for v in snap(pg)['vars']], ['count'])
    # an event, and VisPro's drag a control onto the code
    pick_event(pg, 'btnHello', 'CLICKED')
    pg.fill('#code', 'self~count = self~count + 1\n'); pg.click('#code'); pg.keyboard.press('Control+End')
    pg.drag_and_drop('#tree .name[data-ctl="lblOut"]', '#code'); pg.wait_for_selector('#menu:not([hidden])')
    pg.click('#menu [data-action="Set its text"]'); settle(pg, 800)
    expect_in('action inserted', 'self~lblOut~setText("text")', pg.input_value('#code'))
    type_code(pg, 'self~count = self~count + 1\nself~lblOut~setText("Hello," self~who~getText "(" || self~count || ")")')
    pick_event(pg, 'form', 'INIT')
    type_code(pg, 'self~who~setText("Tom")')
    evs = [(e['control'], e['event']) for e in snap(pg)['events']]
    expect('events in the design', evs, [('form', 'INIT'), ('btnHello', 'CLICKED')])
    # move with the mouse: lblOut by +20 DU across
    st = pg.evaluate('[window.oodDesigner.fx, window.oodDesigner.fy]')
    before = [c for c in snap(pg)['controls'] if c['name'] == 'lblOut'][0]
    box = pg.locator('#client .dz[data-name="lblOut"]').bounding_box()
    pg.mouse.move(box['x'] + 10, box['y'] + 4); pg.mouse.down(); pg.mouse.move(box['x'] + 10 + 20 * st[0], box['y'] + 4, steps=6); pg.mouse.up(); settle(pg, 600)
    after = [c for c in snap(pg)['controls'] if c['name'] == 'lblOut'][0]
    expect('moved 20 DU right', int(after['x']) - int(before['x']), 20)
    # resize the button with its corner handle
    pg.click('#client .dz[data-name="btnHello"]'); settle(pg)
    h = pg.locator('#client .dz[data-name="btnHello"] .h.se').bounding_box()
    pg.mouse.move(h['x'] + 4, h['y'] + 4); pg.mouse.down(); pg.mouse.move(h['x'] + 4 + 10 * st[0], h['y'] + 4, steps=5); pg.mouse.up(); settle(pg, 600)
    b = [c for c in snap(pg)['controls'] if c['name'] == 'btnHello'][0]
    expect('button 10 DU wider', b['w'], '60')
    SHOTS.mkdir(exist_ok=True); pg.screenshot(path=str(SHOTS / 'hand_design.png'))
    src = program_text(pg)
    expect_in('program is a UserDialog', '::class MyDialog subclass UserDialog', src)
    expect_in('program connects the event', 'self~connectButtonEvent(101, "CLICKED", "on_btnHello_clicked")', src)
    run(pg)
    expect('INIT ran', pg.input_value('.ood-dlg input'), 'Tom')
    pg.fill('.ood-dlg input', 'Josep Maria')
    press(pg, 'Hello'); press(pg, 'Hello'); settle(pg, 500)
    expect_in('event code ran with the variable', 'Hello, Josep Maria (2)', dlg_text(pg))
    pg.screenshot(path=str(SHOTS / 'hand_run.png'))
    press(pg, 'OK')
    expect('ended with OK', wait_end(pg)['rc'], 1)

def sc_calculator(pg):
    """The EDM2 DrDialog review's RPN calculator: open it (read back from its own
    ::RESOURCE), check the round trip in the browser, run it, do sums."""
    ready(pg); open_example(pg, 'examples/Calculator.rex')
    src = program_text(pg)
    expect('round trip in the browser is byte-identical', src, (SITE / 'examples/Calculator.rex').read_text())
    pg.screenshot(path=str(SHOTS / 'calculator_design.png'))
    run(pg)
    for k in ['1', '2', 'Enter', '3', '0', '+']: press(pg, f'{k}')
    settle(pg); expect('12 Enter 30 +', pg.input_value('.ood-dlg input'), '42')
    for k in ['6', '*']: press(pg, f'{k}')
    settle(pg); expect('then 6 *', pg.input_value('.ood-dlg input'), '252')
    pg.screenshot(path=str(SHOTS / 'calculator_run.png'))
    press(pg, 'Close'); expect('closed with Cancel', wait_end(pg)['rc'], 2)

def sc_threads(pg):
    """Threads: a background event works while the dialog still answers clicks,
    and a timer ticks on its own thread."""
    ready(pg); open_example(pg, 'examples/Threads.rex')
    run(pg); settle(pg, 900)
    expect_in('timer thread ticks', 'Time', dlg_text(pg))
    press(pg, 'Start work'); settle(pg, 400)
    for _ in range(3): press(pg, 'Ping'); settle(pg, 150)
    mid = dlg_text(pg)
    expect_in('dialog answered while the job ran', 'pings: 3', mid)
    pg.screenshot(path=str(SHOTS / 'threads_run.png'))
    pg.wait_for_function("document.querySelector('.ood-dlg').innerText.includes('Done')", timeout=20000)
    expect_in('job finished on its thread', 'Pings while working: 3', dlg_text(pg))
    press(pg, 'Close'); expect('closed', wait_end(pg)['rc'], 2)

def sc_refuse(pg):
    """The design refuses what would break the program, and says why."""
    ready(pg); drop_kind(pg, 'Push button', 30, 30)
    set_prop(pg, 'name', 'execute')
    expect_in('a UserDialog method is refused', 'already a method of UserDialog', status(pg))
    expect('name unchanged', snap(pg)['controls'][0]['name'], 'btn1')
    pick_event(pg, 'btn1', 'CLICKED'); type_code(pg, '::method sneaky')
    expect_in('a directive in code is refused', 'cannot start with ::', status(pg))

def sc_saveopen(pg):
    """Save downloads the program; opening it gives the same design back."""
    ready(pg); open_example(pg, 'examples/Threads.rex')
    with pg.expect_download() as dl: pg.click('#btnSave')
    path = dl.value.path(); text = pathlib.Path(path).read_text()
    expect('saved file is the program', text, (SITE / 'examples/Threads.rex').read_text())
    pg.select_option('#example', ''); settle(pg, 600)
    pg.set_input_files('#file', path)
    pg.wait_for_function("document.getElementById('status').textContent.startsWith('Opened')", timeout=30000)
    expect('reopened design', snap(pg)['form']['name'], 'Threads')

def sc_views(pg):
    """Tabs, list view and menu: pages while designing, the page property, then
    run: the page swaps, the list view's event, the menu adds a row and exits."""
    ready(pg); open_example(pg, 'examples/Contacts.rex')
    expect('round trip in the browser is byte-identical', program_text(pg), (SITE / 'examples/Contacts.rex').read_text())
    shown = lambda: [e.get_attribute('data-name') for e in pg.query_selector_all('#client .dz')]
    expect('page 1 while designing', 'txtNotes' in shown(), False)
    pg.click('#client .dz[data-name="tabMain"] [data-page="2"]'); settle(pg)
    expect('page 2 while designing', ('txtNotes' in shown(), 'lvPeople' in shown()), (True, False))
    expect('menu bar drawn', pg.inner_text('#formMenu').split(), ['People', 'View'])
    pg.click('#client .dz[data-name="lblInfo"]'); settle(pg)
    pg.select_option('#props [data-prop="page"]', 'tabMain:2'); settle(pg)
    expect('page property set', [c['page'] for c in snap(pg)['controls'] if c['name'] == 'lblInfo'], ['tabMain:2'])
    pg.select_option('#props [data-prop="page"]', ''); settle(pg)
    pg.screenshot(path=str(SHOTS / 'views_design.png'))
    run(pg)
    expect('four rows', pg.evaluate("document.querySelectorAll('.ood-dlg .ood-lv tbody tr').length"), 4)
    pg.click('.ood-dlg >> text=Mark Miesfeld'); settle(pg)
    expect_in('list view event', 'Mark Miesfeld -- ooDialog', dlg_text(pg))
    pg.click('.ood-dlg .ood-tabbtn >> text=Notes'); settle(pg)
    expect('notes page shown', pg.evaluate("document.querySelector('.ood-dlg textarea').offsetParent !== null"), True)
    pg.click('.ood-dlg .ood-tabbtn >> text=People'); settle(pg)
    pg.click('.ood-menubar >> text=People'); pg.click('.ood-menu >> text=Add a Rexx person'); settle(pg)
    expect('menu item added a row', pg.evaluate("document.querySelectorAll('.ood-dlg .ood-lv tbody tr').length"), 5)
    pg.screenshot(path=str(SHOTS / 'views_run.png'))
    pg.click('.ood-menubar >> text=People'); pg.click('.ood-menu >> text=Exit')
    expect('Exit cancels', wait_end(pg)['rc'], 2)

def sc_gadgets(pg):
    """Tree view, track bar, date picker: drawn while designing, then run: the
    tree's SELCHANGED and the track bar's position."""
    ready(pg); open_example(pg, 'examples/Gadgets.rex')
    expect('round trip in the browser is byte-identical', program_text(pg), (SITE / 'examples/Gadgets.rex').read_text())
    expect_in('tree drawn', 'RxSock', pg.inner_text('#client .dz[data-name="tvRexx"]'))
    pg.screenshot(path=str(SHOTS / 'gadgets_design.png'))
    run(pg)
    pg.click('.ood-dlg .ood-tv >> text=RxSock'); settle(pg)
    expect_in('tree event', 'Node: RxSock', dlg_text(pg))
    press(pg, 'Read the level'); settle(pg)
    expect_in('track bar position', 'Level: 30', dlg_text(pg))
    pg.screenshot(path=str(SHOTS / 'gadgets_run.png'))
    press(pg, 'Close'); expect('closed', wait_end(pg)['rc'], 2)

def sc_libraries(pg):
    """Libraries: connect to Alchemy, install the logging framework, use it, put a
    LogService in the shared scope, reach it from an event with expose sharedScope, run."""
    ready(pg); open_example(pg, 'examples/Calculator.rex')
    pg.click('#btnLibraries'); pg.wait_for_selector('#libPanel .lp-lib', timeout=60000)
    pg.fill('#lpFilter', 'oorexx_logging'); pg.wait_for_timeout(1500)
    pg.click('#lpList .lp-lib[data-lib="alchemy:oorexx_logging"]'); pg.wait_for_selector('#lpDetail h3', timeout=60000)
    pg.click('#lpInstall'); pg.wait_for_selector('#lpGoodies details', timeout=90000)
    pg.click('#lpUse'); pg.wait_for_function("document.getElementById('libPanel').hidden", timeout=30000); settle(pg, 700)
    expect('::requires in the design', snap(pg)['requires'], ['lib/alchemy/LoggingCore.cls'])
    pg.fill('#newSharedName', 'logging'); pg.fill('#newSharedValue', '.LogService~new("calculator")'); pg.click('#btnAddShared'); settle(pg, 700)
    expect('shared scope entry', [(e['name'], e['value']) for e in snap(pg)['shared']], [('logging', '.LogService~new("calculator")')])
    pick_event(pg, 'form', 'INIT')
    type_code(pg, 'expose sharedScope\nL = sharedScope["logging"]\nself~status~setText("Logging service:" L~serviceId)')
    src = program_text(pg)
    expect_in('program requires the library', '::requires "lib/alchemy/LoggingCore.cls"', src)
    expect_in('program makes the shared scope', 'self~sharedScope["logging"] = .LogService~new("calculator")', src)
    pg.screenshot(path=str(SHOTS / 'libraries_design.png'))
    run(pg)
    expect_in('the event reached the library through the shared scope', 'Logging service: calculator', dlg_text(pg))
    pg.screenshot(path=str(SHOTS / 'libraries_run.png'))
    press(pg, 'Close'); expect('closed', wait_end(pg)['rc'], 2)

def wait_graph(pg):
    settle(pg, 150); pg.wait_for_function("document.getElementById('graph').dataset.ready === '1'", timeout=20000); settle(pg, 150)
def js_drag(pg, src, dst):
    """HTML5 drag and drop by events, for a target out of view: Playwright's
    mouse drag scrolls the target into view after pressing the mouse, so the
    drag would start on whatever block has scrolled under the pointer."""
    pg.evaluate("""([src, dst]) => {
        const a = document.querySelector(src), b = document.querySelector(dst), dt = new DataTransfer();
        a.dispatchEvent(new DragEvent('dragstart', { bubbles: true, dataTransfer: dt }));
        b.dispatchEvent(new DragEvent('dragover', { bubbles: true, cancelable: true, dataTransfer: dt }));
        b.dispatchEvent(new DragEvent('drop', { bubbles: true, cancelable: true, dataTransfer: dt }));
        a.dispatchEvent(new DragEvent('dragend', { bubbles: true, dataTransfer: dt }));
    }""", [src, dst])
def pick_method(pg, name):
    pg.click(f'#tree [data-method="{name}"]'); wait_graph(pg)
def code_lines(pg): return pg.input_value('#code').split('\n')
def blocks(pg, kind): return pg.locator(f'#graph .gb.k-{kind}').count()
def block_with(pg, kind, text):
    return pg.locator(f'#graph .gb.k-{kind} > .gh', has_text=text).last   # its own header, not a block inside it

def sc_graph(pg):
    """The graph beside the code: the calculator's operate method drawn as
    blocks; drag a block from the palette in, change it, move it, delete it,
    wrap a THEN in do...end; the caret lights its block; bad code is shown."""
    ready(pg); open_example(pg, 'examples/Calculator.rex')
    pick_method(pg, 'operate')
    original = pg.input_value('#code')
    expect('three IFs drawn', blocks(pg, 'if'), 3)
    expect('a SELECT with three WHENs and an OTHERWISE', [blocks(pg, 'select'), blocks(pg, 'when'), blocks(pg, 'otherwise')], [1, 3, 1])
    SHOTS.mkdir(exist_ok=True); pg.screenshot(path=str(SHOTS / 'graph_operate.png'))
    # a block selects its code
    block_with(pg, 'select', 'select').click(); settle(pg)
    sel = pg.evaluate("(() => { const c = document.getElementById('code'); return c.value.slice(c.selectionStart, c.selectionEnd); })()")
    expect('the select block selects its code', sel.split('\n')[0].strip(), 'select')
    expect_in('it explains itself', 'SELECT', pg.inner_text('#gExplain'))
    # drag a SAY from the palette in after USE STRICT ARG (top level, place 2)
    pg.drag_and_drop('#gPalette .gpal:text-is("say")', '#graph .gdrop[data-parent="0"][data-index="2"]'); wait_graph(pg)
    expect('say inserted as line 2', code_lines(pg)[1].strip(), 'say "text"')
    # double-click it to change it
    block_with(pg, 'say', 'say "text"').dblclick(); pg.fill('#graph .gedit', 'say "op is" op'); pg.keyboard.press('Enter'); wait_graph(pg)
    expect('say changed', code_lines(pg)[1].strip(), 'say "op is" op')
    # move it down, past the first two IFs
    js_drag(pg, '#graph .gb.k-say', '#graph > .gslot > .gdrop[data-index="5"]'); wait_graph(pg)
    lines = [l.strip() for l in code_lines(pg)]
    expect('moved: second line is the first IF again', lines[1], 'if self~entry \\== "" then self~enter')
    expect('and it sits just before b = ...', lines[lines.index('b = self~stack~pull') - 1], 'say "op is" op')
    # delete it: back to the original
    pg.click('#graph .gb.k-say > .gh'); pg.click('#gDelete'); wait_graph(pg)
    expect('deleted: the code is as it was', pg.input_value('#code').rstrip('\n'), original.rstrip('\n'))
    # the caret lights the innermost block
    pg.evaluate("(() => { const c = document.getElementById('code'); const i = c.value.indexOf('answer = a + b'); c.focus(); c.setSelectionRange(i, i); c.dispatchEvent(new KeyboardEvent('keyup')); })()"); settle(pg)
    expect_in('caret lights the assignment', 'answer = a + b', pg.inner_text('#graph .gb.sel > .gh'))
    # wrap the THEN of the first IF in do...end
    block_with(pg, 'message', 'self~enter').click(); settle(pg)
    expect('wrap offered for a THEN', pg.is_enabled('#gWrap'), True)
    pg.click('#gWrap'); wait_graph(pg)
    expect_in('wrapped', 'then do', pg.input_value('#code'))
    expect_in('the design took it', 'then do', program_text(pg))
    # code that does not parse: shown, graph left as it was
    pg.fill('#code', original.rstrip('\n') + '\nif then\n'); settle(pg, 1200)
    expect('parse error shown', pg.is_visible('#gError'), True)
    pg.screenshot(path=str(SHOTS / 'graph_error.png'))
    pg.fill('#code', original); settle(pg, 1200)
    expect('error gone when mended', pg.is_visible('#gError'), False)
    # Code | Graph | Both
    pg.click('#views [data-view="code"]'); expect('code only', pg.is_visible('#graph'), False)
    pg.click('#views [data-view="graph"]'); expect('graph only', pg.is_visible('#code'), False)
    pg.click('#views [data-view="both"]'); expect('both', [pg.is_visible('#code'), pg.is_visible('#graph')], [True, True])

def sc_trace(pg):
    """The trace run: run the calculator with probes, do 1 Enter 2 +, and walk the
    steps: the method shown, the block lit, the variables and what changed."""
    ready(pg); open_example(pg, 'examples/Calculator.rex')
    pg.click('#btnTrace'); pg.wait_for_selector('.ood-dlg', timeout=60000); settle(pg, 500)
    for k in ['1', 'Enter', '2', '+']: press(pg, k); settle(pg, 300)
    settle(pg, 800)
    expect('the traced program still sums', pg.input_value('.ood-dlg input'), '3')
    n = pg.evaluate("+document.getElementById('tStep').max") + 1
    if n < 10: raise Fail(f'only {n} steps recorded')
    log('  ok', n, 'steps recorded')
    expect_in('following: the last step is in operate', 'operate', pg.inner_text('#tWhere'))
    expect_in('operate is shown', 'method operate', pg.inner_text('#codeTitle'))
    expect('a block is lit', pg.locator('#graph .gb.run').count(), 1)
    expect_in('variables shown', 'ANSWER', pg.inner_text('#tVars'))
    vars = dict(r.split('\t', 1) for r in pg.inner_text('#tVars tbody').split('\n') if '\t' in r)
    expect('ANSWER is 3', vars.get('ANSWER'), '3')
    pg.screenshot(path=str(SHOTS / 'trace_operate.png'))
    # the first step: the INIT event
    pg.evaluate("(() => { const s = document.getElementById('tStep'); s.value = 0; s.dispatchEvent(new Event('input')); })()"); settle(pg, 900)
    expect_in('step 1 is the INIT event', 'on_form_init', pg.inner_text('#tWhere'))
    expect_in('its event is shown', 'form · INIT', pg.inner_text('#codeTitle'))
    press(pg, 'Close'); expect('closed', wait_end(pg)['rc'], 2)
    pg.click('#tNext'); settle(pg, 900)
    expect_in('step 2, after the run', 'step 2 of', pg.inner_text('#tWhere'))
    pg.click('#tClose'); expect('trace closed', pg.is_visible('#traceBar'), False)

def s_cell(pg, key, lang):
    return pg.locator(f'#sTable tr[data-key="{key}"] input[data-lang="{lang}"]')
def s_set(pg, key, lang, text):
    c = s_cell(pg, key, lang); c.fill(text); c.press('Enter'); settle(pg, 700)

def sc_languages(pg):
    """Contacts into German: make it translatable, add de, translate in the
    Strings grid, an event string with %1, a translator's file out and back,
    the design shown in German with a too-long text marked, then run in German."""
    ready(pg); open_example(pg, 'examples/Contacts.rex')
    pg.click('#btnStrings'); pg.wait_for_selector('#stringsView:not([hidden])')
    pg.fill('#sBase', 'en'); pg.click('#sOn'); settle(pg, 700)
    expect('translatable: base en', snap(pg)['languages'], ['en'])
    expect('a key per text (not the separator)', pg.locator('#sTable tbody tr').count(), 10)
    pg.fill('#sNewLang', 'de'); pg.click('#sAddLang'); settle(pg, 700)
    expect('German column', pg.locator('#sTable th[data-lang="de"]').count(), 1)
    expect_in('all to do', '10 to do', pg.inner_text('#sTable th[data-lang="de"]'))
    s_set(pg, 'form.title', 'de', 'Kontakte')
    s_set(pg, 'tabMain.tabs', 'de', 'Personen|Notizen')
    s_set(pg, 'lvPeople.columns', 'de', 'Name:80|Rolle:84|Seit:30')
    s_set(pg, 'btnClose.text', 'de', 'Schließen und beenden')
    s_set(pg, 'mnuAdd.popup', 'de', '&Personen')
    s_set(pg, 'mnuAdd.text', 'de', 'Rexx-Person &hinzufügen')
    s_set(pg, 'mnuExit.text', 'de', '&Beenden')
    expect_in('three left to do', '3 to do', pg.inner_text('#sTable th[data-lang="de"]'))
    # an event string, with %1
    pg.fill('#sNewKey', 'msg.count'); pg.fill('#sNewText', '%1 people'); pg.click('#sAddKey'); settle(pg, 700)
    s_set(pg, 'msg.count', 'de', '%1 Personen')
    # the translator's file: out, one more text, back
    with pg.expect_download() as dl: pg.click('#sTable th[data-lang="de"] button[title^="Download"]')
    text = pathlib.Path(dl.value.path()).read_text(encoding='utf-8')
    expect_in('export: key = text with the base above', '-- en: Close\nbtnClose.text = Schließen und beenden', text)
    expect_in('export: untranslated is empty', '\nmnuGrid.text =\n', text)
    text = text.replace('mnuGrid.text =\n', 'mnuGrid.text = &Gitterlinien\n')
    pg.evaluate("window.oodDesigner.importLang = 'de'")   # what the ⇧ button sets before it opens the file dialog
    pg.set_input_files('#sFile', files=[{'name': 'Contacts.de.txt', 'mimeType': 'text/plain', 'buffer': text.encode('utf-8')}]); settle(pg, 900)
    expect_in('import reported', '9 strings set in de', status(pg))
    expect('import set the text', s_cell(pg, 'mnuGrid.text', 'de').input_value(), '&Gitterlinien')
    pg.screenshot(path=str(SHOTS / 'languages_strings.png'))
    pg.click('#sClose')
    # the event uses the string
    pick_event(pg, 'mnuAdd', 'CLICKED')
    type_code(pg, 'self~lvPeople~addRow( , , "Rony Flatscher", "BSF4ooRexx", 2000)\nself~lblInfo~setText(self~nls("msg.count", self~lvPeople~items))')
    # the design in German
    pg.select_option('#lang', 'de'); settle(pg, 900)
    expect('title in German', pg.inner_text('#formTitle'), 'Kontakte')
    expect('tabs in German', pg.inner_text('#client .dz[data-name="tabMain"] > div:first-child').split(), ['Personen', 'Notizen'])
    expect('menu bar in German (View has no German yet: English)', pg.inner_text('#formMenu').split(), ['Personen', 'View'])
    expect('too long in German: marked', pg.locator('#client .dz.overflow[data-name="btnClose"]').count(), 1)
    expect_in('and named in the status', 'btnClose', status(pg))
    expect('properties keep the base text', pg.evaluate("window.oodDesigner.snap.controls.find(c => c.name === 'btnClose').text"), 'Close')
    pg.screenshot(path=str(SHOTS / 'languages_design_de.png'))
    src = program_text(pg)
    expect_in('a ::RESOURCE per language', '::resource strings.de\nform.title = Kontakte\n', src)
    # run in German
    run(pg)
    expect_in('runs in German: the title', 'Kontakte', pg.inner_text('.ood-dlg'))
    expect_in('umlauts and ß come through', 'Schließen und beenden', dlg_text(pg))
    pg.click('.ood-menubar >> text=Personen'); pg.click('.ood-menu >> text=Rexx-Person hinzufügen'); settle(pg)
    expect_in('event string with %1, in German', '5 Personen', dlg_text(pg))
    pg.screenshot(path=str(SHOTS / 'languages_run_de.png'))
    pg.click('.ood-menubar >> text=Personen'); pg.click('.ood-menu >> text=Beenden')
    expect('Beenden cancels', wait_end(pg)['rc'], 2)
    # and in the base language
    pg.select_option('#lang', 'en'); settle(pg, 900)
    expect('title back in English', pg.inner_text('#formTitle'), 'Contacts')
    # saved and opened again: the languages come back
    pg.evaluate("(src) => window.oodDesigner.openSource(src, 'again')", src); settle(pg, 900)
    expect('reopened with its languages', snap(pg)['languages'], ['en', 'de'])
    expect('round trip byte-identical', program_text(pg), src)

def sc_ui_de(pg):
    """The designer itself in German, from its ::RESOURCE strings.de: the bar,
    palette, properties, events, graph, a refusal from the Rexx model, the
    Strings panel; kept over a reload; then back to English."""
    ready(pg)
    pg.select_option('#uiLang', 'de'); settle(pg, 900)
    expect_in('it says so', 'Der Designer spricht jetzt de', status(pg))
    expect('the bar', [pg.inner_text('#btnOpen'), pg.inner_text('#btnRun'), pg.inner_text('#btnStrings')], ['Öffnen…', '▶ Ausführen', 'Texte…'])
    expect('the palette', pg.inner_text('#kinds div >> nth=0'), 'Schaltfläche')
    expect('the page language', pg.evaluate('document.documentElement.lang'), 'de')
    pg.click('#kinds div >> nth=0'); settle(pg, 700)
    expect_in('a status with %1', 'btn1 hinzugefügt', status(pg))
    expect_in('the properties title: the control kind', 'Schaltfläche', pg.inner_text('#propTitle'))
    expect_in('a property label', 'Breite', pg.inner_text('#props'))
    # the Rexx model refuses in German
    i = pg.locator('#props [data-prop="name"]'); i.fill('1abc'); i.press('Enter'); settle(pg, 700)
    expect('a refusal from OodDesigner.cls, in German', status(pg), 'Der Name 1abc muss mit einem Buchstaben oder _ beginnen')
    # an action menu, the graph
    pick_event(pg, 'btn1', 'CLICKED')
    pg.drag_and_drop('#tree .name[data-ctl="btn1"]', '#code'); pg.wait_for_selector('#menu:not([hidden])')
    expect_in('actions in German', 'Text setzen', pg.inner_text('#menu'))
    pg.click('#menu [data-action="Set its text"]'); settle(pg, 900); wait_graph(pg)
    pg.click('#graph .gb > .gh'); settle(pg)
    expect_in('the graph explains in German', 'Nachricht: schickt einem Objekt eine Nachricht', pg.inner_text('#gExplain'))
    expect('the block kind in German', pg.inner_text('#graph .gb .gk'), 'NACHRICHT' if pg.evaluate("getComputedStyle(document.querySelector('#graph .gk')).textTransform") == 'uppercase' else 'Nachricht')
    pg.click('#btnStrings'); pg.wait_for_selector('#stringsView:not([hidden])')
    expect('the Strings panel', pg.inner_text('#sOn'), 'Übersetzbar machen')
    pg.click('#sClose')
    pg.click('#btnLibraries'); pg.wait_for_selector('#libPanel:not([hidden])'); settle(pg, 900)
    expect('the Libraries panel (OxUi.cls), in German', pg.inner_text('#libPanel .lp-head strong'), 'Bibliotheken')
    pg.click('#lpClose')
    pg.screenshot(path=str(SHOTS / 'ui_de.png'))
    # kept over a reload, then back
    ready(pg)
    expect('German after a reload', pg.inner_text('#btnOpen'), 'Öffnen…')
    pg.select_option('#uiLang', 'en'); settle(pg, 900)
    expect('back in English', pg.inner_text('#btnOpen'), 'Open…')
    expect('the palette in English', pg.inner_text('#kinds div >> nth=0'), 'Push button')

def sc_plugins(pg):
    """Plugins: Boston Crab switched on in the Plugins panel; a P1 trap typed
    into an event is found, flagged in the graph and fixed with Fix; still on
    after a reload; its message follows the designer's language; switched off."""
    ready(pg); pg.evaluate("localStorage.removeItem('oodDesigner.plugins')"); ready(pg)
    pg.click('#btnPlugins'); pg.wait_for_selector('#plugPanel:not([hidden])'); settle(pg, 600)
    expect_in('the catalogue lists Boston Crab', 'Boston Crab: ooRexx pitfalls', pg.inner_text('#ppList'))
    expect('off until switched on', pg.is_checked('#pp-bostoncrab'), False)
    pg.check('#pp-bostoncrab'); settle(pg, 1500)
    expect_in('switched on', 'switched on', status(pg))
    pg.click('#ppClose')
    drop_kind(pg, 'Push button', 40, 30)
    pick_event(pg, 'btn1', 'CLICKED')
    pg.fill('#code', "say '\"'(1 + 1)'\"'\nsay 'done'"); settle(pg, 1600); wait_graph(pg); settle(pg, 600)
    expect('a finding shown', pg.locator('#diag .dg').count(), 1)
    expect_in('it is P1, on line 1', 'line 1', pg.inner_text('#diag .dg'))
    expect('the graph flags its block', pg.locator('#graph .gb.flag').count(), 1)
    pg.screenshot(path=str(SHOTS / 'plugins_finding.png'))
    pg.click('#diag .dg-fix'); settle(pg, 1600)
    expect('fixed in the code', pg.input_value('#code').split('\n')[0], "say '\"' || (1 + 1)'\"'")
    expect('the finding is gone', pg.is_visible('#diag'), False)
    expect_in('the event code took it', "say '\"' || (1 + 1)", program_text(pg))
    # kept over a reload, and in the designer's language
    ready(pg)
    drop_kind(pg, 'Push button', 40, 30); pick_event(pg, 'btn1', 'CLICKED')
    pg.fill('#code', "x = 'zz'x"); settle(pg, 1600)
    expect('still on after a reload: P2 found', pg.get_attribute('#diag .dg', 'data-rule'), 'P2')
    pg.select_option('#uiLang', 'de'); settle(pg, 1500); pg.evaluate('window.oodDesigner.diagnoseNow()'); settle(pg, 900)
    expect_in('the message in German', 'Hexadezimal', pg.inner_text('#diag'))
    pg.select_option('#uiLang', 'en'); settle(pg, 1200)
    pg.click('#btnPlugins'); pg.wait_for_selector('#plugPanel:not([hidden])'); settle(pg, 600)
    pg.uncheck('#pp-bostoncrab'); settle(pg, 1200); pg.click('#ppClose'); settle(pg, 900)
    expect('switched off: nothing shown', pg.is_visible('#diag'), False)

def sc_assist(pg):
    """Assist: the code assistance plugin switched on, its key given in its
    settings (never shown again, never saved), Ask... on an event: a proposal
    that passes, seen as a diff and as graphs, is applied; one with a Boston
    Crab pitfall cannot be; German."""
    mock = subprocess.Popen(['node', str(ROOT / 'tests' / 'fixtures' / 'assist_mock_server.mjs'), str(MOCK)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(0.8)
    try:
        ready(pg); pg.evaluate("localStorage.removeItem('oodDesigner.plugins')"); ready(pg)
        expect('no Ask... until a plugin gives code assistance', pg.is_visible('#btnAsk'), False)
        pg.click('#btnPlugins'); pg.wait_for_selector('#plugPanel:not([hidden])'); settle(pg, 600)
        expect_in('the catalogue lists code assistance', 'Code assistance (Anthropic, OpenAI)', pg.inner_text('#ppList'))
        pg.check('#pp-assist'); pg.wait_for_selector('[data-plugin=assist] [data-setting="anthropic.key"]', timeout=60000); settle(pg, 400)
        expect('the provider is a choice', pg.eval_on_selector('[data-plugin=assist] [data-setting=provider]', 'e => e.tagName + ":" + e.value'), 'SELECT:anthropic')
        u = pg.locator('[data-plugin=assist] [data-setting="anthropic.url"]'); u.fill(f'http://127.0.0.1:{MOCK}'); u.press('Tab'); settle(pg, 900)
        k = pg.locator('[data-plugin=assist] [data-setting="anthropic.key"]'); k.fill('FAKE-ANTHROPIC-KEY-51'); k.press('Tab'); settle(pg, 900)
        k = pg.locator('[data-plugin=assist] [data-setting="anthropic.key"]')
        expect('the key field is empty again', k.input_value(), '')
        expect_in('and says a key is set', '(set', k.get_attribute('placeholder'))
        expect('the key is nowhere in the page', 'FAKE-ANTHROPIC-KEY-51' in pg.content(), False)
        expect('nor in its storage', 'FAKE-ANTHROPIC' in pg.evaluate('JSON.stringify(Object.assign({}, localStorage))'), False)
        pg.screenshot(path=str(SHOTS / 'assist_settings.png'))
        pg.click('#ppClose')
        drop_kind(pg, 'Push button', 40, 30)
        pick_event(pg, 'btn1', 'CLICKED')
        pg.fill('#code', 'say 1'); pg.click('#formTitle'); settle(pg, 900)
        expect('Ask... is there', pg.is_visible('#btnAsk'), True)
        pg.click('#btnAsk'); pg.wait_for_selector('#askPanel:not([hidden])')
        expect_in('it says which code', 'on_btn1_clicked', pg.inner_text('#akWhat'))
        pg.fill('#akTask', 'GOOD: add up 1 to 10 and show it'); pg.click('#akGo')
        pg.wait_for_function("document.getElementById('askPanel').dataset.status !== ''", timeout=60000); settle(pg, 300)
        expect('a proposal that passes', pg.get_attribute('#askPanel', 'data-status'), 'ok')
        expect_in('with its model and cost', 'claude-haiku-5-5', pg.inner_text('#akInfo')); expect_in('  cost', '$', pg.inner_text('#akInfo'))
        expect('the old line marked gone', pg.locator('#akOld .ak-del').count(), 1)
        expect('the new lines marked new', pg.locator('#akNew .ak-add').count(), 6)
        expect_in('  among them', 'total = total + i', pg.inner_text('#akNew'))
        expect('Apply can be pressed', pg.is_enabled('#akApply'), True)
        pg.screenshot(path=str(SHOTS / 'assist_proposal.png'))
        pg.click('[data-akview=graph]')
        pg.wait_for_function("document.getElementById('askPanel').dataset.graphReady === '1'", timeout=30000)
        expect('the proposal as a graph: its loop', pg.locator('#akNew .gb.k-loop, #akNew .gb.k-do').count(), 1)
        expect('  every block of it new', pg.locator('#akNew .gb.ak-add').count(), pg.locator('#akNew .gb').count())
        expect('the code now as a graph: one SAY, gone', pg.locator('#akOld .gb.ak-del').count(), 1)
        pg.screenshot(path=str(SHOTS / 'assist_graph.png'))
        pg.click('[data-akview=code]'); settle(pg, 300)
        pg.click('#akApply'); settle(pg, 1200)
        expect('applied: the code is the proposal', 'total = total + i' in pg.input_value('#code'), True)
        expect_in('and the program has it', 'total = total + i', program_text(pg))
        pg.click('#btnAsk'); pg.wait_for_selector('#askPanel:not([hidden])')
        pg.fill('#akTask', 'TRAP'); pg.click('#akGo')
        pg.wait_for_function("document.getElementById('askPanel').dataset.status !== ''", timeout=60000); settle(pg, 300)
        expect('a proposal with a pitfall', pg.get_attribute('#askPanel', 'data-status'), 'refused')
        expect_in('the reason shown', 'Boston Crab: P1 on line 2', pg.inner_text('#akNotes'))
        expect('Apply cannot be pressed', pg.is_enabled('#akApply'), False)
        pg.screenshot(path=str(SHOTS / 'assist_refused.png'))
        pg.click('#akClose')
        pg.select_option('#uiLang', 'de'); settle(pg, 1500)
        pg.click('#btnAsk'); pg.wait_for_selector('#askPanel:not([hidden])')
        expect_in('the panel in German', 'Um einen Vorschlag bitten', pg.inner_text('#askPanel'))
        pg.fill('#akTask', 'TRAP'); pg.click('#akGo')
        pg.wait_for_function("document.getElementById('askPanel').dataset.status !== ''", timeout=60000); settle(pg, 300)
        expect_in('its reasons in German', 'in Zeile 2', pg.inner_text('#akNotes'))
        pg.click('#akClose'); pg.select_option('#uiLang', 'en'); settle(pg, 1200)
    finally:
        mock.terminate()

def sc_source(pg):
    """Source: the git plugin over GitHub's API (a stand-in), from the Source
    panel: the design committed as a new file, changed and committed again
    (the changes shown first), its history, the first version opened back;
    a commit after someone else's is refused."""
    mock = subprocess.Popen(['node', str(ROOT / 'tests' / 'fixtures' / 'github_mock_server.mjs'), str(GHMOCK)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(0.8)
    def setting(key, value):
        f = pg.locator(f'[data-plugin=git] [data-setting="{key}"]'); f.fill(value); f.press('Tab'); settle(pg, 700)
    try:
        ready(pg); pg.evaluate("localStorage.removeItem('oodDesigner.plugins')"); ready(pg)
        expect('no Repository... until a plugin does source control', pg.is_visible('#btnScm'), False)
        pg.click('#btnPlugins'); pg.wait_for_selector('#plugPanel:not([hidden])'); settle(pg, 600)
        pg.check('#pp-git'); pg.wait_for_selector('[data-plugin=git] [data-setting="token"]', timeout=60000); settle(pg, 300)
        setting('repo', 'owner/demo'); setting('folder', 'designs'); setting('api', f'http://127.0.0.1:{GHMOCK}'); setting('token', 'FAKE-GITHUB-TOKEN-73')
        expect('the token is nowhere in the page', 'FAKE-GITHUB-TOKEN-73' in pg.content(), False)
        pg.click('#ppClose')
        expect('Repository... is there', pg.is_visible('#btnScm'), True)
        drop_kind(pg, 'Push button', 40, 30)
        pg.click('#btnScm'); pg.wait_for_selector('#srcPanel:not([hidden])'); settle(pg, 1500)
        expect_in('the folder listed', 'designs/Hello.rex', pg.inner_text('#scFiles'))
        pg.fill('#scPath', 'designs/MyDialog.rex'); pg.click('#scCheck'); settle(pg, 600)
        expect('a new file', pg.get_attribute('#scState', 'data-state'), 'NEW')
        pg.fill('#scMsg', 'A dialog with a button'); pg.click('#scCommit')
        pg.wait_for_function("document.getElementById('srcPanel').dataset.committed", timeout=30000); settle(pg, 600)
        expect_in('committed', 'Committed', pg.inner_text('#scNotes'))
        expect('now current', pg.get_attribute('#scState', 'data-state'), 'CURRENT')
        pg.click('#scClose')
        pg.click('#formTitle'); settle(pg); set_prop(pg, 'title', 'Greetings')
        pg.click('#btnScm'); pg.wait_for_selector('#srcPanel:not([hidden])'); settle(pg, 1500)
        expect_in('the change shown, as it will be committed', 'Greetings', pg.inner_text('#scDiff .ak-add'))
        pg.screenshot(path=str(SHOTS / 'source_changes.png'))
        pg.evaluate("document.getElementById('srcPanel').dataset.committed = ''")
        pg.fill('#scMsg', 'Title: Greetings'); pg.click('#scCommit')
        pg.wait_for_function("document.getElementById('srcPanel').dataset.committed", timeout=30000); settle(pg, 900)
        expect('committed again', pg.get_attribute('#srcPanel', 'data-committed'), 'ok')
        expect('the history: two commits', pg.locator('#scHistory li').count(), 2)
        expect_in('  newest first', 'Title: Greetings', pg.inner_text('#scHistory li >> nth=0'))
        pg.click('#scHistory li >> nth=1 >> button'); settle(pg, 900)
        expect('the first version shown', 'Greetings' in pg.inner_text('#scVerText'), False)
        pg.screenshot(path=str(SHOTS / 'source_history.png'))
        pg.click('#scVerOpen'); settle(pg, 1500); pg.click('#scClose')
        pg.click('#formTitle'); settle(pg)
        expect('opened back: the title as it was', pg.input_value('#props [data-prop="title"]'), 'My Dialog')
        pg.click('#btnScm'); pg.wait_for_selector('#srcPanel:not([hidden])'); settle(pg, 1500)
        pg.evaluate(f"fetch('http://127.0.0.1:{GHMOCK}/move?path=designs/MyDialog.rex')"); settle(pg, 500)
        pg.click('#scCheck'); settle(pg, 900)
        expect('someone else committed: moved', pg.get_attribute('#scState', 'data-state'), 'MOVED')
        pg.evaluate("document.getElementById('srcPanel').dataset.committed = ''")
        pg.fill('#scMsg', 'Over theirs'); pg.click('#scCommit')
        pg.wait_for_function("document.getElementById('srcPanel').dataset.committed", timeout=30000); settle(pg, 300)
        expect('refused', pg.get_attribute('#srcPanel', 'data-committed'), 'refused')
        expect_in('  saying why', 'moved on', pg.inner_text('#scNotes'))
        pg.click('#scClose')
    finally:
        mock.terminate()

def sc_bound(pg):
    """Bound: the People example, a dialog bound to one object over five
    tables (oorexx_mapped_objects on NoSQLServer). It opens Tom's Person,
    with his phone from per_ext, his employer from com and his addresses
    through per_addr; Save commits a changed name and phone in one
    transaction (the SAVED event says so); an emptied name (NOT NULL) is
    refused in a message, and the dialog stays open. Then (v0.10) another
    employer is picked, an address removed and one added in the row fields,
    and the commit holds them all."""
    ready(pg); open_example(pg, 'examples/People.rex')
    src = program_text(pg)
    expect('round trip in the browser is byte-identical', src, (SITE / 'examples/People.rex').read_text())
    expect('the form names its object', snap(pg)['binding']['object'], 'Person')
    pg.click('#formTitle'); settle(pg)
    expect('the binding in the form\'s properties', pg.input_value('#props [data-prop="databases"]'), 'ent=ent')
    expect_in('SAVED among the form\'s events', 'SAVED', pg.inner_text('#tree'))
    pg.screenshot(path=str(SHOTS / 'bound_design.png'))
    run(pg)
    pg.wait_for_selector('.ood-dlg', timeout=60000); settle(pg, 1500)
    fields = pg.locator('.ood-dlg input[type="text"], .ood-dlg input:not([type])')
    expect('the name, from per', fields.nth(0).input_value(), 'Tom Dyer')
    expect('the phone, from per_ext', fields.nth(1).input_value(), '0141 555 0100')
    t = dlg_text(pg) + ' ' + pg.evaluate("[...document.querySelectorAll('.ood-dlg select')].flatMap((s) => [...s.selectedOptions].map((o) => o.textContent)).join(' ')")   # (inner_text has a drop-down's options in Chromium only)
    expect_in('the employer, through per_company', 'Anduin', t)
    expect_in('the addresses, through per_addr', 'Byres Road', t)
    expect_in('  both of them', 'Augasse 2-6', t)
    pg.screenshot(path=str(SHOTS / 'bound_run.png'))
    fields.nth(0).fill(''); settle(pg, 200)
    press(pg, 'Save'); settle(pg, 1500)
    expect_in('an empty name: refused, in a message', 'NOT NULL', pg.inner_text('body'))
    pg.screenshot(path=str(SHOTS / 'bound_refused.png'))
    press(pg, 'OK'); settle(pg, 500)
    expect('the dialog stays open', pg.locator('.ood-dlg').count() >= 1, True)
    fields = pg.locator('.ood-dlg input[type="text"], .ood-dlg input:not([type])')
    fields.nth(0).fill('Tom Dyer (Alchemy)'); fields.nth(1).fill('0141 555 0199'); settle(pg, 200)
    # v0.10: the reference picker, the selected row's fields, Remove and Add
    combo = pg.locator('.ood-dlg select').first
    expect('the employer is chosen in a combo box', combo.evaluate('s => s.options[s.selectedIndex].textContent'), 'Anduin')
    expect('  it offers none and every company', combo.evaluate('s => [...s.options].map(o => o.textContent)'), ['', 'Anduin', 'WU Wien'])
    combo.select_option(label='WU Wien'); settle(pg, 200)
    rows = pg.locator('.ood-dlg tbody tr')
    expect('the first address shown in its fields', fields.nth(2).input_value(), 'Byres Road')
    rows.nth(1).click(); settle(pg, 800)
    expect('another row selected: its fields', fields.nth(2).input_value() + '|' + fields.nth(3).input_value(), 'Augasse 2-6|Wien')
    press(pg, 'Remove'); settle(pg, 800)
    expect('Remove: one row left', rows.count(), 1)
    expect('  the fields show the row that is left', fields.nth(2).input_value(), 'Byres Road')
    press(pg, 'Add'); settle(pg, 800)
    expect('Add: a new row', rows.count(), 2)
    expect('  its fields empty and open', [fields.nth(2).input_value(), fields.nth(2).is_enabled()], ['', True])
    fields.nth(2).fill('Great Western Road'); fields.nth(3).fill('Glasgow'); settle(pg, 200)
    rows.nth(0).click(); settle(pg, 800)
    expect('  leaving the row writes its cells', ' '.join(rows.nth(1).inner_text().split()), 'Great Western Road Glasgow')
    pg.screenshot(path=str(SHOTS / 'bound_edit.png'))
    press(pg, 'Save')
    r = wait_end(pg)
    expect('saved: closed with OK', r['rc'], 1)
    out = pg.inner_text('#out')
    expect_in('the SAVED event ran after the commit', 'saved: Tom Dyer (Alchemy) (0141 555 0199)', out)
    expect_in('  the chosen employer was committed', 'employer: WU Wien', out)
    expect_in('  the kept address', 'address: Byres Road / Glasgow', out)
    expect_in('  the added address', 'address: Great Western Road / Glasgow', out)
    expect('  the removed one is gone', 'Augasse' in out, False)

def sc_overview(pg):
    """Overview (Rony's bird's-eye view): the event tree starts closed with a
    count of coded events per control; controls with code carry a mark on
    the form; "With code only" filters; "All code" shows every piece in form
    order, and a heading opens that piece."""
    ready(pg); open_example(pg, 'examples/Calculator.rex')
    expect('the tree starts closed: no events of b7 shown', pg.locator('#tree [data-ev="b7.CLICKED"]').count(), 0)
    expect('  b7 shows one coded event', pg.locator('#tree .obj:has([data-ctl="b7"]) .cnt').inner_text(), '1 ●')
    expect('  the form is open (it is selected)', pg.locator('#tree [data-ev="form.INIT"]').count(), 1)
    expect('b7 has a code mark on the form', pg.locator('#client .dz[data-name="b7"] .dz-code').inner_text(), '1')
    expect('  lcd has none', pg.locator('#client .dz[data-name="lcd"] .dz-code').count(), 0)
    pg.click('#client .dz[data-name="bAdd"] .dz-code'); settle(pg, 300)
    expect('a mark opens its control in the tree', pg.locator('#tree [data-ev="bAdd.CLICKED"]').count(), 1)
    pg.click('#tOpenAll'); settle(pg, 300)
    expect('Open all shows every control\'s events', pg.locator('#tree [data-ev="b9.CLICKED"]').count(), 1)
    pg.check('#tCodedOnly'); settle(pg, 300)
    expect('With code only hides lcd', pg.locator('#tree .name[data-ctl="lcd"]').count(), 0)
    pg.uncheck('#tCodedOnly'); pg.click('#tCloseAll'); settle(pg, 300)
    pg.click('#tAllCode'); settle(pg, 600)
    heads = pg.locator('#allCode h3').all_inner_texts()
    expect('All code: one heading a piece, form first', heads[0].startswith('form · INIT'), True)
    expect('  every event and method there', len(heads), pg.evaluate('oodDesigner.snap.events.length + oodDesigner.snap.methods.length'))
    expect('  the code itself', 'self~digit(7)' in pg.inner_text('#allCode'), True)
    expect('  methods last', ' '.join(heads[-1].split()), ' '.join(pg.evaluate("OodT('code.method', oodDesigner.snap.methods.slice(-1)[0])").split()))
    pg.screenshot(path=str(SHOTS / 'overview_allcode.png'))
    pg.click('#allCode h3[data-piece="bEnter.CLICKED"]'); settle(pg, 600)
    expect('a heading opens that piece', pg.input_value('#code'), 'self~enter')
    expect('  and the code pane is back', pg.locator('#allCode').is_hidden(), True)


def sc_labgraph(pg):
    """Database Lab graph (ChatGPT's, merged): the People tables made by SQL in
    the lab, drawn as boxes with their foreign keys and the link table as a
    junction; a box selects its table. For the bound People design the
    designer fills the object lines from ObjectStore~graphLines (Claude's
    OodBoundGraph.cls), and the graph outlines the Person object; text typed
    there by the user is kept."""
    ready(pg); open_example(pg, 'examples/People.rex')
    pg.click('#btnDatabaseLab'); pg.wait_for_selector('#dbNew', state='visible', timeout=60000); settle(pg, 1500)
    pg.fill('#dbNew', 'ent'); pg.click('#dbCreate'); settle(pg, 2500)
    ddl = [l for l in (ROOT / 'data/ent.sql').read_text().splitlines() if l.startswith('CREATE TABLE')]
    for sql in ddl:
        pg.fill('#dbSql', sql); pg.click('#dbRun'); settle(pg, 1500)
    expect('the six tables made in the lab', sorted(pg.evaluate("[...document.querySelectorAll('#dbTables option')].map(o => o.value).filter(Boolean)")),
           sorted(['com', 'per', 'per_ext', 'addr', 'per_addr', 'note']))
    pg.wait_for_function('window.oodObjectLines !== undefined', timeout=60000)
    lines = pg.input_value('#dbObjectLines')
    expect_in('the bound design\'s object lines filled in', 'OBJECT\tPERSON\tENT.per', lines)
    expect_in('  with its link part', 'PART\tPERSON\taddresses\tLINK\tENT.addr\tENT.per_addr\tSHARED', lines)
    pg.click('#dbTabGraph'); settle(pg, 2500)
    expect('tables drawn as boxes', pg.locator('#dbGraph .db-graph-table').count(), 5)
    expect('per_addr drawn as a junction', pg.locator('#dbGraph .db-graph-junction[data-table="per_addr"]').count(), 1)
    expect('the Person object outlined', pg.locator('#dbGraph .db-graph-objects > *').count() > 0, True)
    expect_in('foreign keys drawn with ON DELETE', pg.evaluate("OodT('db.graphDelete')"), pg.inner_text('#dbGraph'))
    pg.screenshot(path=str(SHOTS / 'lab_graph.png'))
    pg.locator('#dbGraph').screenshot(path=str(SHOTS / 'lab_graph_svg.png'))
    # the title: since the drag-to-connect (PR #3) a column row is a link target
    at = pg.evaluate("(() => { const t = document.querySelector('#dbGraph .db-graph-table[data-table=\"addr\"] text'); t.scrollIntoView({ block: 'center' }); const r = t.getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()")
    pg.mouse.click(*at); settle(pg, 1200)          # (Playwright's own click misses a scaled SVG text in WebKit)
    expect('a box selects its table', pg.input_value('#dbTables'), 'addr')
    pg.fill('#dbObjectLines', 'OBJECT\tMINE\tENT.com'); pg.click('#dbClose'); settle(pg, 300)
    pg.click('#btnDatabaseLab'); settle(pg, 3000)
    expect('text the user typed is kept', pg.input_value('#dbObjectLines'), 'OBJECT\tMINE\tENT.com')


def sc_catch(pg):
    """CATCH and FINALLY (ooRexx r13514+, Rexx Parser 20261115): a "do … finally"
    block dragged from the palette is drawn with its CATCH and FINALLY lanes;
    a block goes into the FINALLY body; the program asks its ooRexx (v0.18: by
    compiling a lone clause, not by revision).  v0.22: Run asks the page's own
    ooRexx too.  One that knows neither word (ooRexx/WASM 0.2.4) refuses, saying
    why; one that knows both (ooRexx/WASM 0.2.5, trunk r13564) runs it, and
    pressing C runs the FINALLY body."""
    ready(pg); open_example(pg, 'examples/Calculator.rex')
    pick_event(pg, 'bClear', 'CLICKED'); wait_graph(pg)
    pg.drag_and_drop('#gPalette .gpal:text-is("do … finally")', '#graph .gdrop[data-parent="0"][data-index="1"]'); wait_graph(pg)
    expect('a DO with a CATCH and a FINALLY drawn', [blocks(pg, 'do'), blocks(pg, 'catch'), blocks(pg, 'finally')], [1, 1, 1])
    expect_in('  the CATCH shows its condition', 'catch co = syntax', pg.inner_text('#graph .gb.k-catch'))
    fid = pg.get_attribute('#graph .gb.k-finally', 'data-id')
    pg.drag_and_drop('#gPalette .gpal:text-is("say")', f'#graph .gdrop[data-parent="{fid}"][data-index="1"]'); wait_graph(pg)
    lines = [l.strip() for l in code_lines(pg)]
    expect('a block dropped into the FINALLY body', lines[lines.index('finally') + 1], 'say "text"')
    pg.locator('#graph .gb.k-catch > .gh').click(); settle(pg)
    expect_in('  CATCH explains itself', 'CATCH', pg.inner_text('#gExplain'))
    pg.screenshot(path=str(SHOTS / 'catch_graph.png'))
    src = program_text(pg)
    expect_in('the program asks its ooRexx about CATCH', 'oodProbe = .Routine~new("oodProbe", "catch syntax")', src)
    expect_in('  and about FINALLY', 'oodProbe = .Routine~new("oodProbe", "finally")', src)
    expect('  not by revision', 'RexxInfo~revision' in src, False)
    pg.click('#btnRun')
    pg.wait_for_function("document.querySelector('.ood-dlg') || document.getElementById('status').textContent.includes('CATCH')", timeout=60000); settle(pg, 500)
    if not pg.locator('.ood-dlg').count():
        log('  this ooRexx does not know CATCH:', status(pg))
        expect_in('Run refused on this ooRexx, which does not know CATCH, saying why', 'does not know', status(pg))
        expect('  and nothing ran', pg.locator('.ood-dlg').count(), 0)
        return
    log('  this ooRexx knows CATCH and FINALLY: Run goes ahead')
    for k in ['4', '2']: press(pg, k)
    press(pg, 'C'); settle(pg, 800)
    expect('C still clears', pg.input_value('.ood-dlg input'), '0')
    expect_in('  and the FINALLY body ran', 'text', pg.inner_text('#out'))
    expect('  (v0.77) the output can be seen: its pane keeps its height beside a long graph', pg.evaluate("document.getElementById('out').getBoundingClientRect().height") >= 90, True)
    pg.screenshot(path=str(SHOTS / 'catch_run.png'))
    press(pg, 'Close'); expect('closed with Cancel', wait_end(pg)['rc'], 2)


def sc_labdrag(pg):
    """Database Lab graph, drag to connect (ChatGPT's, PR #3, model v0.1.3), on
    the real ooRexx model: three tables made by SQL with no foreign keys; a
    key dragged onto a column makes a real NoSQLServer foreign key; after the
    second, the link table is drawn as a junction; a drag from a column that
    is not a key makes nothing (silently: reported to ChatGPT)."""
    pg.set_viewport_size({'width': 1280, 'height': 1300})   # (all three tables in view: Playwright does not scroll SVG in Firefox)
    ready(pg); open_example(pg, 'examples/Calculator.rex')
    pg.click('#btnDatabaseLab'); pg.wait_for_selector('#dbNew', state='visible', timeout=60000); settle(pg, 1500)
    pg.fill('#dbNew', 'shop'); pg.click('#dbCreate'); settle(pg, 2500)
    for sql in ['CREATE TABLE customers (id INTEGER PRIMARY KEY, name VARCHAR(40))',
                'CREATE TABLE sales (id INTEGER PRIMARY KEY, total INTEGER)',
                'CREATE TABLE customers_sales (customers_id INTEGER NOT NULL, sales_id INTEGER NOT NULL)']:
        pg.fill('#dbSql', sql); pg.click('#dbRun'); settle(pg, 1500)
    pg.click('#dbTabGraph'); settle(pg, 2500)
    expect('three tables, no arrows yet', [pg.locator('#dbGraph .db-graph-table').count(), pg.locator('#dbGraph .db-graph-junction').count()], [3, 0])
    def drag(a, b):
        src = pg.locator(f'#dbGraph .db-graph-column[data-db-table="{a[0]}"][data-db-column="{a[1]}"]')
        dst = pg.locator(f'#dbGraph .db-graph-column[data-db-table="{b[0]}"][data-db-column="{b[1]}"]')
        src.scroll_into_view_if_needed(); sb = src.bounding_box(); db = dst.bounding_box()
        pg.mouse.move(sb['x'] + sb['width'] / 2, sb['y'] + sb['height'] / 2); pg.mouse.down()
        pg.mouse.move(db['x'] + db['width'] / 2, db['y'] + db['height'] / 2, steps=8); pg.mouse.up(); settle(pg, 2500)
    drag(('customers_sales', 'sales_id'), ('sales', 'id'))
    expect('a drag from a column that is not a key makes nothing', pg.locator('#dbGraph .db-graph-edges > *, #dbGraph .db-graph-junction').count(), 0)
    drag(('customers', 'id'), ('customers_sales', 'customers_id'))
    expect_in('  a key dragged onto a column: a relationship', pg.evaluate("OodT('db.graphLinked')"), pg.inner_text('#dbNotice'))
    drag(('sales', 'id'), ('customers_sales', 'sales_id'))
    expect('after two drags the link table is a junction', pg.locator('#dbGraph .db-graph-junction[data-table="customers_sales"]').count(), 1)
    pg.click('#dbTabSql'); settle(pg, 300)
    pg.fill('#dbSql', "INSERT INTO customers_sales (customers_id, sales_id) VALUES (1, 1)"); pg.click('#dbRun'); settle(pg, 1500)
    said = (pg.inner_text('#dbNotice') + ' ' + pg.inner_text('#dbResults')).upper()
    expect('the foreign keys are real: a row with no parent refused', 'FOREIGN' in said or 'REFERENCE' in said or 'PARENT' in said, True)
    pg.click('#dbTabGraph'); settle(pg, 1500)
    pg.locator('#dbGraph').screenshot(path=str(SHOTS / 'lab_drag.png'))


def sc_calsize(pg):
    """v0.79 (Tom's report): a new month calendar has the size a calendar needs,
    and every control is drawn on the form at the size it has when it runs."""
    ready(pg)
    set_prop(pg, 'w', 270); set_prop(pg, 'h', 200)
    drop_kind(pg, 'Month calendar', 20, 20); set_prop(pg, 'name', 'calDay')
    drop_kind(pg, 'Push button', 400, 300); set_prop(pg, 'text', 'OK'); pg.select_option('#props [data-prop="role"]', 'OK'); settle(pg)
    drawn = pg.evaluate("""(() => { const q = (s) => { const e = document.querySelector(s); return [e.offsetWidth, e.offsetHeight]; };
      return { cal: q('#client .dz[data-name="calDay"]'), form: q('#client'), foot: (() => {
        const a = document.querySelector('.dz-cal').getBoundingClientRect(), b = document.querySelector('.dz-cal-foot').getBoundingClientRect(); return Math.round(b.bottom - a.top); })() } })()""")
    pg.locator('#client').screenshot(path=str(SHOTS / 'calsize_design.png'))
    run(pg)
    ran = pg.evaluate("""(() => { const e = document.querySelector('.ood-mc'), f = document.querySelector('.ood-client');
      const a = e.getBoundingClientRect(), b = e.querySelector('.ood-mc-foot').getBoundingClientRect();
      const o = { cal: [e.offsetWidth, e.offsetHeight], form: [f.offsetWidth, f.offsetHeight], foot: Math.round(b.bottom - a.top) };
      const w = e.style.width, h = e.style.height; e.style.width = e.style.height = 'max-content'; o.need = [e.offsetWidth, e.offsetHeight]; e.style.width = w; e.style.height = h; return o; })()""")
    pg.locator('.ood-dlg').screenshot(path=str(SHOTS / 'calsize_run.png'))
    log('  drawn', drawn, 'ran', ran)
    expect('the form is drawn at the size it runs at', drawn['form'], ran['form'])
    expect('the calendar is drawn at the size it runs at', drawn['cal'], ran['cal'])
    expect('all of the calendar fits', ran['cal'][0] >= ran['need'][0] and ran['cal'][1] >= ran['need'][1], True)
    expect('no empty band under it (10 pixels at most)', ran['cal'][1] - ran['need'][1] <= 10, True)
    expect('its last line is drawn where it runs (2 pixels)', abs(drawn['foot'] - ran['foot']) <= 2, True)
    press(pg, 'OK'); expect('ended with OK', wait_end(pg)['rc'], 1)

def sc_newkinds(pg):
    """v0.16, on ooDialog/WASM v0.21: an up-down dropped after an entry field
    takes it as buddy; a month calendar; a tool tip; the track bar's DRAG. Run:
    the arrow changes the buddy's number, DELTAPOS runs, a day picked runs
    SELECT, the tip shows on hover."""
    ready(pg)
    set_prop(pg, 'w', 270); set_prop(pg, 'h', 180)          # the form: room for a calendar
    drop_kind(pg, 'Entry field', 20, 30); set_prop(pg, 'name', 'txtCount')
    set_prop(pg, 'tip', 'How many, 1 to 9')
    drop_kind(pg, 'Up-down', 190, 30)
    expect('the up-down took the entry field as buddy', [c for c in snap(pg)['controls'] if c['type'] == 'UPDOWN'][0]['buddy'], 'txtCount')
    set_prop(pg, 'min', 1); set_prop(pg, 'max', 9); set_prop(pg, 'pos', 3)
    drop_kind(pg, 'Month calendar', 20, 80); set_prop(pg, 'name', 'calDay')
    expect('the calendar is drawn on the form', pg.locator('#client .dz[data-name="calDay"] .dz-cal-grid span.today').count(), 1)
    drop_kind(pg, 'Text', 290, 30); set_prop(pg, 'name', 'lblOut'); set_prop(pg, 'w', 110)
    drop_kind(pg, 'Push button', 400, 300); set_prop(pg, 'text', 'OK'); pg.select_option('#props [data-prop="role"]', 'OK'); settle(pg)
    pick_event(pg, 'ud1', 'DELTAPOS')
    expect_in('the arguments named in the heading', 'pos, delta, id, hwnd, ud', pg.inner_text('#codeTitle') if pg.locator('#codeTitle').count() else pg.inner_text('body'))
    type_code(pg, 'use arg pos, delta\nself~lblOut~setText("Up-down:" pos + delta)')
    pick_event(pg, 'calDay', 'SELECT')
    type_code(pg, 'use arg startDate\nself~lblOut~setText("Picked:" startDate~standardDate)')
    m = pg.locator('#client .dz[data-name="ud1"] .dz-code')
    expect('the narrow up-down shows its code mark beside it', m.is_visible() and m.bounding_box()['x'] >= pg.locator('#client .dz[data-name="ud1"]').bounding_box()['x'] + 18, True)
    src = program_text(pg)
    expect_in('setBuddy, not AUTOBUDDY', 'self~ud1~setBuddy(self~txtCount)', src)
    expect_in('the tip in the program', 'tips~addTool(self~txtCount, "How many, 1 to 9")', src)
    pg.screenshot(path=str(SHOTS / 'newkinds_design.png'))
    run(pg)
    expect('the buddy shows the first position', pg.input_value('.ood-dlg input'), '3')
    pg.locator('.ood-dlg .ood-ud button').first.click(); settle(pg, 600)
    expect('up: the buddy follows', pg.input_value('.ood-dlg input'), '4')
    expect_in('DELTAPOS ran with pos and delta', 'Up-down: 4', dlg_text(pg))
    day = pg.locator('.ood-dlg .ood-mc-day:not(.ood-mc-other)', has_text=re.compile('^15$')).first
    iso = day.get_attribute('data-date'); day.click(); settle(pg, 600)
    expect_in('SELECT ran with the day', 'Picked: ' + iso.replace('-', ''), dlg_text(pg))
    box = pg.locator('.ood-dlg input').first.bounding_box()
    pg.mouse.move(box['x'] + 8, box['y'] + 5); settle(pg, 1200)
    expect('the tip shows on hover', pg.evaluate("(() => { const t = document.querySelector('.ood-tip'); return t && !t.hidden ? t.textContent : null })()"), 'How many, 1 to 9')
    pg.screenshot(path=str(SHOTS / 'newkinds_run.png'))
    press(pg, 'OK'); expect('ended with OK', wait_end(pg)['rc'], 1)

def sc_resize(pg):
    """v0.17: a resizable form (ResizingAdmin). Anchors are offered only once
    the form is resizable; a list anchored to all four edges stretches, a
    button anchored right and bottom moves and keeps its size, when the
    running dialog is made 120 px wider and 80 px taller."""
    ready(pg)
    drop_kind(pg, 'List box', 20, 20); set_prop(pg, 'name', 'lstItems')
    expect('no anchor while the form is fixed', pg.locator('#props [data-prop="anchor"]').count(), 0)
    pg.click('#formTitle'); settle(pg)
    expect('the form is selected: its resizable box is there', pg.locator('#props [data-prop="resizable"]').count(), 1)
    pg.check('#props [data-prop="resizable"]'); settle(pg)
    expect('the form shows a grip', pg.evaluate("document.getElementById('form').classList.contains('dz-resizable')"), True)
    pg.click('#client .dz[data-name="lstItems"]'); settle(pg)
    for e in ('RIGHT', 'BOTTOM'): pg.check(f'#props [data-prop="anchor"] input[data-opt="{e}"]'); settle(pg, 300)
    expect('its anchored edges marked', pg.evaluate("[...document.querySelector('#client .dz[data-name=\"lstItems\"]').classList].filter(c => c.startsWith('anc-')).sort().join(' ')"), 'anc-b anc-l anc-r anc-t')
    drop_kind(pg, 'Push button', 300, 200); set_prop(pg, 'text', 'OK'); pg.select_option('#props [data-prop="role"]', 'OK'); settle(pg)
    for e in ('LEFT', 'TOP'): pg.uncheck(f'#props [data-prop="anchor"] input[data-opt="{e}"]'); settle(pg, 300)
    for e in ('RIGHT', 'BOTTOM'): pg.check(f'#props [data-prop="anchor"] input[data-opt="{e}"]'); settle(pg, 300)
    src = program_text(pg)
    expect_in('inherits ResizingAdmin', 'subclass UserDialog inherit ResizingAdmin', src)
    expect_in('the button moves with the corner', '.array~of("STATIONARY", "RIGHT"), .array~of("STATIONARY", "BOTTOM"), .array~of("MYLEFT", "LEFT"), .array~of("MYTOP", "TOP"))', src)
    pg.screenshot(path=str(SHOTS / 'resize_design.png'))
    run(pg)
    def box(sel): return pg.locator('.ood-dlg ' + sel).first.bounding_box()
    okb = lambda: pg.locator('.ood-dlg button', has_text=re.compile('^OK$')).first.bounding_box()
    lst0, ok0 = box('select'), okb()
    pg.evaluate("(() => { const c = document.querySelector('.ood-client'); c.style.width = (c.clientWidth + 120) + 'px'; c.style.height = (c.clientHeight + 80) + 'px'; })()")
    settle(pg, 800)
    lst1, ok1 = box('select'), okb()
    expect('the list stretched 120 px wide', round(lst1['width'] - lst0['width']), 120)
    expect('  and 80 px tall', round(lst1['height'] - lst0['height']), 80)
    expect('  its corner stayed', (round(lst1['x'] - lst0['x']), round(lst1['y'] - lst0['y'])), (0, 0))
    expect('the button moved 120 px right and 80 px down', (round(ok1['x'] - ok0['x']), round(ok1['y'] - ok0['y'])), (120, 80))
    expect('  its size kept', (round(ok1['width']), round(ok1['height'])), (round(ok0['width']), round(ok0['height'])))
    pg.screenshot(path=str(SHOTS / 'resize_run.png'))
    press(pg, 'OK'); expect('ended with OK', wait_end(pg)['rc'], 1)

def sc_libmulti(pg):
    """Libraries, several files (v0.22: checkboxes, not a radio group): the
    main file is ticked at first; tick a second; Install installs both and
    shows what each offers; Use adds a ::requires for each."""
    ready(pg); open_example(pg, 'examples/Calculator.rex')
    pg.click('#btnLibraries'); pg.wait_for_selector('#libPanel .lp-lib', timeout=60000)
    pg.fill('#lpFilter', 'oorexx_logging'); pg.wait_for_timeout(1500)
    pg.click('#lpList .lp-lib[data-lib="alchemy:oorexx_logging"]'); pg.wait_for_selector('#lpDetail h3', timeout=60000)
    boxes = pg.locator('#lpDetail input[name=lpFile]')
    expect('the files are checkboxes', set(boxes.evaluate_all('xs => xs.map(x => x.type)')), {'checkbox'})
    expect('  the main file ticked at first', pg.locator('#lpDetail input[name=lpFile]:checked').evaluate_all('xs => xs.map(x => x.value.split("/").pop())'), ['LoggingCore.cls'])
    pg.uncheck('#lpDetail input[value$="LoggingCore.cls"]')
    expect('nothing ticked: Install is off', pg.is_disabled('#lpInstall'), True)
    pg.check('#lpDetail input[value$="LoggingCore.cls"]'); pg.check('#lpDetail input[value$="LoggingControl.cls"]')
    pg.click('#lpInstall'); pg.wait_for_selector('#lpGoodies .lp-file', timeout=90000)
    pg.wait_for_function("!document.getElementById('lpUse').disabled", timeout=90000)
    expect('what each file offers, under its name', pg.locator('#lpGoodies .lp-file').all_inner_texts(), ['LoggingControl.cls', 'LoggingCore.cls'])
    pg.screenshot(path=str(SHOTS / 'libmulti.png'))
    pg.click('#lpUse'); pg.wait_for_function("document.getElementById('libPanel').hidden", timeout=30000); settle(pg, 900)
    expect('a ::requires for each', snap(pg)['requires'], ['lib/alchemy/LoggingControl.cls', 'lib/alchemy/LoggingCore.cls'])
    src = program_text(pg)
    expect_in('  in the program', '::requires "lib/alchemy/LoggingControl.cls"', src)
    expect_in('  both', '::requires "lib/alchemy/LoggingCore.cls"', src)

def sc_msgicon(pg):
    """ooDialog/WASM v0.31.0 keeps its KDE icons in oodKdeIcons.txt, beside
    oodWeb.cls, and a host loads five files.  Without that file nothing fails:
    a message box shows an emoji instead of the icon.  So: set the C button to
    call infoDialog, run, press C, and look for the KDE icon (v0.27)."""
    ready(pg); open_example(pg, 'examples/Calculator.rex')
    pick_event(pg, 'bClear', 'CLICKED'); type_code(pg, 'call infoDialog "Cleared"')
    run(pg); press(pg, 'C')
    pg.wait_for_selector('.ood-msgbox', timeout=30000); settle(pg, 400)
    expect_in('the message box says it', 'Cleared', pg.inner_text('.ood-msgbox .ood-msgtext'))
    expect('with the KDE icon, not an emoji', pg.locator('.ood-msgbox img.ood-msgicon').count(), 1)
    expect('  the information icon', pg.get_attribute('.ood-msgbox img.ood-msgicon', 'alt'), 'information')
    pg.screenshot(path=str(SHOTS / 'msgicon.png'))
    pg.click('.ood-msgbox button.ood-def'); settle(pg, 500)
    expect('the message box is gone', pg.locator('.ood-msgbox').count(), 0)
    press(pg, 'Close'); expect('closed with Cancel', wait_end(pg)['rc'], 2)

def red_left(pg):
    """The leftmost red pixel on the dialog's drawing canvases (the port's
    canvas.ood-gdi over a control), -1 when there is none."""
    return pg.evaluate("""() => {
      let best = -1;
      for (const cv of document.querySelectorAll('.ood-dlg canvas.ood-gdi')) {
        const g = cv.getContext('2d'), d = g.getImageData(0, 0, cv.width, cv.height).data;
        const off = cv.offsetLeft;
        for (let i = 0; i < d.length; i += 4)
          if (d[i] > 200 && d[i + 1] < 60 && d[i + 2] < 60) {
            const x = off + (i / 4) % cv.width;
            if (best < 0 || x < best) best = x;
          }
      }
      return best; }""")

def sc_mover(pg):
    """The Mover example (v0.29): a DRAWAREA its DRAW draws on with a DC, a
    TIMER that redraws it each tick, and the form's KEYDOWN.  The box is red;
    its left edge is read from the canvas.  Four right arrows move it right,
    two left arrows back; Stop ends the run."""
    ready(pg); open_example(pg, 'examples/Mover.rex')
    src = program_text(pg)
    expect_in('KEYDOWN is connected', 'self~connectKeyPress("on_form_keydown", "ALL")', src)
    expect_in('the area is a white rectangle', 'self~createWhiteRect(', src)
    expect_in('its _redraw runs its DRAW with a DC', 'self~on_field_draw(dc, area)', src)
    run(pg); settle(pg, 800)
    x0 = red_left(pg)
    expect('the box is drawn', x0 >= 0, True)
    pg.click('.ood-dlg', position={'x': 20, 'y': 40})
    for _ in range(4): pg.keyboard.press('ArrowRight'); settle(pg, 120)
    settle(pg, 500)
    x1 = red_left(pg)
    log('  the box\'s left edge:', x0, '->', x1)
    expect('four right arrows move it right', x1 > x0, True)
    for _ in range(2): pg.keyboard.press('ArrowLeft'); settle(pg, 120)
    settle(pg, 500)
    x2 = red_left(pg)
    expect('two left arrows move it back, not all the way', x0 < x2 < x1, True)
    pg.screenshot(path=str(SHOTS / 'mover.png'))
    # Stop is pressed while the modal dialog's backdrop covers the page: it must
    # be in reach (v0.29), and the run must leave nothing behind
    pg.click('#btnStop'); wait_end(pg); settle(pg, 300)
    expect('Stop, pressed over the backdrop, ends the run and leaves nothing', pg.evaluate("() => document.querySelectorAll('body > [class^=\"ood-\"]').length"), 0)

def colour_left(pg, test, tries=20):
    """The leftmost pixel on the dialog's drawing canvases whose r, g, b pass
    test (a JavaScript expression in r, g, b), -1 when there is none.  A
    redraw reaches the canvas as several messages from the worker, so a read
    can fall between the white and the player: read again, up to tries times."""
    for _ in range(tries):
        x = colour_left_once(pg, test)
        if x >= 0: return x
        settle(pg, 50)
    return -1
def colour_left_once(pg, test):
    return pg.evaluate("""(test) => {
      const ok = new Function('r', 'g', 'b', 'return ' + test);
      let best = -1;
      for (const cv of document.querySelectorAll('.ood-dlg canvas.ood-gdi')) {
        const g = cv.getContext('2d'), d = g.getImageData(0, 0, cv.width, cv.height).data;
        const off = cv.offsetLeft;
        for (let i = 0; i < d.length; i += 4)
          if (ok(d[i], d[i + 1], d[i + 2])) {
            const x = off + (i / 4) % cv.width;
            if (best < 0 || x < best) best = x;
          }
      }
      return best; }""", test)

import os
GAME_CORE = pathlib.Path(os.environ.get('GAME_CORE', '/tmp/gamecore'))

def sc_platformer(pg):
    """The Platformer example (v0.30), on ChatGPT's game core
    (oorexx_game_core).  Run first with no core: the program says to install
    it.  Then hand the core's three files to Libraries (Files from this
    computer), install Input.cls (its ::requires bring the other two), and run
    again: the program finds the core itself (oodGameLoad), the level is
    drawn, and holding the right arrow moves the blue player right."""
    if not (GAME_CORE / 'Input.cls').exists():
        log('  SKIP: no game core in', GAME_CORE, '(set GAME_CORE)'); return
    ready(pg); open_example(pg, 'examples/Platformer.rex')
    src = program_text(pg)
    expect_in('the program requires the game pieces', '::requires "OodGame.cls"', src)
    expect_in('and finds the core itself', 'oodGameLoad(.context~package', src)
    pg.click('#btnRun')              # the message box comes from INIT, before the dialog shows
    pg.wait_for_selector('.ood-msgbox', timeout=60000); settle(pg, 300)
    expect_in('no core: the program says to install it', 'Libraries', pg.inner_text('.ood-msgbox .ood-msgtext'))
    pg.screenshot(path=str(SHOTS / 'platformer_nocore.png'))
    pg.click('.ood-msgbox button.ood-def'); settle(pg, 300)
    pg.click('#btnStop'); wait_end(pg); settle(pg, 300)
    pg.click('#btnLibraries'); pg.wait_for_selector('#libPanel .lp-lib', timeout=60000)
    pg.set_input_files('#lpFiles', files=[{'name': f, 'mimeType': 'text/plain', 'buffer': (GAME_CORE / f).read_bytes()} for f in ('GameCore.cls', 'Platform.cls', 'Input.cls')])
    pg.wait_for_selector('#lpList .lp-lib[data-lib^="local:"]', timeout=30000)
    pg.click('#lpList .lp-lib[data-lib^="local:"]'); pg.wait_for_selector('#lpDetail h3', timeout=30000)
    for box in pg.locator('#lpDetail input[name=lpFile]:checked').all(): box.uncheck()
    pg.check('#lpDetail input[value$="Input.cls"]')
    pg.click('#lpInstall'); pg.wait_for_function("!document.getElementById('lpUse').disabled", timeout=60000); settle(pg, 500)
    pg.screenshot(path=str(SHOTS / 'platformer_libraries.png'))
    pg.click('#lpClose'); settle(pg, 300)
    expect('no ::requires added: the program finds the core itself', snap(pg)['requires'], ['OodGame.cls'])
    run(pg); settle(pg, 1200)
    expect('no message box this time', pg.locator('.ood-msgbox').count(), 0)
    blue = 'b > 200 && r < 60 && g < 60'
    x0 = colour_left(pg, blue)
    expect('the player is drawn, blue', x0 >= 0, True)
    expect('the ground is drawn too', colour_left(pg, 'g > 100 && r < 60 && b < 60') >= 0, True)
    pg.click('.ood-dlg', position={'x': 20, 'y': 20})
    pg.keyboard.down('ArrowRight'); settle(pg, 600); pg.keyboard.up('ArrowRight'); settle(pg, 400)
    x1 = colour_left(pg, blue)
    log('  the player\'s left edge:', x0, '->', x1)
    expect('holding the right arrow moves the player right', x1 > x0 + 10, True)
    pg.screenshot(path=str(SHOTS / 'platformer.png'))
    # how often a read of the canvas finds no player: a redraw reaches the
    # canvas as several worker messages, so a read between them can see the
    # area half drawn.  Before v0.31 (white first, then the drawing) 25-29%
    # of painted frames lacked the player; with erase off and the renderer's
    # background each pixel is painted once, and none may.
    reads = [colour_left_once(pg, blue) for _ in range(200)]
    log('  canvas reads without the player:', sum(1 for x in reads if x < 0), 'of', len(reads))
    # the same, read at each animation frame, just before the browser paints:
    # what the screen shows
    painted = pg.evaluate("""() => new Promise((done) => {
      const cv = [...document.querySelectorAll('.ood-dlg canvas.ood-gdi')].pop(), g = cv.getContext('2d');
      let frames = 0, missing = 0;
      const look = () => {
        const d = g.getImageData(0, 0, cv.width, cv.height).data;
        let seen = false;
        for (let i = 0; i < d.length && !seen; i += 4) seen = d[i + 2] > 200 && d[i] < 60 && d[i + 1] < 60;
        frames++; if (!seen) missing++;
        if (frames < 300) requestAnimationFrame(look); else done([missing, frames]);
      };
      requestAnimationFrame(look); })""")
    log('  frames painted without the player:', painted[0], 'of', painted[1])
    expect('erase off and a background: no frame without the player (no flicker)', painted[0], 0)
    pg.click('#btnStop'); wait_end(pg); settle(pg, 300)
    expect('Stop ends the run and leaves nothing', pg.evaluate("() => document.querySelectorAll('body > [class^=\"ood-\"]').length"), 0)

CRATE_DIR = pathlib.Path(os.environ.get('CRATE_DIR', '/tmp/cc'))
CRATE_GEN = pathlib.Path(os.environ.get('CRATE_GEN', '/tmp/ccgen/CrateCrasher.rex'))

def red_frames(pg, n=300):
    """Read the drawing canvas at each of n animation frames (what the screen
    is about to show) and count its red pixels: [counts...]."""
    return pg.evaluate("""(n) => new Promise((done) => {
      const cv = [...document.querySelectorAll('.ood-dlg canvas.ood-gdi')].pop(), g = cv.getContext('2d');
      const out = [];
      const look = () => {
        const d = g.getImageData(0, 0, cv.width, cv.height).data;
        let red = 0;
        for (let i = 0; i < d.length; i += 4) if (d[i] > 200 && d[i + 1] < 60 && d[i + 2] < 60) red++;
        out.push(red);
        if (out.length < n) requestAnimationFrame(look); else done(out);
      };
      requestAnimationFrame(look); })""", n)

def sc_cratecrasher(pg):
    """Muse's Crate Crasher (external: CRATE_DIR holds CrateCrasher.cls, CRATE_GEN
    the program the designer generated from cratecrasher_design.rex), run as a
    user would: open the program, hand CrateCrasher.cls to Libraries, run.
    Logs what the panel does; checks only that it runs and draws."""
    if not (CRATE_DIR / 'CrateCrasher.cls').exists() or not CRATE_GEN.exists():
        log('  SKIP: no Crate Crasher in', CRATE_DIR, CRATE_GEN); return
    ready(pg)
    pg.set_input_files('#file', str(CRATE_GEN)); settle(pg, 800)
    log('  requires after opening:', snap(pg)['requires'])
    pg.click('#btnRun'); settle(pg, 4000)
    log('  first run, CrateCrasher.cls not installed: dialog shown', pg.locator('.ood-dlg').count(), '| output:', pg.inner_text('#out')[-300:].replace('\n', ' / '))
    if pg.locator('#btnStop:not([disabled])').count(): pg.click('#btnStop')
    settle(pg, 500)
    pg.click('#btnLibraries'); pg.wait_for_selector('#libPanel .lp-lib', timeout=60000)
    pg.set_input_files('#lpFiles', files=[{'name': 'CrateCrasher.cls', 'mimeType': 'text/plain', 'buffer': (CRATE_DIR / 'CrateCrasher.cls').read_bytes()}])
    pg.wait_for_selector('#lpList .lp-lib[data-lib^="local:"]', timeout=30000)
    pg.click('#lpList .lp-lib[data-lib^="local:"]'); pg.wait_for_selector('#lpDetail h3', timeout=30000)
    pg.click('#lpInstall'); pg.wait_for_function("!document.getElementById('lpUse').disabled", timeout=60000); settle(pg, 500)
    pg.click('#lpUse'); settle(pg, 800)
    if pg.locator('#libPanel:not([hidden])').count(): pg.click('#lpClose'); settle(pg, 300)
    log('  requires after Libraries Use:', snap(pg)['requires'])
    pg.click('#btnRun'); settle(pg, 5000)
    dl = pg.locator('.ood-dlg').count()
    log('  second run: dialogs', dl, '| output:', pg.inner_text('#out')[-300:].replace('\n', ' / '))
    if dl == 0 or pg.locator('.ood-msgbox').count():
        pg.screenshot(path=str(SHOTS / 'cratecrasher_fail.png'))
        expect('Crate Crasher runs', dl > 0 and pg.locator('.ood-msgbox').count() == 0, True); return
    pg.screenshot(path=str(SHOTS / 'cratecrasher_ready.png'))
    cv = pg.evaluate("() => { const c = [...document.querySelectorAll('.ood-dlg canvas.ood-gdi')].pop(); return [c.width, c.height]; }")
    log('  drawing canvas, pixels:', cv)
    still = red_frames(pg, 120)
    log('  ready (ball parked), red pixels per frame: min', min(still), 'max', max(still))
    pg.click('.ood-dlg', position={'x': 20, 'y': 20})
    t0 = pg.evaluate('performance.now()')
    pg.keyboard.down('ArrowRight'); settle(pg, 1000); pg.keyboard.up('ArrowRight')
    log('  right arrow held 1 s')
    pg.keyboard.press('ArrowUp'); settle(pg, 300)
    play = red_frames(pg, 300)
    full = max(play)
    thin = sum(1 for r in play if r < full * 0.5)
    log('  playing, red pixels per frame: max', full, '| frames under half of it (the white fill shown):', thin, 'of', len(play))
    pg.screenshot(path=str(SHOTS / 'cratecrasher.png'))
    log('  score label:', pg.locator('.ood-dlg').inner_text().replace('\n', ' | ')[:200])
    expect('Crate Crasher runs and draws', full > 0, True)
    pg.click('#btnStop'); wait_end(pg); settle(pg, 300)

def comp_field(pg, key, value):
    i = pg.locator(f'#compPanel [data-key="{key}"]')
    if i.evaluate('e => e.tagName') == 'SELECT': i.select_option(value)
    else: i.fill(value)
def sc_components(pg):
    """Components (v0.59): a logon panel and a 3270 mainframe screen from the palette, set up
    in their page builders (a user added, its password not kept), the data map, then a run:
    log on, the LOGGEDON code connects the screen, which signs on and reaches the account."""
    ready(pg)
    pg.wait_for_selector('#kinds [data-component="logon"]', timeout=30000)
    expect('no COMPONENT kind in the palette', pg.locator('#kinds div[data-kind="COMPONENT"]').count(), 0)
    set_prop(pg, 'w', 360); set_prop(pg, 'h', 300); set_prop(pg, 'residency', 'UK')
    pg.drag_and_drop('#kinds [data-component="logon"]', '#client', target_position={'x': 20, 'y': 12})
    pg.wait_for_selector('#compPanel', timeout=20000); settle(pg)
    names = [c['name'] for c in snap(pg)['controls']]
    expect_in('logon members placed', 'logon1User', names); expect_in('the component', 'logon1', names)
    # a refused setting: LDAP without a directory
    comp_field(pg, 'source', 'ldap'); comp_field(pg, 'endpoint', ''); pg.click('#cpOk'); settle(pg, 600)
    expect('refused while LDAP has no directory', pg.locator('#compPanel .cp-note.bad').count(), 1)
    comp_field(pg, 'source', 'file'); comp_field(pg, 'endpoint', 'file:users.txt')
    pg.fill('#compPanel .cp-users input[type="text"]', 'TOM'); pg.fill('#compPanel .cp-users input[type="password"]', 'demo')
    pg.click('#compPanel .cp-users button'); settle(pg, 1500)
    expect('password field cleared', pg.input_value('#compPanel .cp-users input[type="password"]'), '')
    users = pg.evaluate('window.OodComponentsPage.files["users.txt"] || ""')
    expect("a users line made (" + pg.inner_text("#compPanel .cp-users .hint") + ")", users.startswith("TOM:1:"), True); expect('no password kept', 'demo' in users, False)
    pg.screenshot(path=str(SHOTS / 'dz_components_builder.png'))
    pg.click('#cpOk'); pg.wait_for_selector('#compPanel', state='detached', timeout=10000); settle(pg)
    pg.click('#kinds [data-component="mainframe"]'); pg.wait_for_selector('#compPanel', timeout=20000); settle(pg)
    comp_field(pg, 'signon', 'logon1')
    comp_field(pg, 'navigate', 'wait:USERID|field:1=%u|field:2=%p|enter|wait:ACCOUNT SUMMARY')
    comp_field(pg, 'fields', 'BALANCE@6,20,14')
    pg.click('#cpOk'); pg.wait_for_selector('#compPanel', state='detached', timeout=10000); settle(pg)
    mf = [c for c in snap(pg)['controls'] if c['name'] == 'mainframe1'][0]
    expect_in('mainframe settings applied', 'signon=logon1', mf.get('settings', ''))
    # the data map: both endpoints, neither refused
    pg.click('#tree [data-ctl="form"]'); settle(pg)
    pg.click('#btnDataMap'); pg.wait_for_selector('#cpMap'); settle(pg)
    mp = pg.inner_text('#cpMap'); expect_in('users file in the map', 'file:users.txt', mp); expect_in('screens in the map', 'scripted:bank-screens.txt', mp)
    expect_in('nothing refused', ', 0', pg.inner_text('#cpMapSummary'))
    pg.screenshot(path=str(SHOTS / 'dz_components_map.png'))
    pg.click('#cpClose'); settle(pg)
    pick_event(pg, 'logon1', 'LOGGEDON'); type_code(pg, 'self~mainframe1~connect')
    run(pg)
    pg.locator('.ood-dlg input').nth(0).fill('TOM'); pg.locator('.ood-dlg input').nth(1).fill('demo')
    press(pg, 'Log on')
    pg.wait_for_function("document.querySelector('.ood-dlg') && document.querySelector('.ood-dlg').innerText.includes('ACCOUNT SUMMARY')", timeout=60000)
    settle(pg, 500); pg.screenshot(path=str(SHOTS / 'dz_components_run.png'))
    expect_in('signed on to the account screen', 'ACCOUNT SUMMARY', dlg_text(pg))

def sc_studio(pg):
    """The studio on the page (v0.66): studio.html loads ooDialog/WASM and the files
    tools/wiretree.rex laid out (studio-files.json), and runs oodstudio.rex: the
    designer written in ooDialog itself comes up, its menus answer."""
    pg.goto(f'http://localhost:{PORT}/studio.html')
    pg.wait_for_selector('text=Choose a kind in the palette, then click on the form to place it.', timeout=120000)
    settle(pg, 1500)
    expect('the page is cross-origin isolated', pg.evaluate('crossOriginIsolated'), True)
    n = pg.evaluate('fetch("studio-files.json").then(r => r.json()).then(l => l.length)')
    expect('the studio has its files (' + str(n) + ')', n > 300, True)
    pg.click('text=Tools'); settle(pg, 800)
    expect('its Tools menu', pg.locator('text=Plugin views...').count() >= 1, True)
    pg.screenshot(path=str(SHOTS / 'dz_studio.png'))
    pg.keyboard.press('Escape'); settle(pg, 300)
    pg.click('#tog'); settle(pg, 300)
    expect('the Output button opens the program output', pg.locator('#out').is_visible(), True)


def sc_loading(pg):
    """v0.82: the pages load in few requests, and opened again download only what changed
    (oodserve.mjs's ETags); a file that is missing is an error said, not a Rexx file."""
    import urllib.request, urllib.error, tempfile, shutil
    asked = []; pg.on('request', lambda r: asked.append(r.url))
    pg.goto(f'http://localhost:{PORT}/studio.html'); pg.wait_for_selector('.ood-menubar', timeout=120000)
    expect('the studio in few requests (' + str(len(asked)) + ')', len(asked) < 40, True)
    pg.route('**/studio-files.data', lambda r: r.fulfill(status=404, body='Not Found'))
    pg.goto(f'http://localhost:{PORT}/studio.html'); settle(pg, 2500)
    expect_in('a file missing: said', 'The studio could not start: Error: studio-files.data: 404', pg.inner_text('#loading'))
    pg.unroute('**/studio-files.data')
    d = pathlib.Path(tempfile.mkdtemp()); (d / 'a.cls').write_text('say 1' * 400); port = PORT + 9
    srv = subprocess.Popen(['node', str(SITE / 'oodserve.mjs'), str(d), '--port', str(port)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    def get(tag=None, gz=False):
        q = urllib.request.Request(f'http://127.0.0.1:{port}/a.cls', headers={**({'If-None-Match': tag} if tag else {}), **({'Accept-Encoding': 'gzip'} if gz else {})})
        try:
            with urllib.request.urlopen(q) as r: return r.status, r.headers['ETag'], len(r.read())
        except urllib.error.HTTPError as e: return e.code, e.headers['ETag'], len(e.read())
    try:
        time.sleep(1.2); st, tag, n = get()
        expect('a file: with its tag', (st, bool(tag), n), (200, True, 2000)); expect('  packed: the same tag', get(gz=True)[:2], (200, tag))
        expect('  asked again with the tag: 304, nothing sent', get(tag), (304, tag, 0)); expect('  among others', get('"x", ' + tag)[0], 304)
        (d / 'a.cls').write_text('say 2' * 401)
        st, new, n = get(tag); expect('changed: sent again, with a new tag', (st, new != tag, n), (200, True, 2005))
    finally: srv.terminate(); shutil.rmtree(d)

def sc_studiowork(pg):
    """v0.81: the person's files of the studio on the page are kept: saved, the page
    opened again, found again; downloaded, uploaded, deleted; unsaved work too."""
    import io, zipfile
    def start():
        pg.goto(f'http://localhost:{PORT}/studio.html')
        pg.wait_for_selector('.ood-menubar', timeout=120000); settle(pg, 3000)
    def menu(top, item):
        pg.locator('.ood-menubar >> text=' + top).first.click(); settle(pg, 300)
        pg.locator('.ood-menu >> text=' + item).first.click(); settle(pg, 1500)
    def files(): return pg.locator('#work .file b').all_inner_texts()
    def status(): return pg.evaluate("[...document.querySelectorAll('.ood-dlg')][0].innerText")
    def until(what, test, n=20):
        for _ in range(n):
            if test(): break
            settle(pg, 500)
        expect(what, test(), True)
    start()
    menu('File', 'Save as'); dlg = pg.locator('.ood-dlg').last
    expect('the work folder is empty: none of the designer\'s own files', 'OodDesigner.cls' in dlg.inner_text(), False)
    dlg.locator('input:not([readonly])').first.fill('mine.rex'); pg.keyboard.press('Enter'); settle(pg, 1500)
    pg.click('#work-button'); until('saved: listed under Files', lambda: files() == ['mine.rex'])
    with pg.expect_download() as d: pg.locator('#work .file button:text-is("Download")').first.click()
    src = open(d.value.path(), encoding='utf-8').read(); expect_in('downloaded: the program', '::class MyDialog', src)
    pg.set_input_files('#work input[type=file]', [{'name': 'sent in.rex', 'mimeType': 'text/plain', 'buffer': src.replace('My Dialog', 'Sent in').encode()}])
    until('uploaded: listed too', lambda: files() == ['mine.rex', 'sent in.rex'])
    with pg.expect_download() as d: pg.click('#work button:text-is("Download all (.zip)")')
    z = zipfile.ZipFile(io.BytesIO(open(d.value.path(), 'rb').read()))
    expect('the .zip is whole', (z.testzip(), sorted(z.namelist()), z.read('mine.rex').decode() == src), (None, ['mine.rex', 'sent in.rex'], True))
    pg.screenshot(path=str(SHOTS / 'dz_studiowork.png'))
    start()                                                  # the page opened again
    expect('opened again: the button counts them', pg.inner_text('#work-button'), 'Files (2)')
    menu('File', 'Open...'); dlg = pg.locator('.ood-dlg').last
    expect_in('File > Open... has it', 'sent in.rex', dlg.inner_text() + ' '.join(dlg.locator('option').all_inner_texts()))
    dlg.locator('input:not([readonly])').first.fill('sent in.rex'); pg.keyboard.press('Enter'); settle(pg, 2500)
    expect_in('the uploaded form is open', 'sent in.rex', status())
    pg.locator('.ood-menubar >> text=Run').first.click(); settle(pg, 300); pg.locator('.ood-menu >> text=/^Run/').first.click()
    until('and it runs from there', lambda: pg.locator('.ood-title:has-text("Sent in")').count() > 0 and pg.locator('.ood-dlg').count() > 1)
    pg.keyboard.press('Escape'); settle(pg, 1200)
    menu('File', 'New'); settle(pg, 800)                      # unsaved work on a form with no file
    pg.locator('.ood-dlg select').first.select_option(index=0); settle(pg, 400)
    c = pg.locator('.ood-dlg >> button:text-is("canvas")').first; c.click(position={'x': 100, 'y': 100}); settle(pg, 5000)
    start()
    expect_in('left unsaved: said when it opens again', 'File > Recover unsaved work', status())
    menu('File', 'Recover'); expect_in('and brought back', 'btn1', status())
    pg.click('#work-button'); b = pg.locator('#work .file').first.locator('button').last
    b.click(); expect('deleting asks first', b.inner_text(), 'Really delete?'); b.click()
    until('deleted', lambda: files() == ['sent in.rex'])
    start(); expect('and it stays deleted', pg.inner_text('#work-button'), 'Files (1)')

def sc_undo(pg):
    """v0.84: Undo and Redo on the page designer: a control removed with its code comes back
    with it; buttons and keys; a text field keeps its own Ctrl+Z; quick steps in order."""
    ready(pg)
    expect('nothing to undo at first', (pg.is_disabled('#btnUndo'), pg.is_disabled('#btnRedo')), (True, True))
    expect('Run is on the toolbar\'s first row', pg.evaluate("document.getElementById('btnRun').offsetTop - document.getElementById('btnOpen').offsetTop"), 0)
    drop_kind(pg, 'Push button', 40, 30); pick_event(pg, 'btn1', 'CLICKED')
    pg.fill('#code', 'say "precious"'); pg.click('#formTitle'); settle(pg, 900); before = program_text(pg)
    expect_in('Undo says what', 'the code of BTN1.CLICKED', pg.get_attribute('#btnUndo', 'title'))
    pg.locator('#client .dz[data-name="btn1"]').click(); pg.keyboard.press('Delete'); settle(pg, 900)
    expect('removed', len(snap(pg)['controls']), 0)
    pg.keyboard.press('Control+z'); settle(pg, 1200)
    expect('Ctrl+Z: back', [c['name'] for c in snap(pg)['controls']], ['btn1']); expect('  with its code, the program as it was', program_text(pg) == before, True)
    expect_in('  and said', 'Undone: btn1 removed', pg.inner_text('#status'))
    pg.click('#btnRedo'); settle(pg, 1000); expect('Redo: removed again', len(snap(pg)['controls']), 0)
    for _ in range(3): pg.click('#btnUndo'); settle(pg, 900)
    expect('undone to the start', (len(snap(pg)['controls']), pg.is_disabled('#btnUndo')), (0, True))
    for _ in range(2): pg.locator('#formTitle').click(); pg.keyboard.press('Control+Shift+z'); settle(pg, 900)
    expect('Ctrl+Shift+Z twice: the button and its code', program_text(pg) == before, True)
    pick_event(pg, 'btn1', 'CLICKED'); pg.click('#code'); pg.keyboard.press('End'); pg.keyboard.type(' more'); n = len(snap(pg)['controls'])
    pg.keyboard.press('Control+z'); settle(pg, 900)
    expect('Ctrl+Z in the code is the text\'s own', (len(snap(pg)['controls']), 'precious' in pg.input_value('#code')), (n, True))
    pg.screenshot(path=str(SHOTS / 'dz_undo.png'))
    name = snap(pg)['controls'][0]['name']; pg.locator('#client .dz[data-name="' + name + '"]').click(); set_prop(pg, 'text', 'Kept')
    pg.wait_for_timeout(2500)                              # kept in the browser, 1.5 s after a change
    pg.goto(f'http://localhost:{PORT}/designer.html'); pg.wait_for_function('window.oodDesigner && window.oodDesigner.ready===true', timeout=120000); settle(pg, 1500)
    expect('the page opened again: the work is there', [c['text'] for c in snap(pg)['controls']], ['Kept'])
    expect_in('  and said', 'Your work from last time', pg.inner_text('#status'))
    def project(item): pg.click('#btnProject'); settle(pg, 500); pg.locator('text="' + item + '"').first.click(); settle(pg, 1500)
    project('New project'); expect('New project: empty', len(snap(pg)['controls']), 0)
    project('The project before this one'); expect('  and the one before it back', [c['text'] for c in snap(pg)['controls']], ['Kept'])
    pg.evaluate("localStorage.setItem('oodDesigner.project', 'not a project')")
    pg.goto(f'http://localhost:{PORT}/designer.html'); pg.wait_for_function('window.oodDesigner && window.oodDesigner.ready===true', timeout=120000)
    expect('a kept project that cannot be read: a new one, no failure', len(snap(pg)['controls']), 0)

def sc_studioundo(pg):
    """v0.84: Undo and Redo in the studio: Edit's items and the form's keys."""
    studio_start(pg)
    top = pg.locator('.ood-dlg').first; canvas = pg.locator('.ood-dlg >> button:text-is("canvas")').first
    pg.locator('.ood-dlg select').first.select_option(index=0); settle(pg, 400); canvas.click(position={'x': 100, 'y': 100}); settle(pg, 1200)
    expect_in('a button is added', 'btn1', top.inner_text())
    canvas.click(position={'x': 110, 'y': 106}); settle(pg, 600); pg.keyboard.press('Delete'); settle(pg, 1200); expect('deleted', 'btn1' in top.inner_text().replace('Deleted', ''), False)
    pg.keyboard.press('Control+z'); settle(pg, 1500); expect_in('Ctrl+Z on the form', 'Undone: btn1 removed', top.inner_text()); expect_in('  it is back', 'btn1 (Push button)', top.inner_text())
    studio_menu(pg, 'Edit', 'Undo'); expect_in('Edit, Undo', 'Undone: btn1 added', top.inner_text())
    studio_menu(pg, 'Edit', 'Undo'); expect_in('  no further', 'Nothing to undo.', top.inner_text())
    studio_menu(pg, 'Edit', 'Redo'); expect_in('Edit, Redo', 'Done again: btn1 added', top.inner_text())
    pg.screenshot(path=str(SHOTS / 'dz_studioundo.png'))

def studio_start(pg):
    pg.goto(f'http://localhost:{PORT}/studio.html'); pg.wait_for_selector('.ood-menubar', timeout=120000); settle(pg, 3000)
def studio_menu(pg, top, item):
    pg.locator('.ood-menubar >> text=' + top).first.click(); settle(pg, 300)
    pg.locator('.ood-menu >> text=' + item).first.click(); settle(pg, 1500)
def studio_until(pg, what, test, n=60):
    for _ in range(n):
        if test(): break
        settle(pg, 500)
    expect(what, test(), True)

def sc_studiolibs(pg):
    """v0.83: the platformer example as its own words say: Tools, Libraries, the game core
    found, Input.cls installed with what it requires, then Run. GitHub is stood in for by the
    estate on this computer (ESTATE_PACKAGES); without it, said and skipped."""
    import os
    est = pathlib.Path(os.environ.get('ESTATE_PACKAGES', '/nowhere')); asked = []
    if not list(est.glob('oorexx_game_core_v*')): log('  SKIP: no oorexx_game_core in ESTATE_PACKAGES'); return
    def github(r):
        m = re.match(r'https://raw.githubusercontent.com/animatedads/alchemy/[^/]+/packages/(.*)', r.request.url); f = est / m.group(1) if m else None; asked.append(r.request.url)
        h = {'Access-Control-Allow-Origin': '*', 'Cross-Origin-Resource-Policy': 'cross-origin'}
        if f and f.is_file(): r.fulfill(status=200, body=f.read_bytes(), headers=h)
        else: r.fulfill(status=404, body='404', headers=h)
    pg.context.route(re.compile('githubusercontent|api.github'), github)
    studio_start(pg)
    studio_menu(pg, 'File', 'Open an example'); d = pg.locator('.ood-dlg').last; d.locator('select').first.select_option(index=7); d.locator('button:text-is("Open")').click(); settle(pg, 1500)
    studio_menu(pg, 'Tools', 'Libraries from'); d = pg.locator('.ood-dlg').last
    d.locator('select').first.select_option(index=1); studio_until(pg, 'the Alchemy estate is a provider', lambda: 'Libraries found: ' in d.inner_text() and d.locator('select').nth(1).locator('option').count() > 100)
    d.locator('input:not([readonly])').first.fill('game_core'); d.locator('button:text-is("Find")').click()
    studio_until(pg, 'the index has the game core', lambda: 'Libraries found: 1' in d.inner_text())
    d.locator('select').nth(2).select_option(label='Input.cls'); d.locator('button:text-is("Install")').click()
    studio_until(pg, 'Input.cls installed', lambda: 'Installed ' in d.inner_text() and 'Input.cls.' in d.inner_text())
    expect('  with what it requires', sorted(u.rsplit('/', 1)[1] for u in asked), ['GameCore.cls', 'Input.cls', 'Platform.cls'])
    d.locator('button:text-is("Close")').click(); settle(pg, 600)
    studio_menu(pg, 'Run', '/^Run/'); studio_until(pg, 'the game runs', lambda: 'Coins: 0' in pg.locator('.ood-dlg').last.inner_text())
    settle(pg, 1500); pg.keyboard.down('ArrowRight'); settle(pg, 800); pg.keyboard.up('ArrowRight'); pg.screenshot(path=str(SHOTS / 'dz_studiogame.png'))

def sc_studioassist(pg):
    """v0.83: code assistance in the studio on the page, with a stand-in for the provider: the
    key given in Plugins..., Ask..., a proposal applied, one with a pitfall refused; the key
    in no page, no storage and no kept file."""
    mock = subprocess.Popen(['node', str(ROOT / 'tests' / 'fixtures' / 'assist_mock_server.mjs'), str(MOCK)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(0.8); KEY = 'FAKE-ANTHROPIC-KEY-51'
    def last(): return pg.locator('.ood-dlg').last
    def setting(name, value, secret=False):
        d = last(); box = d.locator('select').nth(1); k = [i for i, t in enumerate(box.locator('option').all_inner_texts()) if name in t][0]
        box.select_option(index=k); settle(pg, 500)
        d.locator('input[type=password]:visible' if secret else 'input:visible:not([type=password])').first.fill(value); d.locator('button:text-is("Set")').click(); settle(pg, 1200)
    try:
        studio_start(pg)
        pg.locator('.ood-dlg select').first.select_option(index=0); settle(pg, 400)      # a push button, its Click opened
        pg.locator('.ood-dlg >> button:text-is("canvas")').first.click(position={'x': 100, 'y': 100}); settle(pg, 1000)
        studio_menu(pg, 'Tools', 'Plugins...'); d = last(); box = d.locator('select').first
        box.select_option(index=[i for i, t in enumerate(box.locator('option').all_inner_texts()) if t.startswith('Code assistance')][0]); settle(pg, 500)
        d.locator('button', has_text='Switch').first.click(); studio_until(pg, 'code assistance is on', lambda: 'assist is on' in last().inner_text())
        log('  settings', last().locator('select').nth(1).locator('option').all_inner_texts())
        setting('address', f'http://127.0.0.1:{MOCK}'); setting('key', KEY, True)
        expect('the key field is empty again', last().locator('input[type=password]').first.input_value(), '')
        pg.screenshot(path=str(SHOTS / 'dz_studioassist_key.png'))
        last().locator('button:text-is("Close")').click(); settle(pg, 800)
        pg.locator('.ood-dlg >> text=btn1 (Push button)').first.dblclick(); settle(pg, 800)
        pg.locator('.ood-dlg >> text=/^Click/').first.click(); settle(pg, 800); pg.locator('.ood-dlg >> text=/^Click/').first.dblclick(); settle(pg, 1200)
        pg.screenshot(path=str(SHOTS / 'dz_studioassist_open.png'))
        studio_menu(pg, 'Code', 'Ask'); d = last(); expect_in('Ask is open', 'Ask for a proposal', d.inner_text())
        d.locator('input').first.fill('GOOD: add up 1 to 10 and show it'); d.locator('button:text-is("Propose")').click()
        studio_until(pg, 'a proposal that passes', lambda: 'total = total + i' in ' '.join(t.input_value() for t in d.locator('textarea').all()))
        pg.screenshot(path=str(SHOTS / 'dz_studioassist.png'))
        d.locator('button', has_text='Apply').click(); settle(pg, 1500)
        studio_menu(pg, 'Code', 'Ask'); d = last(); d.locator('input').first.fill('TRAP'); d.locator('button:text-is("Propose")').click()
        studio_until(pg, 'one with a pitfall: refused, the reason shown', lambda: 'Boston Crab: P1' in ' '.join(d.locator('option').all_inner_texts()))
        expect('  Apply cannot be pressed', d.locator('button', has_text='Apply').is_enabled(), False)
        settle(pg, 4000)                                     # what is kept, told
        kept = pg.evaluate("""async () => { const db = await new Promise((y) => { const r = indexedDB.open('oodStudioWork', 1); r.onsuccess = () => y(r.result); });
          const all = await new Promise((y) => { const r = db.transaction('files').objectStore('files').getAll(); r.onsuccess = () => y(r.result); });
          return [all.length, all.map((f) => new TextDecoder().decode(f.data)).join(' ') + JSON.stringify(Object.assign({}, localStorage)) + JSON.stringify(Object.assign({}, sessionStorage))]; }""")
        expect('the good proposal was applied: it is in the form as it is kept', 'total = total + i' in kept[1], True)
        expect('the key is in no kept file or storage', KEY in kept[1], False); expect('  nor in the page', KEY in pg.content(), False)
    finally: mock.terminate()

def sc_studioproject(pg):
    """v0.82: a project of two forms and a page of documentation, saved in the studio on the
    page, is whole when the page is opened again; the file dialogs list what they say."""
    def start():
        pg.goto(f'http://localhost:{PORT}/studio.html'); pg.wait_for_selector('.ood-menubar', timeout=120000); settle(pg, 3000)
    def menu(top, item):
        pg.locator('.ood-menubar >> text=' + top).first.click(); settle(pg, 300)
        pg.locator('.ood-menu >> text=' + item).first.click(); settle(pg, 1500)
    def text(): return pg.locator('.ood-dlg').first.inner_text()
    def until(what, test):
        for _ in range(30):
            if test(): break
            settle(pg, 500)
        expect(what, test(), True)
    def lists(): return [o.strip() for o in pg.locator('.ood-dlg').last.locator('option').all_inner_texts()]
    start()
    menu('Project', 'New form'); menu('View', 'The form with its documentation')
    menu('File', 'Save project'); d = pg.locator('.ood-dlg').last
    expect('Files of type: one kind, named', 'ooDialog projects (*.oodproj)' in lists(), True)
    d.locator('input:not([readonly])').first.fill('shop.oodproj'); pg.keyboard.press('Enter')
    until('saved: two forms and a document', lambda: '2 form(s), 1 document(s)' in text())
    until('its four files kept', lambda: pg.inner_text('#work-button') == 'Files (4)')
    start()
    menu('File', 'Open project'); names = lists()
    expect('Open project lists projects only', ('shop.oodproj' in names, 'Form2.rex' in names), (True, False))
    pg.locator('.ood-dlg').last.locator('input:not([readonly])').first.fill('shop.oodproj'); pg.keyboard.press('Enter')
    until('opened again: whole', lambda: 'shop.oodproj opened: 2 form(s), 1 document(s)' in text())
    menu('File', 'Open...'); names = lists()
    expect('Open lists programs only', ('Form2.rex' in names, 'MyDialog.rex' in names, 'shop.oodproj' in names, 'Form2.md' in names), (True, True, False, False))

def sc_studioexamples(pg):
    """v0.81: every example of the studio's own list opens and runs on the page (before,
    none opened: the folder was a variable never set)."""
    pg.goto(f'http://localhost:{PORT}/studio.html')
    pg.wait_for_selector('.ood-menubar', timeout=120000); settle(pg, 3000)
    says = {'Calculator': 'Enter', 'Threads': 'Start work', 'Tabs': 'Mike Cowlishaw', 'Contacts': 'Mike Cowlishaw', 'Tree view': 'Read the level', 'A person': 'Glasgow', 'A box': 'arrows move the box', 'Platformer': 'game core'}
    def menu(top, item):
        pg.locator('.ood-menubar >> text=' + top).first.click(); settle(pg, 300)
        pg.locator('.ood-menu >> text=' + item).first.click(); settle(pg, 1000)
    for i in range(8):
        menu('File', 'Open an example'); d = pg.locator('.ood-dlg').last; box = d.locator('select').first
        name = box.locator('option').nth(i).inner_text(); box.select_option(index=i); d.locator('button:text-is("Open")').click(); settle(pg, 1500)
        want = [v for k, v in says.items() if name.startswith(k)][0]
        menu('Run', '/^Run/'); t = ''
        for _ in range(40):
            t = ' '.join(pg.locator('.ood-dlg').all_inner_texts()[1:]) + ' '.join(pg.locator('.ood-dlg:not(:first-of-type) input').evaluate_all('l => l.map(e => e.value)'))
            if want in t: break
            settle(pg, 500)
        expect('runs: ' + name, want in t, True)
        pg.screenshot(path=str(SHOTS / ('studio_example%d.png' % (i + 1))))
        for _ in range(8):                                    # closed again: its message boxes, then itself
            if pg.locator('.ood-dlg').count() < 2: break
            last = pg.locator('.ood-dlg').last; ok = last.locator('button:text-is("OK")')
            if last.locator('.ood-x').count(): last.locator('.ood-x').first.click()
            elif ok.count(): ok.first.click()
            else: pg.keyboard.press('Escape')
            settle(pg, 700)
        expect('  and ends', pg.locator('.ood-dlg').count(), 1)
    # the bound form's database: a change saved, the page opened again, the change there
    def person():
        menu('File', 'Open an example'); d = pg.locator('.ood-dlg').last; d.locator('select').first.select_option(index=5); d.locator('button:text-is("Open")').click(); settle(pg, 1500)
        menu('Run', '/^Run/'); pg.wait_for_selector('.ood-title:has-text("A person")', timeout=60000); settle(pg, 1500)
        return pg.locator('.ood-dlg').last
    d = person(); d.locator('input').nth(1).fill('0141 555 0199'); d.locator('button:text-is("Save")').click(); settle(pg, 5000)
    pg.click('#work-button'); rows = pg.locator('#work .file b').all_inner_texts()
    expect('the database is one row under Files', rows.count('ent/'), 1); pg.screenshot(path=str(SHOTS / 'dz_studiofiles.png'))
    pg.goto(f'http://localhost:{PORT}/studio.html'); pg.wait_for_selector('.ood-menubar', timeout=120000); settle(pg, 3000)
    d = person(); expect('the page opened again: the database has the change', d.locator('input').nth(1).input_value(), '0141 555 0199')

def sc_studioplugins(pg):
    """v0.80: the studio page finds its plugins as a user gets it: Code, Portability...
    opens its report (before, its status line said PLUGINHOST where there was none)."""
    pg.goto(f'http://localhost:{PORT}/studio.html')
    pg.wait_for_selector('.ood-dlg', timeout=120000); pg.wait_for_selector('.ood-menubar', timeout=60000); settle(pg, 3000)
    pg.locator('.ood-menubar >> text=Code').first.click(); settle(pg, 400)
    pg.locator('.ood-menu >> text=Porta').first.click(); settle(pg, 4000)
    pg.screenshot(path=str(SHOTS / 'dz_studioplugins.png'))
    t = pg.inner_text('body')
    expect('no name of a variable for a reason', 'PLUGINHOST' in t, False)
    expect('the report is open', pg.locator('.ood-dlg >> text=Close').count() > 0, True)
    pg.locator('.ood-dlg >> button:text-is("Close")').last.click(); settle(pg, 600)
    pg.locator('.ood-menubar >> text=Tools').first.click(); settle(pg, 400)
    pg.locator('.ood-menu >> text=Plugins...').first.click(); settle(pg, 2000)
    dlg = pg.locator('.ood-dlg').last; box = dlg.locator('select').first
    n = box.locator('option').count(); expect('its plugins are listed (' + str(n) + ')', n >= 10, True)
    off = []
    for i in range(n):                                       # each switched on, as a person would
        title = box.locator('option').nth(i).inner_text()
        if title.endswith('(on)'): continue
        box.select_option(index=i); settle(pg, 400)
        dlg.locator('button', has_text='Switch').first.click(); settle(pg, 2500)
        now = box.locator('option').nth(i).inner_text()
        if now == title: off.append(title + ' :: ' + ' | '.join(dlg.inner_text().split('\n'))[-260:])
    pg.screenshot(path=str(SHOTS / 'dz_studioplugins.png'))
    for o in off: log('  not on:', o)
    expect('every plugin can be switched on', len(off), 0)
    dlg.locator('button:text-is("Close")').click(); settle(pg, 800)
    body = pg.evaluate("[...document.querySelectorAll('.ood-dlg option')].map(o => o.text).join(' ')"); expect('the agent box says it cannot run agents in a browser', 'not in a browser' in body, True)
    pg.screenshot(path=str(SHOTS / 'dz_studioplugins.png'))

def sc_studiocage(pg):
    """v0.86: Steel Cage in the studio on the page: its
    classes fetched when a network is opened, Enter typing at a machine."""
    asked = []; pg.on('request', lambda r: asked.append(r.url) if 'steelcage.data' in r.url else None)
    pg.goto(f'http://localhost:{PORT}/studio.html')
    pg.wait_for_selector('.ood-dlg', timeout=120000); pg.wait_for_selector('.ood-menubar', timeout=60000); settle(pg, 3000)
    menu = lambda bar, item: (pg.locator('.ood-menubar >> text=' + bar).first.click(), settle(pg, 400), pg.locator('.ood-menu >> text=' + item).first.click(), settle(pg, 2000))
    menu('Tools', 'Plugin views')                              # (the studio offers every plugin's views)
    dlg = pg.locator('.ood-dlg').last; box = dlg.locator('select').first
    box.select_option(index=next(i for i in range(box.locator('option').count()) if 'Steel Cage' in box.locator('option').nth(i).inner_text())); settle(pg, 300)
    dlg.locator('button', has_text='Open').first.click(); settle(pg, 2000)
    body = lambda w, secs=90: pg.locator('.ood-dlg >> text=' + w).first.wait_for(timeout=secs * 1000)
    but = lambda w: (pg.locator('.ood-dlg >> button:text-is("%s")' % w).first.click(), settle(pg, 500))
    pg.screenshot(path=str(SHOTS / 'dz_studiocage.png'))
    pg.keyboard.type('office'); but('New'); body('office made')
    expect('nothing fetched yet', len(asked), 0)
    but('Open'); body('office is open: 5 machines')
    expect('its classes fetched when it was opened', len(asked), 1)
    pg.keyboard.type('ADMIN: ping -c 1 10.0.20.40'); pg.keyboard.press('Enter'); body('1 received, 0% packet loss')
    settle(pg, 3000); expect('nothing of it among the person\'s files', 'Files (0)' in pg.inner_text('body'), True)
    pg.screenshot(path=str(SHOTS / 'dz_studiocage.png'))

def sc_tls(pg):
    """oodserve.mjs --tls (v0.66): HTTPS with a self-signed certificate made at start, naming
    localhost and --name; the page cross-origin isolated over it; --log writes a line a request."""
    import ssl, socket
    port = PORT + 7
    srv = subprocess.Popen(['node', str(SITE / 'oodserve.mjs'), str(SITE), '--port', str(port), '--tls', '--name', 'demo.example', '--log'],
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    try:
        time.sleep(1.5)
        ctx = ssl.create_default_context(); ctx.check_hostname = False; ctx.verify_mode = ssl.CERT_NONE
        with socket.create_connection(('127.0.0.1', port)) as raw, ctx.wrap_socket(raw, server_hostname='localhost') as tls:
            der = tls.getpeercert(binary_form=True)
        names = subprocess.run(['openssl', 'x509', '-inform', 'DER', '-noout', '-ext', 'subjectAltName'], input=der, capture_output=True).stdout.decode()
        expect_in('the certificate names localhost', 'DNS:localhost', names); expect_in('and --name', 'DNS:demo.example', names)
        expect_in('and 127.0.0.1', 'IP Address:127.0.0.1', names)
        c = pg.context.browser.new_context(ignore_https_errors=True); p2 = c.new_page()
        p2.goto(f'https://localhost:{port}/'); settle(p2, 500)
        expect_in('the landing page', 'ooDialog Designer studio', p2.inner_text('body'))
        p2.goto(f'https://localhost:{port}/designer.html'); settle(p2, 1500)
        expect('isolated over https', p2.evaluate('crossOriginIsolated'), True)
        enc = p2.evaluate("fetch('rexx.wasm').then(r => r.headers.get('content-encoding'))")
        expect('the runtime comes gzipped (v0.69)', enc, 'gzip')
        p2.goto(f'https://localhost:{port}/nothere.txt'); c.close()
    finally:
        srv.terminate(); out = srv.communicate(timeout=10)[0]
    expect_in('it says where it serves', f'https://localhost:{port}/', out)
    expect_in('a request logged', 'GET "/designer.html" 200', out); expect_in('a miss logged', 'GET "/nothere.txt" 404', out)
    expect('no key in what it printed', 'PRIVATE KEY' in out, False)

def sc_project(pg):
    """The project on the page (v0.71): its forms and documentation pages on tabs, as the studio
    has them (one OodProject in the session); a renamed form's tab follows; Code layout (the
    model's OodLayout: this code, all the code, the person's and the project's choice); a page
    written and previewed; the overview; an example opened onto a new tab; the project saved
    as one file, a new one started, and the file opened back."""
    ready(pg)
    tabs = lambda: [t.inner_text().replace('×', '').strip() for t in pg.locator('#tabs .tab').all()]
    on = lambda: pg.locator('#tabs .tab.on').inner_text().replace('×', '').strip()
    def item(menu_button, iid):
        pg.click(menu_button); settle(pg, 300); pg.click(f'#menu div[data-item="{iid}"]'); settle(pg, 1200)
    expect('one tab, the first form', tabs(), ['MyDialog'])
    item('#btnProject', 'newForm')
    expect('New form: a second tab, shown', [len(tabs()), on()], [2, snap(pg)['form']['name']])
    pg.click('#tabs .tab >> nth=0'); settle(pg, 1200)
    expect('the first tab: its own design', snap(pg)['form']['name'], 'MyDialog')
    set_prop(pg, 'name', 'Logon'); settle(pg, 1200)
    expect("renamed: its tab follows", tabs()[0], 'Logon')
    # layout
    drop_kind(pg, 'Push button', 20, 20)
    btn = [c['name'] for c in snap(pg)['controls']][0]
    pick_event(pg, btn, 'CLICKED')
    pg.fill('#code', 'if a = 1 then do\nsay a\nend'); pg.dispatch_event('#code', 'input'); settle(pg, 1200)
    pg.click('#btnLayout'); settle(pg, 400)
    expect_in('the layout in force, said', 'designer', pg.inner_text('#menu .mh').lower())
    pg.click('#menu div[data-item="this"]'); settle(pg, 1500)
    expect('Lay out this code: indented', pg.input_value('#code'), 'if a = 1 then do\n  say a\nend')
    item('#btnLayout', 'mine:oodialog')
    item('#btnLayout', 'project')
    pg.click('#btnLayout'); settle(pg, 400)
    expect_in("the project's layout now in force", "the project's", pg.inner_text('#menu .mh'))
    pg.keyboard.press('Escape'); pg.mouse.click(5, 300); settle(pg, 300)
    # a documentation page
    item('#btnProject', 'docs')
    expect('Documentation of this form: its page on a tab', [on(), pg.is_visible('#docView'), pg.is_visible('#work')], ['📄 Logon', True, False])
    expect_in('the page starts with its title', '# ', pg.input_value('#docText'))
    pg.fill('#docText', '# Log on\n\nWho may **use** it:\n\n- staff\n- <b>not</b> visitors'); pg.dispatch_event('#docText', 'input'); settle(pg, 1200)
    pg.click('#docPreviewBtn'); settle(pg, 600)
    expect('Preview: headings, emphasis, lists', [pg.locator('#docPreview h1').count(), pg.locator('#docPreview strong').count(), pg.locator('#docPreview li').count()], [1, 1, 2])
    expect('  and nothing of the text taken as HTML', pg.locator('#docPreview li b').count(), 0)
    pg.click('#docWrite'); settle(pg, 300)
    # the overview
    item('#btnProject', 'overview')
    expect('the overview: a row a form', pg.locator('#overView table.ov tbody tr').count(), 2)
    expect_in('  the form, with its documentation', 'Logon', pg.inner_text('#overView table.ov tbody tr >> nth=0'))
    expect_in("  the project's layout", 'oodialog', pg.inner_text('#overView'))
    pg.click('#overView table.ov a:text-is("Logon") >> nth=0'); settle(pg, 1200)
    expect('a form clicked there: its tab', [on(), pg.is_visible('#work')], ['Logon', True])
    # an example: a new tab
    pg.select_option('#example', 'examples/Calculator.rex'); settle(pg, 2500)
    forms = lambda: [t for t in tabs() if not t.startswith('📄') and t != 'Overview']
    expect('an example opened onto a new tab (the page and overview tabs still open)', [len(forms()), len(tabs()), on()], [3, 5, snap(pg)['form']['name']])
    # saved as one file, a new project, opened back
    with pg.expect_download() as dl:
        pg.click('#btnProject'); settle(pg, 300); pg.click('#menu div[data-item="save"]')
    path = dl.value.path(); text = open(path, encoding='utf-8').read()
    expect('Save project: one file, a bundle', text.splitlines()[0], '-- ooDialog Designer project bundle 1')
    expect_in('  with the page as written', 'Who may **use** it', text)
    item('#btnProject', 'new')
    expect('New project: one form again', tabs(), ['MyDialog'])
    pg.set_input_files('#projFile', path); settle(pg, 3000)
    expect('Open project: its forms back, nothing else open', [len(forms()), len(tabs())], [3, 3])
    expect_in('  said', 'Opened the project', status(pg))
    item('#btnProject', 'overview')
    expect_in('  its layout', 'oodialog', pg.inner_text('#overView'))
    pg.click('#overView a:text-is("Logon") >> nth=1'); settle(pg, 1200)
    expect_in('  its page as written', 'Who may **use** it', pg.input_value('#docText'))
    pg.screenshot(path=str(SHOTS / 'dz_project.png'))

def sc_pviews(pg):
    """Plugin views on the page (v0.75): the rules plugin switched on, its
    views offered by the Views button; a rule made with a button, its source
    typed in the row's document and checked by the engine as typed; a second
    view chosen; the button gone when the plugin is switched off."""
    ready(pg); pg.evaluate("localStorage.removeItem('oodDesigner.plugins')"); ready(pg)
    expect('no plugin with views: no Views button', pg.is_visible('#btnViews'), False)
    pg.click('#btnPlugins'); pg.wait_for_selector('#plugPanel:not([hidden])'); settle(pg, 600)
    pg.check('#pp-rules'); settle(pg, 4000); pg.click('#ppClose'); settle(pg, 600)
    expect('the rules plugin on: the Views button', pg.is_visible('#btnViews'), True)
    pg.click('#btnViews'); pg.wait_for_selector('#viewPanel:not([hidden])'); settle(pg, 2500)
    expect('its three views offered', pg.locator('#pvView option').count(), 3)
    expect('the first is shown: seven buttons', pg.locator('#pvActs button').count(), 7)
    expect('no rules yet', pg.locator('#pvTable tbody tr').count(), 0)
    pg.fill('#pvInput', 'eligible'); pg.click('#pvActs button[data-act="new"]'); settle(pg, 2500)
    expect_in('New rule: said on the status line', 'Rule eligible made', pg.inner_text('#pvStatus'))
    expect('the rule is a row, chosen', pg.locator('#pvTable tbody tr.on').count(), 1)
    pg.fill('#pvInput', 'customer.age CUSTOMER age'); pg.click('#pvActs button[data-act="bind"]'); settle(pg, 2000)
    expect_in('Bind: a path of the vocabulary', 'Bound customer.age', pg.inner_text('#pvStatus'))
    pg.fill('#pvInput', ''); pg.click('#pvActs button[data-act="edit"]'); settle(pg, 2000)
    expect("Edit: the rule's document under the detail", pg.is_visible('#pvDoc'), True)
    pg.click('#pvDoc'); pg.keyboard.type('if customer.age >= 18 th'); settle(pg, 2500)
    expect_in('typed: checked by the engine as typed, not valid yet', 'INVALID', pg.inner_text('#pvTable tbody tr.on').replace('INCOMPLETE', 'INVALID'))
    expect('the text under the typing is kept', pg.input_value('#pvDoc'), 'if customer.age >= 18 th')
    pg.keyboard.type('en "yes" else "no"'); settle(pg, 2500)
    row = pg.inner_text('#pvTable tbody tr.on')
    expect('typed on: VALID', 'VALID' in row and 'INVALID' not in row, True)
    expect('(v0.76) its chart beside the detail: a node for each of the engine\'s', pg.locator('#pvChart .fnode').count(), 6)
    expect('  no two edge labels run into each other', pg.evaluate("""(() => { const b = [...document.querySelectorAll('#pvChart svg > text')].map((t) => t.getBoundingClientRect());
      return b.some((p, i) => b.some((q, k) => k > i && p.left < q.right && q.left < p.right && p.top < q.bottom && q.top < p.bottom)); })()"""), False)
    ids = pg.evaluate("[...document.querySelectorAll('#pvChart .fnode')].map((g) => g.dataset.node)")
    texts = pg.evaluate("[...document.querySelectorAll('#pvChart .fnode')].map((g) => g.textContent.trim())")
    i = next(k for k, t in enumerate(texts) if 'yes' in t)
    pg.locator('#pvChart .fnode').nth(i).click(); settle(pg, 1500)
    expect_in('a click on the node "yes": the status line names it', ids[i], pg.inner_text('#pvStatus'))
    expect('  it is marked', pg.locator('#pvChart .fnode').nth(i).locator('[stroke="#285ad2"]').count(), 1)
    pg.click('#pvActs button[data-act="edit"]'); settle(pg, 1500)
    expect('  Edit: its place chosen in the source', pg.evaluate("(() => { const t = document.getElementById('pvDoc'); return t.value.slice(t.selectionStart, t.selectionEnd); })()"), '"yes"')
    pg.screenshot(path=str(SHOTS / 'pviews_rules.png'))
    pg.click('#pvActs button[data-act="draft"]'); settle(pg, 2000)
    expect_in('Test draft answers (no tests yet)', 'test', pg.inner_text('#pvStatus').lower())
    pg.select_option('#pvView', index=1); settle(pg, 3000)
    expect_in('(v0.76) the Rule library view: its own buttons', 'show', pg.evaluate("[...document.querySelectorAll('#pvActs button')].map((b) => b.dataset.act).join(' ')"))
    for _ in range(6):                             # Show steps through its modes, to Groups
        if pg.locator('#pvActs button[data-act="group"]').count(): break
        pg.click('#pvActs button[data-act="show"]'); settle(pg, 1800)
    pg.fill('#pvInput', 'Finance/Credit eligible'); pg.click('#pvActs button[data-act="group"]'); settle(pg, 2500)
    expect_in('  Group: the rule put in a group', 'eligible is in Finance/Credit', pg.inner_text('#pvStatus'))
    expect_in("  the engine's group graph on the chart", 'Credit', pg.evaluate("document.getElementById('pvChart').textContent"))
    pg.screenshot(path=str(SHOTS / 'pviews_groups.png'))
    def mode(act):                                # (v0.77) Show until the mode that has this button (None: Languages, which has only Show)
        for _ in range(6):
            have = pg.evaluate("[...document.querySelectorAll('#pvActs button')].map((b) => b.dataset.act)")
            if (act in have) if act else have == ['show']: return
            pg.click('#pvActs button[data-act="show"]'); settle(pg, 1800)
        raise AssertionError('no mode with ' + str(act))
    def press(act, text, wait=2500):
        pg.fill('#pvInput', text); pg.click('#pvActs button[data-act="%s"]' % act); settle(pg, wait)
        return pg.inner_text('#pvStatus')
    chart = lambda: pg.evaluate("document.getElementById('pvChart').textContent")
    mode('kind')
    expect_in('(v0.77) Kinds: Kind sets it', 'eligible is EligibilityRule', press('kind', 'eligible EligibilityRule'))
    expect_in('  the kinds on the chart', 'EligibilityRule', chart())
    mode('classes')
    pg.set_input_files('#pvFileIn', files=[{'name': 'people.cls', 'mimeType': 'text/plain', 'buffer': b'::class Person public\n::attribute age\n::class Member public subclass Person\n'}]); settle(pg, 1200)
    expect('Classes: a file added from the computer, its name in the input line', pg.input_value('#pvInput'), 'people.cls')
    expect_in('  Classes file takes it', 'Classes from people.cls: 2 class', press('classes', 'people.cls'))
    expect_in('  Associate', "eligible is Person's Age", press('associate', 'Person Age eligible'))
    expect('  the class hierarchy on the chart', all(w in chart().upper() for w in ('PERSON', 'MEMBER')), True)
    pg.screenshot(path=str(SHOTS / 'pviews_classes.png'))
    mode('depend')
    pg.select_option('#pvView', index=0); settle(pg, 2500)
    press('new', 'offer'); pg.select_option('#pvView', index=1); settle(pg, 2500)
    mode('depend')
    expect_in('Dependencies: Depend, and the plan', 'offer needs eligible; the plan: eligible offer', press('depend', 'offer eligible'))
    expect('  both on the chart', all(w in chart() for w in ('offer', 'eligible')), True)
    mode(None)
    expect_in('Languages: the one in use, with both rules', 'eligible offer', pg.inner_text('#pvTable tbody'))
    pg.select_option('#pvView', index=2); settle(pg, 2500)
    expect('another view chosen: its own buttons', pg.locator('#pvActs button[data-act="new"]').count(), 0)
    pg.select_option('#pvView', index=0); settle(pg, 2500)
    expect('back: both rules as left', pg.locator('#pvTable tbody tr').count(), 2)
    pg.click('#pvClose'); settle(pg, 500)
    pg.click('#btnPlugins'); pg.wait_for_selector('#plugPanel:not([hidden])'); settle(pg, 600)
    pg.uncheck('#pp-rules'); settle(pg, 1500); pg.click('#ppClose'); settle(pg, 600)
    expect('switched off: the Views button gone', pg.is_visible('#btnViews'), False)

def sc_pterminals(pg):
    """v0.85: the AS/400, MVS and RPG views on the page (oorexx_screen_designer,
    lane screen-designer): an RPG IV program runs at its 5250 screen and is
    answered; one draws with GDDM; a DDS and a BMS checked on their terminals."""
    ready(pg); pg.evaluate("localStorage.removeItem('oodDesigner.plugins')"); ready(pg)
    pg.set_input_files('#projFile', str(ROOT / 'tests' / 'data' / 'customers.oodbundle')); settle(pg, 3000)
    pg.click('#btnPlugins'); pg.wait_for_selector('#plugPanel:not([hidden])'); settle(pg, 600)
    for p in ('screens', 'rpg'): pg.check('#pp-' + p); settle(pg, 5000)
    pg.click('#ppClose'); settle(pg, 600)
    expect('Run is on the toolbar\'s first row with Views... there too', pg.evaluate("document.getElementById('btnRun').offsetTop - document.getElementById('btnOpen').offsetTop"), 0)
    pg.click('#btnViews'); pg.wait_for_selector('#viewPanel:not([hidden])'); settle(pg, 2500)
    names = pg.evaluate("[...document.querySelectorAll('#pvView option')].map((o) => o.textContent)")
    expect('the three views are offered', [any(w in n for n in names) for w in ('5250', '3270', 'RPG')], [True] * 3)
    def view(word): pg.select_option('#pvView', index=next(i for i, n in enumerate(names) if word in n)); settle(pg, 4000)
    def row(word): pg.locator('#pvTable tbody tr', has_text=word).first.click(); settle(pg, 1500)
    def press(act, text, said, secs=60):
        pg.fill('#pvInput', text); pg.click('#pvActs button[data-act="%s"]' % act)
        pg.wait_for_function("(w) => document.getElementById('pvStatus').innerText.includes(w)", arg=said, timeout=secs * 1000); settle(pg, 500)
        return pg.inner_text('#pvDetail')
    view('RPG'); row('MAINT')
    t = press('run', '', 'MAINT line 9 waits')
    expect('Run: the program waits at its screen, 1042 on it', '1042' in t, True)
    pg.fill('#pvInput', 'NAME=Jones; F6'); pg.click('#pvActs button[data-act="send"]')
    pg.wait_for_function("document.getElementById('pvDetail').textContent.includes('1043')", timeout=60000)
    expect('Send F6: the next customer, 1043', '1043' in pg.inner_text('#pvDetail'), True)
    cols = pg.evaluate("document.getElementById('pvDetail').textContent.split('\\n').filter((l) => /Name:|Balance:/.test(l)).map((l) => l.search(/[NB]a/))")
    expect('  its columns stand under each other', len(cols) == 2 and cols[0] == cols[1], True)
    expect('  in a fixed font, no line broken', pg.evaluate("""(() => { const d = document.getElementById('pvDetail'), s = getComputedStyle(d);
      const n = d.textContent.replace(/\\n$/, '').split('\\n').length, r = document.createRange(); r.selectNodeContents(d);
      const tops = new Set([...r.getClientRects()].map((q) => Math.round(q.top))); return s.fontFamily.includes('mono') && tops.size <= n; })()"""), True)
    pg.screenshot(path=str(SHOTS / 'pterminals_rpg.png'))
    press('send', 'F3', 'MAINT line 22 waits')
    row('CHART'); t = press('run', '', 'waits at a picture', 120)
    expect('GDDM: its picture is sketched', len(t.strip()) > 100, True)
    pg.screenshot(path=str(SHOTS / 'pterminals_gddm.png'))
    view('5250'); row('CUSTREC'); press('check', '', 'the Terminal Machine shows the same screen')
    pg.screenshot(path=str(SHOTS / 'pterminals_5250.png'))
    view('3270'); row('CUSTREC'); press('check', '', 'the Terminal Machine shows the same screen')

def sc_pcage(pg):
    """v0.86: Steel Cage on the page: a network from a document, typed at with
    Enter, a cable cut and mended on the chart, wound back; a cloud; its
    classes come only when a network is first opened."""
    asked = []; pg.on('request', lambda r: asked.append(r.url) if 'steelcage.data' in r.url else None)
    ready(pg); pg.evaluate("localStorage.removeItem('oodDesigner.plugins')"); ready(pg)
    pg.click('#btnPlugins'); pg.wait_for_selector('#plugPanel:not([hidden])'); settle(pg, 600)
    pg.check('#pp-cage'); settle(pg, 3000); pg.click('#ppClose'); settle(pg, 600)
    pg.click('#btnViews'); pg.wait_for_selector('#viewPanel:not([hidden])'); settle(pg, 2500)
    say = lambda w, secs=90: pg.wait_for_function("(w) => document.getElementById('pvStatus').innerText.includes(w)", arg=w, timeout=secs * 1000)
    press = lambda a, w, secs=90: (pg.click('#pvActs button[data-act="%s"]' % a), say(w, secs), settle(pg, 400))
    pg.fill('#pvInput', 'office'); press('new', 'office made')
    expect('its text is there to be changed', 'router   EDGE' in pg.input_value('#pvDoc'), True)
    expect('the cage has not been fetched yet', len(asked), 0)
    press('open', '5 machines')
    expect('it was fetched when the network was opened', len(asked), 1)
    expect('five machines in the list', pg.locator('#pvTable tbody tr').count(), 5)
    def at(name): pg.locator('#pvTable tbody tr', has_text=name).first.click(); settle(pg, 600)
    def typed(line, w): pg.fill('#pvInput', line); pg.press('#pvInput', 'Enter'); say(w); settle(pg, 400)
    at('ADMIN'); typed('ping -c 1 10.0.20.40', '0% packet loss')
    expect('Enter typed it at ADMIN', 'ADMIN> ping -c 1 10.0.20.40' in pg.inner_text('#pvDetail'), True)
    expect('  the keyboard stays in the input line', pg.evaluate("document.activeElement.id"), 'pvInput')
    at('WEB'); press('cable', 'link-down')
    expect('the chart says there is no link', 'no link' in pg.inner_text('#pvChart') if pg.locator('#pvChart').count() else pg.evaluate("document.querySelector('#viewPanel svg').textContent.includes('no link')"), True)
    pg.screenshot(path=str(SHOTS / 'pcage_cut.png'))
    at('ADMIN'); typed('ping -c 1 10.0.20.40', '100% packet loss')
    press('back', 'Undone: ADMIN'); press('back', 'Undone: WEB')
    typed('ssh user@10.0.20.40 hostname', 'ADMIN: web'); typed('ping -c 1 10.0.20.40', ' 0% packet loss')
    at('CORE'); typed('show vlan brief', 'CORE:')
    pg.screenshot(path=str(SHOTS / 'pcage_switch.png'))
    press('rematch', 'as it was'); press('close', 'closed')
    pg.fill('#pvInput', 'far hybrid'); press('new', 'far made'); press('open', 'machines', 120)
    typed('WEB: ping -c 1 10.3.1.10', '0% packet loss')
    typed('PLANT: DSPLIBL', 'PLANT:'); 
    typed('PC1: connect PROD', 'PC1: Sign On'); typed('PC1: QSECOFR; SESAME', 'AlchemyOS4 Main Menu')
    expect('a 5250 signed on to an AS/400, in the browser', 'Select one of the following' in pg.inner_text('#pvDetail'), True)
    expect('  its 80 columns are not wrapped', pg.evaluate("getComputedStyle(document.getElementById('pvDetail')).whiteSpace"), 'pre')
    expect('  the password is not shown', 'SESAME; ENTER' in pg.inner_text('#pvDetail'), False)
    pg.screenshot(path=str(SHOTS / 'pcage_cloud.png'))
    press('close', 'closed'); pg.fill('#pvInput', 'night 3am'); press('new', 'night made'); press('open', 'machines', 180)
    press('judge', '6 of 10', 180)
    typed('CORE: configure terminal; interface GigabitEthernet0/1; switchport access vlan 20; end', 'CORE:')
    typed('CORE: configure terminal; ip access-list extended EDGE; no 15; end', 'CORE:')
    press('judge', '10 of 10', 180)
    pg.screenshot(path=str(SHOTS / 'pcage_match.png'))

def sc_newcomer(pg):
    """v0.88: what somebody does who has not read anything: clicks a kind, double-clicks a
    kind, double-clicks a button and types, presses Run at once; then makes mistakes."""
    ready(pg); names = lambda: [c['name'] for c in snap(pg)['controls']]
    pg.dblclick('#kinds div:text-is("Entry field")'); settle(pg, 700)
    expect('a double click on a kind adds one', names(), ['txt1'])
    drop_kind(pg, 'Push button', 40, 70); drop_kind(pg, 'Text', 40, 110)
    pg.dblclick('#client .dz[data-name="lbl1"]'); settle(pg, 500)
    expect('a text has no events: said', status(pg), 'lbl1 has no events.')
    pg.dblclick('#client .dz[data-name="btn1"]'); settle(pg, 800)
    expect('a double click on the button: its event', pg.get_attribute('#tree .ev.cur', 'data-ev'), 'btn1.CLICKED')
    expect('  the keyboard is in the code', pg.evaluate('document.activeElement.id'), 'code')
    pg.keyboard.type('self~lbl1~setText("Hello," self~txt1~getText)')
    run(pg); pg.fill('.ood-dlg input', 'Ann'); press(pg, 'Button'); settle(pg)
    expect_in('Run took what was just typed', 'Hello, Ann', dlg_text(pg)); pg.keyboard.press('Escape'); wait_end(pg)
    chosen = lambda: pg.evaluate("(() => { const c = document.getElementById('code'); return c.value.slice(c.selectionStart, c.selectionEnd); })()")
    type_code(pg, 'a = 1\nsay "hello'); pick_event(pg, 'form', 'INIT')
    pg.click('#btnRun'); pg.wait_for_function("document.getElementById('status').textContent.includes('line 2')", timeout=60000); settle(pg, 700)
    expect('a program that cannot be read: where', status(pg), 'btn1 · CLICKED, line 2: Error 6.3: Unmatched double quote (").')
    expect('  its event is open again', pg.get_attribute('#tree .ev.cur', 'data-ev'), 'btn1.CLICKED')
    expect('  its line is chosen', chosen(), 'say "hello')
    type_code(pg, 'a = 1\nb = a / 0'); pick_event(pg, 'form', 'INIT')
    run(pg); press(pg, 'Button'); pg.wait_for_function("document.getElementById('status').textContent.includes('line 2')", timeout=20000); settle(pg, 600)
    expect('an error while it runs: said while the dialog is still there', [pg.locator('.ood-dlg').count(), 'btn1 · CLICKED, line 2: ' in status(pg), chosen()], [1, True, 'b = a / 0'])
    pg.screenshot(path=str(SHOTS / 'newcomer_error.png'))
    pg.keyboard.press('Escape'); wait_end(pg); settle(pg, 500)
    expect('  and after it', 'btn1 · CLICKED, line 2: ' in status(pg), True)
    type_code(pg, 'say "fine"'); run(pg); press(pg, 'Button'); pg.keyboard.press('Escape'); wait_end(pg); settle(pg, 500)
    expect_in('mended: no error is said', 'ended, rc', status(pg))

def sc_ptrans(pg):
    """v0.89: transactions on the page: the example, its script on AlchemyOS4, a
    line that is not so, and the terminal worked by hand; MVS says why not."""
    ready(pg); pg.evaluate("localStorage.removeItem('oodDesigner.plugins')"); ready(pg)
    pg.click('#btnPlugins'); pg.wait_for_selector('#plugPanel:not([hidden])'); settle(pg, 600)
    pg.check('#pp-cics'); settle(pg, 3000); pg.click('#ppClose'); settle(pg, 600)
    pg.click('#btnViews'); pg.wait_for_selector('#viewPanel:not([hidden])'); settle(pg, 2500)
    say = lambda w, secs=240: pg.wait_for_function("(w) => document.getElementById('pvStatus').innerText.includes(w)", arg=w, timeout=secs * 1000)
    press = lambda a, w: (pg.click('#pvActs button[data-act="%s"]' % a), say(w), settle(pg, 400))
    def typed(line, w): pg.fill('#pvInput', line); pg.press('#pvInput', 'Enter'); say(w); settle(pg, 400)
    press('new', 'The example is in the project'); t0 = time.time()
    pg.click('#pvActs button[data-act="run"]'); settle(pg, 300)
    expect('it says that it is at work', pg.inner_text('#pvStatus'), 'Run: working ...')
    say('as said'); settle(pg, 400); log(f'  the script took {time.time() - t0:.0f} s, its classes fetched too')
    expect('the script on AlchemyOS4, in the browser', 'all 15 as said, on AlchemyOS4' in pg.inner_text('#pvStatus'), True)
    pg.screenshot(path=str(SHOTS / 'ptrans_run.png'))
    was = pg.input_value('#pvDoc'); pg.fill('#pvDoc', was.replace('shows 1,250.50', 'shows 1,250.51')); settle(pg, 400)
    press('run', 'is not so: shows 1,250.51')
    expect('  the line is chosen in the script', pg.evaluate("(() => { const a = document.getElementById('pvDoc'); return a.value.slice(a.selectionStart, a.selectionEnd); })()"), 'shows 1,250.51')
    pg.fill('#pvDoc', was); settle(pg, 400)
    press('start', 'Ready on AlchemyOS4'); typed('shop', 'Sent: shop'); typed('CUSTNO=1042', 'Sent: CUSTNO=1042')
    expect('by hand: Smith', 'Smith' in pg.inner_text('#pvDetail') and '1,250.50' in pg.inner_text('#pvDetail'), True)
    pg.screenshot(path=str(SHOTS / 'ptrans_terminal.png'))
    press('close', 'closed'); press('system', 'MVS runs on a computer only')

def sc_treeclick(pg):
    """(v0.77) Code typed, then a slow click on another event in the tree: the
    code box is saved as it is left, and the tree must not be drawn again
    under the pressed button, or the click is lost."""
    ready(pg); drop_kind(pg, 'List box', 20, 20)
    evs = pg.evaluate("[...document.querySelectorAll('#tree .ev')].map((e) => e.dataset.ev).filter((e) => !e.startsWith('form.') && !e.startsWith('MyDialog.'))")
    name, first = evs[0].split('.'); want = evs[1]
    pick_event(pg, name, first); pg.fill('#code', 'x = 1\n')
    to = pg.locator(f'#tree .ev[data-ev="{want}"]'); to.scroll_into_view_if_needed(); b = to.bounding_box()
    pg.evaluate("window.__was = document.querySelector('#tree .ev')")
    pg.mouse.move(b['x'] + b['width'] / 2, b['y'] + b['height'] / 2); pg.mouse.down(); pg.wait_for_timeout(1500); pg.mouse.up(); settle(pg, 1000)
    expect('the other event is chosen', pg.get_attribute('#tree .ev.cur', 'data-ev'), want)
    expect('  the tree was drawn once the button was up', pg.evaluate("window.__was.isConnected"), False)
    pick_event(pg, name, first)
    expect('  the code typed before the click is kept', pg.input_value('#code').strip(), 'x = 1')

SCENARIOS = {'hand': sc_hand, 'calculator': sc_calculator, 'threads': sc_threads, 'refuse': sc_refuse, 'saveopen': sc_saveopen, 'views': sc_views, 'gadgets': sc_gadgets, 'libraries': sc_libraries, 'graph': sc_graph, 'trace': sc_trace, 'languages': sc_languages, 'ui_de': sc_ui_de, 'plugins': sc_plugins, 'assist': sc_assist, 'source': sc_source, 'bound': sc_bound, 'overview': sc_overview, 'labgraph': sc_labgraph, 'catch': sc_catch, 'labdrag': sc_labdrag, 'undo': sc_undo, 'studioundo': sc_studioundo, 'loading': sc_loading, 'studiolibs': sc_studiolibs, 'studioassist': sc_studioassist, 'studioproject': sc_studioproject, 'studioexamples': sc_studioexamples, 'studiowork': sc_studiowork, 'studioplugins': sc_studioplugins, 'calsize': sc_calsize, 'newkinds': sc_newkinds, 'resize': sc_resize, 'libmulti': sc_libmulti, 'msgicon': sc_msgicon, 'mover': sc_mover, 'platformer': sc_platformer, 'cratecrasher': sc_cratecrasher, 'components': sc_components, 'studio': sc_studio, 'tls': sc_tls, 'project': sc_project, 'pviews': sc_pviews, 'pterminals': sc_pterminals, 'pcage': sc_pcage, 'studiocage': sc_studiocage, 'treeclick': sc_treeclick, 'newcomer': sc_newcomer, 'ptrans': sc_ptrans}
BROWSER = os.environ.get('DZTEST_BROWSER', 'chromium')
def main():
    global BROWSER                               # (v0.77) --browser chromium|firefox|webkit, or DZTEST_BROWSER
    args = sys.argv[1:]
    if '--browser' in args: i = args.index('--browser'); BROWSER = args[i + 1]; del args[i:i + 2]
    names = args or list(SCENARIOS)
    srv = subprocess.Popen(['node', str(SITE / 'serve.mjs'), str(SITE), '--port', str(PORT)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(1.2); failed = []
    try:
        with sync_playwright() as p:
            b = getattr(p, BROWSER).launch(); log('browser', BROWSER, b.version)
            for n in names:
                pg = b.new_page(viewport={'width': 1280, 'height': 900}, accept_downloads=True)
                pg.on('pageerror', lambda e: log('PAGEERROR', e))
                log('RUN', n, '--', SCENARIOS[n].__doc__.split('\n')[0])
                try: SCENARIOS[n](pg); log('PASS', n)
                except Exception as e:
                    log('FAIL', n, '::', ' | '.join(str(e).splitlines()[:14])[:1500]); failed.append(n)
                    try: log('  status:', status(pg)); log('  output:', pg.inner_text('#out')[:600]); pg.screenshot(path=str(SHOTS / (n + '_fail.png')))
                    except Exception: pass
                pg.close()
            b.close()
    finally: srv.terminate()
    log('summary:', len(names) - len(failed), 'passed,', len(failed), 'failed, of', len(names), failed or '')
    return 1 if failed else 0
sys.exit(main())
