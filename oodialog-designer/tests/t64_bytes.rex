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

/* t64_bytes.rex -- (v0.105) bytes that are changed (OodBytes.cls): against a string that is
   changed the same way, 1200 times; found, replaced, saved; values against Python's struct;
   the hex view's typing, moving and selecting without a dialog (OodHexView.cls); the desk's
   tabs of bytes.   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
numeric digits 40
.local~t.n = 0; .local~t.bad = 0
d = "t64-"time("S")"-"random(1000, 9999)
call SysMkDir d
call random , , 64
/* ---- edits against a string ---- */
s = ""; do 20000; s ||= random(0, 3)~d2c; end
call put d"/r.bin", s
b = .OodBytes~ofFile(d"/r.bin"); hist = .array~of(s); wrong = ""
do i = 1 to 1200
  at = random(1, s~length + 1); n = random(0, 40); if i // 9 = 0 then n = random(0, 900)
  w = ""; do random(0, 60); w ||= random(0, 3)~d2c; end
  if random(0, 2) = 0 then n = w~length
  n = min(n, s~length - at + 1); if n = 0 & w == "" then iterate
  s = s~left(at - 1) || w || s~substr(at + n); b~edit(at, n, w); hist~append(s)
  if s~length \= b~length then wrong = wrong "length" i
  if i // 25 = 0 then if b~text \== s then wrong = wrong "text" i
  if random(0, 9) = 0 then do
    k = min(random(1, 5), hist~items - 1)
    do k; b~undo; end
    if b~text \== hist[hist~items - k] then wrong = wrong "undo" i
    if random(0, 1) then do; do k; b~redo; end; if b~text \== s then wrong = wrong "redo" i; end
    else do; do k; hist~delete(hist~items); end; s = hist[hist~items]; end
  end
  if i // 400 = 0 then if b~save \== "" | b~isChanged | oodReadFile(d"/r.bin") \== s then wrong = wrong "save" i
  if i // 20 = 0 then do
    w = ""; do random(1, 7); w ||= random(0, 3)~d2c; end
    h = w~c2x; if w~length > 2 then h = h~overlay("??", 3)
    p = .OodBytePattern~hex(h); at = random(1, s~length)
    f = b~find(p, at); g = b~find(p, at, .true); x = 0; y = 0
    do q = at to s~length - w~length + 1; if fits(s, q, w) then do; x = q; leave; end; end
    do q = min(at - 1, s~length - w~length + 1) to 1 by -1; if fits(s, q, w) then do; y = q; leave; end; end
    if f == .nil then f = .array~of(0)
    if g == .nil then g = .array~of(0)
    if f[1] \= x | g[1] \= y then wrong = wrong "find" i
  end
end
call ok "1200 edits, undone, redone, saved, found", wrong, ""
call ok "no file is left beside it", dirOf(d), "r.bin"
p = .OodBytePattern~hex("0102")
n = b~replaceAll(p, "AABBCC"x)
call ok "all replaced", (b~text == s~changeStr("0102"x, "AABBCC"x)) (n = s~countStr("0102"x)), "1 1"
b~undo
call ok "and back as one step", b~text == s, 1
/* ---- typing is one step; saved and not ---- */
call put d"/a.bin", "0123456789"
b = .OodBytes~ofFile(d"/a.bin")
b~edit(3, 1, "x", .true); b~edit(4, 1, "y", .true); b~edit(5, 0, "z", .true); b~edit(4, 2, "", .true)
call ok "typed", b~text b~isChanged, "01x456789 1"
b~undo
call ok "typed bytes are one step", b~text b~isChanged, "0123456789 0"
b~redo; call ok "saved", b~save || b~isChanged oodReadFile(d"/a.bin"), "0 01x456789"
b~undo; call ok "undone past the save", b~text b~isChanged, "0123456789 1"
call ok "saved again, one byte more", b~save || oodReadFile(d"/a.bin"), "0123456789"
b~edit(1, 2, "AB"); b~edit(10, 1, "J"); call ok "written over in place", b~save || oodReadFile(d"/a.bin"), "AB2345678J"
b~undo; b~undo; call ok "undone after that", b~text, "0123456789"
call put d"/a.bin", "short"
call ok "a file that became shorter is not written", (b~save \== "") oodReadFile(d"/a.bin"), "1 short"
call ok "somebody else has written it", b~changedOutside, 1
call ok "saved as another", b~saveAs(d"/b.bin") || oodReadFile(d"/b.bin") b~changedOutside b~isChanged, "0123456789 0 0"
b~edit(4, 2, ""); b~edit(1, 1, "N")
call ok "what is new", new(b, 1, 8), "1,1"
/* ---- patterns ---- */
call ok "typed hex", oodHexTyped("0x4D, 0x5a '00'x"), "4D5A00"
call ok "no patterns", (.OodBytePattern~hex("4D5") == .nil) (.OodBytePattern~hex("????") == .nil) (.OodBytePattern~hex("XY") == .nil), "1 1 1"
e = .OodCharSet~of(2)
b = .OodBytes~new("00"x || e~bytesOf("Paisley") || "00"x || e~bytesOf("PAISLEY"))
p = .OodBytePattern~text(e~bytesOf("paisley"), e)
call ok "EBCDIC, whatever the case", b~findAll(p)~makeString("L", " "), "2 10"
call ok "EBCDIC 1047", e~bytesOf("[a]^")~c2x e~shown("C8859393 96"x), "AD81BD5F Hello"
call ok "EBCDIC 037", .OodCharSet~of(3)~bytesOf("[a]^")~c2x, "BA81BBB0"
call ok "ISO 8859-1", .OodCharSet~of(1)~bytesOf("C3A9"x)~c2x .OodCharSet~of(1)~shown("E900"x)~c2x (.OodCharSet~of(1)~bytesOf("E282AC"x) == .nil), "E9 C3A92E 1"
/* ---- values: Python's struct is the truth ---- */
wrong = ""; n = 0
do l over .resources~VALUES
  parse var l k "|" h "|" v
  n += 1; x = h~x2c; r = .OodByteValues~read(k, x)
  if v == "nan" then good = r~pos("NaN") > 0
  else if v~pos("inf") > 0 then good = r~pos("infinity") > 0
  else if k~left(1) == "F" then good = .OodByteValues~write(k, v) == x & .OodByteValues~write(k, r) == x
  else good = r == v & .OodByteValues~write(k, v) == x~left(k~word(2))
  if \good then wrong = wrong l
end
call ok n "values", wrong, ""
call ok "packed decimal", .OodByteValues~read("P 0 B", "12345D99"x) .OodByteValues~write("P 0 B", 7, "12345D"x)~c2x (.OodByteValues~write("P 0 B", 123456, "12345D"x) == .nil) "[" || (.OodByteValues~read("P 0 B", "1A"x)) || "]", "-12345 00007C 1 [1]"
call ok "S/370's floating point", .OodByteValues~read("H 4 B", "C276A000"x) .OodByteValues~write("H 4 B", -118.625)~c2x .OodByteValues~write("H 8 B", 0.1)~c2x, "-118.625 C276A000 401999999999999A"
call ok "a time", .OodByteValues~read("T 4 B", "00000000"x) "/" .OodByteValues~read("T 4 L", "FFFFFFFF"x), "1970-01-01 00:00:00 / 2106-02-07 06:28:15"
call ok "too few bytes, what does not go in", "[" || (.OodByteValues~read("U 4 L", "0102"x)) || "]" (.OodByteValues~write("U 1 B", 256) == .nil) (.OodByteValues~write("I 1 B", -129) == .nil) (.OodByteValues~write("F 4 L", "1E39") == .nil), "[] 1 1 1"
/* ---- the view ---- */
v = .OodHexView~new(.Ear~new); doc = .OodHexDoc~new(.OodBytes~new(xrange("00"x, "FF"x))); v~show(doc)
v~typed("4"); call ok "one digit", doc~bytes~read(1, 2)~c2x doc~caret doc~low, "4001 1 1"
v~typed("d5A"); call ok "three more", doc~bytes~read(1, 3)~c2x doc~caret doc~low, "4D5A02 3 0"
v~run("undo"); call ok "typed as one step", doc~bytes~read(1, 3)~c2x doc~caret, "000102 3"
v~moveTo(1); v~run("tabKey"); v~typed("Hi"); call ok "characters", doc~bytes~read(1, 3) v~side, "Hi" || "02"x "TEXT"
v~run("tabKey"); v~run("down"); v~run("selectRight"); v~run("selectRight"); call ok "selected", v~start v~selected v~copyText, "19 2 12 13"
v~run("delete"); call ok "nothing is taken out while writing over", doc~bytes~length, 256
v~run("toggleOverwrite"); v~run("delete"); call ok "taken out", doc~bytes~length doc~bytes~read(18, 2)~c2x, "254 1114"
v~typed("F"); call ok "a digit put in is a byte", doc~bytes~length doc~bytes~read(19, 2)~c2x, "255 F014"
v~typed("0"); v~typed("01 02 03"); call ok "pasted", doc~bytes~length doc~bytes~read(19, 5)~c2x, "258 F001020314"
v~typed("hello"); call ok "no hex digits are said", doc~bytes~length (.OodUi~text("hex.notHex", "hello") == v~said), "258 1"
v~run("docEnd"); call ok "behind the last", doc~caret, 259
v~run("wordLeft"); v~run("wordLeft"); call ok "a word is four bytes", doc~caret, 253
v~run("toggleBookmark"); v~moveTo(5); v~run("toggleBookmark"); v~run("nextBookmark"); call ok "bookmarks", doc~marks~makeString("L", " ") doc~caret, "5 253 253"
v~moveTo(5); v~run("toggleBookmark"); call ok "one less", doc~marks~makeString("L", " "), "253"
doc~bytes~edit(10, 2, "abcde"); call ok "a bookmark moves with its byte", doc~marks[1], 256
doc~bytes~undo; call ok "  and back", doc~marks[1], 253
v~select(1, 5); v~fill("AB01"x); call ok "filled", doc~bytes~read(1, 6)~c2x v~selected, "AB01AB01AB" || doc~bytes~read(6, 1)~c2x 5
v~moveTo(3); v~insert(3, "EE"x); call ok "put in", doc~bytes~read(1, 7)~c2x doc~bytes~length, "AB01EEEEEEAB01" 261
call ok "offsets", oodOffsetTyped("x10", 5, 300) oodOffsetTyped("10x", 5, 300) oodOffsetTyped("0x10", 5, 300) oodOffsetTyped("16", 5, 300) oodOffsetTyped("+2", 5, 300) oodOffsetTyped("-x4", 5, 300) oodOffsetTyped("end", 5, 300) (oodOffsetTyped("-5", 5, 300) == .nil) (oodOffsetTyped("zz", 5, 300) == .nil), "17 17 17 17 7 1 301 1 1"
v~pattern = .OodBytePattern~hex("EEAB"); v~moveTo(100); v~run("findNext"); call ok "found, round the end", v~start v~selected, "5 2"
call ok "the rest is the host's", v~run("sortLines"), 0
/* ---- the desk ---- */
ed = .OodEditor~new(.nil, .StandInProxy~new)
k = .OodEditDesk~new(ed, d"/kept")
call put d"/t.txt", "one" || "0d0a"x || "two" || "0d0a"x
call put d"/z.bin", "00010203"x
k~open(.OodFilePlace~new(d"/t.txt")); z = k~open(.OodFilePlace~new(d"/z.bin"))
call ok "a file that is no text is open as bytes", z~isBytes k~texts~items k~at, "1 2 2"
z~doc~bytes~edit(2, 1, "FF"x)
call ok "changed", z~title k~unsaved~items, "*z.bin 1"
call ok "saved", k~save(2) || oodReadFile(d"/z.bin")~c2x z~title, "00FF0203 z.bin"
k~show(1); ed~moveTo(6)
call ok "a text as bytes", k~turn(1) || k~current~isBytes k~texts~items (k~texts[2] == z), "1 2 1"
call ok "its place and caret", k~at k~current~doc~caret, "1 7"
call ok "and as a text again", k~turn(1) || k~current~isBytes ed~text~c2x ed~sel~caret k~at, "0 6F6E650A74776F0A 6 1"
call ok "bytes with zeros are no text", (k~turn(2) == .OodUi~text("hex.noText")) k~texts[2]~isBytes, "1 1"
call put d"/z0.bin", "00"x; k~open(.OodFilePlace~new(d"/z0.bin"))
call ok "why not", k~turn(3) == .OodUi~text("hex.noText"), 1
z~doc~caret = 3; z~doc~marks~append(2); text = k~sessionText
k2 = .OodEditDesk~new(.OodEditor~new(.nil, .StandInProxy~new), d"/kept"); k2~restore(text)
call ok "the session has them", k2~texts~items k2~texts[2]~isBytes k2~texts[2]~doc~caret k2~texts[2]~doc~marks[1] k2~at, "3 1 3 2 3"
r = 0; do x over k2~rows("VALUES", ""); if x[2] == "0" then r += 1; end
call ok "the values of a zero byte alone", r, 2
call ok "nothing is found in bytes", k~searchPlaces[2]~text, ""
do t over k~texts; k~close(1); end
do t over k2~texts; k2~close(1); end
call SysFileTree d"/*", "f.", "FOS"; do i = 1 to f.0; call SysFileDelete f.i; end
call SysRmDir d"/kept"; call SysRmDir d
say "t64_bytes:" .t.n - .t.bad "of" .t.n "checks passed"
if .t.bad > 0 then exit 1
exit 0
fits: procedure                           -- (the second byte of more than two: any)
  use arg s, q, w
  t = s~substr(q, w~length)
  if w~length > 2 then do; t = t~overlay("0", 2); w = w~overlay("0", 2); end
  return t == w
::routine new
  use strict arg b, at, n
  out = ""; do m over b~newIn(at, n); out = out m[1]","m[2]; end
  return out~strip
::routine dirOf
  use strict arg d
  call SysFileTree d"/*", "f.", "FO"
  out = ""; do i = 1 to f.0; out = out filespec("name", f.i); end
  return out~strip
::routine put
  use strict arg name, text
  s = .stream~new(name); s~open("WRITE REPLACE"); s~charout(text); s~close
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got~string == want~string then return
  .local~t.bad = .t.bad + 1
  say "NOT OK" what; say "  got " got; say "  want" want
::class Ear
::method hexNote
::class StandInProxy
::attribute text
::method init; expose text; text = ""
::method setText; expose text; use strict arg text
::method getText; expose text; return text
::method selectAll
::method caretToEnd
::method focus
::requires "OodEditDesk.cls"
::requires "OodHexView.cls"
::requires "OodFindFiles.cls"
::resource VALUES
U 8 L|9a9999999999b93f|4591870180066957722
U 4 L|9a9999999999b93f|2576980378
F 8 L|9a9999999999b93f|0.1
U 8 L|000000000000f03f|4607182418800017408
U 4 L|000000000000f03f|0
F 8 L|000000000000f03f|1.0
U 8 L|000000000000f0bf|13830554455654793216
U 4 L|000000000000f0bf|0
F 8 L|000000000000f0bf|-1.0
U 8 L|a0c8eb85f3cce17f|9214871658872686752
U 4 L|a0c8eb85f3cce17f|2246822048
F 8 L|a0c8eb85f3cce17f|1e+308
U 8 L|0100000000000000|1
U 4 L|0100000000000000|1
F 8 L|0100000000000000|5e-324
U 8 L|0000000000001000|4503599627370496
U 4 L|0000000000001000|0
F 8 L|0000000000001000|2.2250738585072014e-308
U 8 L|0000000000000000|0
U 4 L|0000000000000000|0
F 8 L|0000000000000000|0.0
U 8 L|555555555555d53f|4599676419421066581
U 4 L|555555555555d53f|1431655765
F 8 L|555555555555d53f|0.3333333333333333
U 8 L|00008054346f9d41|4728057454355546112
U 4 L|00008054346f9d41|1417674752
F 8 L|00008054346f9d41|123456789.125
U 8 L|92d54d06cff08044|4936209963552724370
U 4 L|92d54d06cff08044|105764242
F 8 L|92d54d06cff08044|1e+22
U 8 L|0000000000000080|9223372036854775808
U 4 L|0000000000000080|0
F 8 L|0000000000000080|-0.0
U 8 L|0000000000fcef40|4679235614791434240
U 4 L|0000000000fcef40|0
F 8 L|0000000000fcef40|65504.0
U 8 L|b96a37ad01d69636|3933566627244108473
U 4 L|b96a37ad01d69636|2906090169
F 8 L|b96a37ad01d69636|1e-45
U 8 L|addf8cc733f9ef47|5183635696913276845
F 8 B|ff1a1a5b81cc559c|-1.7900508808085561e+304
I 8 L|2e82d215bbe8be92|-7872599208374402514
U 8 B|2c30677ed187ac80|3184158730929810560
I 2 L|4a4b2b984f035a50|19274
F 4 B|4c4b2b00|53259264.0
F 4 B|32bad35a|2.1749361422962465e-08
I 8 B|88d2a69b60a421f8|-8587618353170603528
U 8 B|edcc70f7e2c1a854|17135194892201470036
F 4 L|11a490ab|-1.0277352970392006e-12
I 4 B|60533919506a6612|1616066841
I 8 L|ee642f6d7c570a8f|-8139597184599366418
F 8 B|08835cc789e7ac0a|1.1728257524636236e-267
I 2 L|146796cf3acb26b6|26388
I 8 B|aee9b628be893912|-5842938755424896750
I 8 B|e18b0eb4f5d8cbb0|-2194644223031456848
U 8 L|d3255ee188a43b78|8663699215980832211
I 4 B|f9c1ac0bd3c9d5eb|-104748021
F 8 B|29c5537707c45961|1.8161080122855718e-107
U 4 L|57ed14dc01bbbd4b|3692358999
F 4 L|52879e9c|-1.0490542423602963e-21
I 8 B|a059c929dc8f9508|-6892256573082594040
F 4 L|36e3394b|12182326.0
I 4 B|5732486f711733dc|1462913135
F 8 L|091fd2ff0caad29e|-3.3188919291965996e-160
F 8 L|afb2c31798cbf255|1.0776742615226835e+106
F 4 B|71fc2612|2.4971598930790722e+30
I 2 L|9910a2900472888a|4249
F 8 B|e29046dab88ede81|-5.9988219660429e+166
I 1 B|d4aec083ddfa3bfb|-44
I 8 L|0b7ea219fbfbb988|-8594561357974438389
I 8 B|35c18a07ff1ec78a|3873528921464948618
I 8 L|7c0eda6c33861070|8075101687302983292
I 8 L|c71250e399ccfaaf|-5766071411578760505
F 4 B|a5c680a0|-3.443468451461325e-16
I 8 B|77645daef4415ecb|8603104194188107467
U 4 L|1e00ce67d02722ef|1741553694
I 1 B|34288964c127d576|52
I 2 L|9f9a9ce7e8738d3e|-25953
U 8 L|e5bcb4033b588530|3496297696211549413
U 8 L|5732486f711733dc|15867051688122135127
U 8 L|9dd528b627a46eb0|12713279288580298141
I 8 L|f390ff9f9ab9a816|1632758938682233075
F 8 L|aee1a1812dfb1768|2.7353158171634887e+193
U 8 B|5201f5d28aba6a9c|5909274470706211484
I 2 L|7787bfbac3c024bf|-30857
F 4 B|b193c529|-4.300677591828617e-09
I 1 B|5cb92b6623cd2273|92
I 4 B|fd3f78bc07b04936|-46171972
I 8 B|c2244c1b17d8372b|-4457354051942074581
F 8 L|378508af3235d700|1.32196043208475e-304
U 4 L|cb127c48daf51e11|1216090827
I 8 B|869bacb41d714f0e|-8747207961649000690
U 8 B|aeb6d2b115656cc7|12589481466370813127
I 1 B|c7bf246f0b2de92b|-57
I 8 B|b38c61b2bc6d839d|-5508920823887592547
I 8 L|edcfae7ff1dd79a4|-6594996150008360979
F 8 B|1ae39fa1c8f18dad|3.783297026645638e-179
I 8 B|f3435b61282c9ba9|-917789426209481815
U 8 B|8ec93412ceb24ef8|10288812079086456568
I 8 B|4691401798290997|5084915924359252375
F 8 L|e695e33e246d787d|2.496054407158521e+296
I 1 B|bb01a0c82127d324|-69
F 4 L|6f88f868|9.389309146709078e+24
F 4 L|d6524e1f|4.369071706511912e-20
F 8 L|aee9b628be893912|7.064981966964916e-221
F 4 B|1eab0414|1.8107015920528454e-20
I 1 B|d6b812c4f12f0c24|-42
U 4 L|de29f93ca9167aaa|1022962142
F 8 B|b33f266a0d49d45e|-7.572159088857566e-62
F 8 L|a6d96e128c96a547|1.4347736719010683e+37
F 8 L|3df3f60200fa6b79|7.748905893666959e+276
F 8 L|bb5e2d406b816e53|7.954033675689183e+93
I 4 B|b214cda14d64d948|-1307259487
F 8 L|90567a057545c98e|-1.940444844550754e-237
U 8 L|8f69d95f078ffb21|2448708084241623439
I 8 L|a500919ecd066f76|8534047299088744613
I 8 B|ae33f1ada8241cc5|-5894101759145272123
U 4 L|9898d37f3c1228de|2144573592
I 4 B|75085a455934a623|1963481669
F 8 B|6784da05ee1c00f3|4.645235768045981e+190
U 8 B|230c24a1b44862e0|2525433767980983008
U 8 B|9b69fa953899998a|11198757467240110474
F 8 L|3d3b2dda5d95562b|6.453153457054815e-100
F 4 B|9ba68744|-2.7549809698123697e-22
F 4 B|d1efdfb2|-128781271040.0
I 8 B|86aee362fb0801db|-8741799812421647909
U 8 B|f1bb9abae45d8213|17418686111271453203
I 1 B|920a0eb06eea9005|-110
F 4 L|8bb4ddb0|-1.6131179725320521e-09
F 4 B|51e3d859|122323410944.0
F 4 B|bfc34f32|-1.5258543491363525
I 1 B|2100374285fc1374|33
F 8 L|5aa7c723efd194b3|-3.239088045058201e-60
F 8 B|9ef916c5a23f4b1c|-1.784534084298495e-159
U 8 B|13be089bd30cd96e|1422583997649443182
I 8 L|6624b756fb613956|6213104893053838438
I 1 B|e571ab1a00eb3676|-27
I 8 L|2f0ee44bdec90f77|8579297771757243951
I 1 B|f6a4ce51f9d376d9|-10
F 8 B|beaa78bc9736a052|-7.889159818102055e-07
I 2 L|d5eff780ec9c875f|-4139
F 4 L|77415716|1.7388218751706107e-25
U 8 B|5732486f711733dc|6283164073611178972
I 1 B|9fd945756a839fe3|-97
I 8 L|1d11654d6004146b|7715796873254342941
U 8 L|1af024ef1ded3b03|233040518561722394
U 4 L|45bb3a09fe563137|154843973
I 2 L|613a65d4d056a168|14945
I 8 B|13f177c13f8bff3e|1437061427986431806
F 8 B|7572f5f59e5a5251|5.693934724782641e+257
F 8 B|1eab0414d65776a0|6.004992357112388e-161
I 8 L|9ef916c5a23f4b1c|2038793224639150494
F 4 L|3af2ff7a|6.644743186419453e+35
U 8 L|d6d3b9786a8cd1fa|18073381168534377430
F 8 B|3631bfec4b26fbe7|1.214483709786294e-47
U 8 B|c13bbd01c8dbfafc|13923930488308497148
F 8 L|c572111edf0ca069|6.142847373791477e+200
F 8 B|4636bf9697bc5169|1.8023132676138275e+30
I 4 B|9799da98e7114cf6|-1751524712
F 8 L|76c1ec7359074cb3|-1.362680331314983e-61
I 1 B|005098fc8b25c499|0
U 4 L|e408eb39d64b6e2a|971704548
U 8 L|a3fe5929d25c5ab8|13284032108589350563
U 8 L|a88522251402116f|8003180298359702952
F 8 L|dc9ebf5f3958bf3f|0.12243994319544121
U 8 L|5d43837100868dbb|13514605393271276381
I 2 L|0a0e77476f292d99|3594
F 4 L|27a9b084|-4.1532743043090204e-36
I 2 L|af99981520904bed|-26193
F 4 L|c8c15ff2|-4.4319631581850975e+30
F 4 L|85b8cc4f|6869289472.0
F 8 B|99b094613ab73109|-6.096729755587708e-185
I 8 B|2119157cbfd24023|2384961103207743523
I 8 B|c006896496db57c5|-4609846103446431803
F 4 L|2b091f56|43715431235584.0
U 4 L|aff54e49ec2ffda5|1229911471
I 1 B|a2276d21208236fb|-94
F 4 L|88755717|6.9618592050609995e-25
I 1 B|183d4778a6b3085d|24
U 4 L|851662c1400b27b3|3244430981
F 8 L|75329f2442419024|1.4312866913282746e-132
I 1 B|afb2c31798cbf255|-81
F 8 B|e6f975c281a5e3f0|-1.1077855529383275e+188
U 8 L|5ad41081c41859b7|13211618214126081114
F 8 L|6ff7fc143d6bbb78|3.7082253659107925e+273
I 2 L|69d633d72792ad00|-10647
F 4 B|dc19a374|-1.7298156019305677e+17
I 8 L|803516da125338b8|-5172292831601609344
U 8 B|8444ff5f8a04b84d|9531023497225353293
U 4 L|3d90f2efd5a61e98|4025651261
F 4 B|edb74519|-7.089911342252704e+27
U 8 B|9dc4037ab12e024a|11368215184883450442
I 8 B|ce3fd98443fdb090|-3584907616264015728
I 8 B|26360df6e7f4deda|2753403576288337626
I 2 L|fd3f78bc07b04936|16381
U 4 L|b1fc7e331b41a04d|863960241
F 8 B|a899bd0600de1e46|-4.1806395706712867e-113
F 4 B|2dcbda1a|2.3175284608045743e-11
I 2 L|9b4e72e6df68beeb|20123
U 8 B|49f5816e4c776817|5329308044792129559
I 4 B|3bbe5e67f753e0e6|1002331751
U 8 B|ff935bc81ecd5156|18416164216316449110
U 8 L|f37e38490cfcf5e1|16282197157526142707
I 1 B|3a405299bc0d4775|58
I 8 B|d569f47287ed39e4|-3068652898332362268
F 8 L|01ac171e81a5f8fa|-2.2906102723390636e+284
F 8 L|c862897e1709fb00|6.159976151948838e-304
I 1 B|11ce084b62e63b0a|17
F 4 L|279744d4|-3377398022144.0
I 8 L|50969ab693f3c804|344793187243169360
U 4 L|9dd528b627a46eb0|3056129437
U 8 B|c1dd14ef241aba3e|13969344636508617278
I 1 B|9520b7944df9f6aa|-107
I 2 L|beaa78bc9736a052|-21826
F 4 B|1ba781d5|2.7711734442972983e-22
F 8 B|c8bcf9a0d2c108ca|-2.524088086229468e+42
I 2 L|888a71ba5a736708|-30072
F 4 B|f6c39418|-1.9834015342022113e+33
I 8 B|97afffac877a0076|-7516508136585691018
I 8 B|4c13700df13fe28a|5481848376624407178
U 8 L|a5c680a0b5b3e8ef|17287264762324895397
I 2 L|ebc23548c064fa9a|-15637
F 4 B|7ef81cf0|1.648993975225015e+38
F 4 B|f73a3943|-3.777064927038182e+33
F 8 L|9a668ad1263a5a4e|2.8283307810991783e+69
I 2 L|9e1d9d1f79d24bed|7582
U 8 L|f2ed5cdbe4810973|8289299409084935666
U 8 L|dbb6c10f921d4ee4|16451119001997784795
I 2 L|c1969e66396f6359|-26943
I 8 B|f6fcf77c62c157b0|-649372132643350608
U 8 L|8533d530fc93de33|3737587452124410757
I 8 B|469aa3e6e344031d|5087558941119087389
I 8 B|3dcc8baaacbe53b8|4453087696721433528
U 4 L|9c6935745f4cce0a|1949657500
I 8 L|6017e5ccc579f032|3670567586760038240
F 4 L|d55d3b09|2.255342583409004e-33
F 8 L|4b20425626326df1|-2.376448556478448e+238
F 8 L|a4d609be74180666|2.93394404242714e+183
F 8 L|c1d44584d84b8917|2.707256183194269e-195
I 8 L|69caf0ab2b3a1046|5048599141525015145
::END
