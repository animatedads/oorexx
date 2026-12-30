"""Mirror a directory of an SVN repository that is served over HTTPS (no svn client needed).
usage: svnget.py URL DEST [--skip REGEX]      Scratch tool.  Claude (Fable 5.2), 30 Dec 2026."""
import sys, os, re, subprocess, html, urllib.parse, concurrent.futures as cf
base, dest = sys.argv[1].rstrip('/') + '/', sys.argv[2]
skip = re.compile(sys.argv[4]) if len(sys.argv) > 4 else None
def get(url, out=None):
    cmd = ['curl', '-sS', '-f', '-m', '120', '--retry', '2', url] + (['-o', out] if out else [])
    r = subprocess.run(cmd, capture_output=True)
    if r.returncode: raise RuntimeError(url + ' ' + r.stderr.decode()[:100])
    return r.stdout
files = []
def walk(rel):
    page = get(base + rel).decode('utf-8', 'replace')
    for h in re.findall(r'<a href="([^"]+)"', page):
        if h.startswith('..') or h.startswith('http'): continue
        name = rel + h
        if skip and skip.search(name): continue
        if h.endswith('/'): walk(name)
        else: files.append(name)
walk('')
def one(f):
    out = os.path.join(dest, urllib.parse.unquote(html.unescape(f)))
    os.makedirs(os.path.dirname(out), exist_ok=True)
    if not os.path.exists(out): get(base + f, out)
    return f
with cf.ThreadPoolExecutor(8) as ex: n = len(list(ex.map(one, files)))
print(n, 'files into', dest)
