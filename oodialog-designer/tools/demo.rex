/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Tom Dyer. All rights reserved.                          */
/*                                                                            */
/* This program and the accompanying materials are made available under       */
/* the terms of the Common Public License v1.0 which accompanies this         */
/* distribution. A copy is also available at the following address:           */
/* https://www.oorexx.org/license.html                                        */
/*                                                                            */
/* Redistribution and use in source and binary forms, with or                 */
/* without modification, are permitted provided that the following            */
/* conditions are met:                                                        */
/*                                                                            */
/* Redistributions of source code must retain the above copyright             */
/* notice, this list of conditions and the following disclaimer.              */
/* Redistributions in binary form must reproduce the above copyright          */
/* notice, this list of conditions and the following disclaimer in            */
/* the documentation and/or other materials provided with the distribution.   */
/*                                                                            */
/* Neither the name of Tom Dyer nor the names of the contributors             */
/* may be used to endorse or promote products derived from this               */
/* software without specific prior written permission.                        */
/*                                                                            */
/* THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS        */
/* "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT          */
/* LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS          */
/* FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT   */
/* OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,      */
/* SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED   */
/* TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA,        */
/* OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY     */
/* OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING    */
/* NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS         */
/* SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.               */
/*                                                                            */
/*----------------------------------------------------------------------------*/

/* demo.rex -- the ooDialog demo bundle (v0.66): the designer's built site
   (the page, the studio, the landing page and oodserve.mjs), ooDialog/WASM's
   samples page beside it, a start script for a node and a README, packed
   into one .tar.gz.  Run tools/make.sh first.

   On a node (as root; it installs Node.js with dnf when it is missing and
   opens the port in firewalld for that boot only):
     tar xzf ooddemo.tar.gz
     sh ooddemo/start.sh 8080 newyork1.rasenfalcon.com
   It runs as the transient systemd unit "ooddemo" (systemctl stop ooddemo);
   its request log is in the journal (journalctl -u ooddemo).

   usage: rexx tools/demo.rex DESIGNER_ROOT ESTATE_PACKAGES_DIR OODIALOG_WASM_DIR OUT_DIR
   writes OUT_DIR/ooddemo/ and OUT_DIR/ooddemo.tar.gz

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                         */
parse arg root estate wasm out .
if out == "" then do
  .error~lineout("usage: rexx tools/demo.rex DESIGNER_ROOT ESTATE_PACKAGES_DIR OODIALOG_WASM_DIR OUT_DIR")
  return 2
end
return .Demo~new(root, estate, wasm, out)~make

::class Demo
::method init
  expose root wasm out log
  use strict arg root, estate, wasm, out
  root = .File~new(root)~absolutePath; estate = .File~new(estate)~absolutePath
  wasm = .File~new(wasm)~absolutePath; out = .File~new(out)~absolutePath
  core = .context~package~loadPackage(estate"/oorexx_logging_v0.7/src/LoggingCore.cls")
  .context~package~addPackage(core)
  service = .LogService~new("demo")
  service~addTarget(.DemoStream~new)
  service~addRule(.LogRule~new("demo-progress", "demo", self~class~id, "MAKE", -
    .Log~INTERNAL, .Log~INTERNAL, .Log~INFO, .nil, .array~of("progress")))
  log = service~loggerFor(self, "MAKE", .array~new, .Log~INTERNAL)
::method make
  expose root wasm out log
  site = root"/site"
  do f over .array~of("studio.html", "studio-files.json", "studio-files.data", "oodserve.mjs", "designer.html", "rexx.wasm")
    if \SysFileExists(site"/"f) then do; log~log(.Log~ERROR, "the site has no" f": run tools/make.sh first"); return 1; end
  end
  do f over .array~of("oodialog.html", "ooRexx.js", "rexx.wasm", "ooDialog.cls")   -- (a built ooDialog/WASM: its build puts the runtime and ooDialog.cls in site/)
    if \SysFileExists(wasm"/site/"f) then do; log~log(.Log~ERROR, "ooDialog/WASM's site has no" f": build ooDialog/WASM first (" || wasm || ")"); return 1; end
  end
  dir = out"/ooddemo"
  call SysMkDir out
  address system 'rm -rf "'dir'"'
  log~log(.Log~INFO, "the designer's site:" site)
  address system 'cp -r "'site'" "'dir'"'
  if rc \= 0 then do; log~log(.Log~ERROR, "copying the site failed:" rc); return 1; end
  log~log(.Log~INFO, "ooDialog/WASM's samples:" wasm"/site")
  address system 'cp -r "'wasm'/site" "'dir'/samples"'
  if rc \= 0 then do; log~log(.Log~ERROR, "copying the samples failed:" rc); return 1; end
  self~write(dir"/start.sh", self~resourceText("start"))
  self~write(dir"/README.txt", self~resourceText("readme"))
  log~log(.Log~INFO, "packing" out"/ooddemo.tar.gz")
  address system 'cd "'out'" && tar czf ooddemo.tar.gz ooddemo'
  if rc \= 0 then do; log~log(.Log~ERROR, "tar failed:" rc); return 1; end
  log~log(.Log~INFO, "done:" out"/ooddemo.tar.gz," .File~new(out"/ooddemo.tar.gz")~length "bytes")
  return 0
::method resourceText
  use strict arg name
  return .resources[name~upper]~makeString("L", "0a"x) || "0a"x
::method write
  use strict arg path, text
  call SysFileDelete path
  s = .stream~new(path)
  s~open("WRITE REPLACE")
  s~charOut(text)
  s~close
  return

::class DemoStream                         -- the running progress log, on stderr (dialogtests.rex's pattern)
::attribute name get
::attribute scope get
::method init
  expose name scope
  name = "progress"
  scope = .Log~normalizeScope(.Log~INTERNAL)~disclosure
::method accept public
  use strict arg event
  p = event~payload
  if p == .nil then p = ""
  .error~lineout(event~occurredAt event~levelName~left(5) "demo:" p~string)
  return .true

::resource start
#!/bin/sh
# start.sh -- the ooDialog demo as a service on this machine: HTTPS on PORT
# (oodserve.mjs --tls: a self-signed certificate naming NAME, its key in
# memory only), one log line a request in the journal (journalctl -u ooddemo).
# Runs as the transient systemd unit "ooddemo", so it outlives the ssh
# session; stop it with: systemctl stop ooddemo
# Architecture: Tom Dyer.  Written by Claude (Opus 5.5) (tools/demo.rex).
# usage: sh start.sh [PORT] [NAME]
set -eu
cd "$(dirname "$0")"
here=$(pwd)
port=${1:-8080}
name=${2:-$(hostname)}
command -v node >/dev/null 2>&1 || dnf install -y nodejs
echo "node $(node --version)"
if command -v firewall-cmd >/dev/null 2>&1 && firewall-cmd --state >/dev/null 2>&1; then
  firewall-cmd --add-port="$port/tcp"   # runtime only: gone at the next reload or reboot
fi
systemctl stop ooddemo >/dev/null 2>&1 || true
systemctl reset-failed ooddemo >/dev/null 2>&1 || true
systemd-run --unit ooddemo --working-directory="$here" "$(command -v node)" "$here/oodserve.mjs" "$here" \
  --host 0.0.0.0 --port "$port" --tls --name "$name" --log
sleep 2
journalctl -u ooddemo --no-pager -n 8 -o cat
::END
::resource readme
ooDialog demo, on ooRexx/WASM (tools/demo.rex):
  - index.html      a landing page;
  - designer.html   the ooDialog Designer page;
  - studio.html     the ooDialog Designer studio (its users' files stay in
                    their own browsers, never on this server), the designer
                    written in ooDialog itself, run by ooDialog/WASM;
  - samples/        ooDialog's upstream samples (ooDialog for ooRexx/WASM).

Architecture: Tom Dyer.  Code: Claude (Fable 5.2, Opus 5.5) and ChatGPT.
Runtime: ooRexx/WASM, Josep Maria Blasco.  Licences: see each part (CPL 1.0;
oodserve.mjs and serve.mjs Apache 2.0; the KDE icons LGPL 3 or later).

ooRexx/WASM needs a cross-origin isolated page, which a browser gives only on
https:// (or http://localhost): oodserve.mjs --tls makes a self-signed
certificate at start, its key in memory only.  A visitor accepts the warning
once.  The certificate is good for 7 days: restart before then.  Needs
Node.js 18 or later.

On a node, as root:
  sh ooddemo/start.sh 8080 newyork1.rasenfalcon.com
then https://newyork1.rasenfalcon.com:8080/
  stop:     systemctl stop ooddemo
  visitors: journalctl -u ooddemo
By hand, anywhere:
  node oodserve.mjs . --host 0.0.0.0 --port 8080 --tls --name HOSTNAME --log
::END
