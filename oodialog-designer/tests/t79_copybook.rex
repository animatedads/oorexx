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

/* t79_copybook.rex -- (v0.111) a record's fields as a COBOL copybook describes them (OodCopybook.cls):
   records that programs compiled with GnuCOBOL 4.0 wrote, each field read, and written back byte
   for byte; the same in EBCDIC, there and back; how a copybook may be written.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
numeric digits 30
.local~t.n = 0; .local~t.bad = 0
iso = .OodCharSet~of(1); e = .OodCharSet~of(2)
c = .nil; fields = 0; wrong = ""; recs = 0
do l over .resources~RECORDS
  select case l~left(2)
    when "==" then do; parse var l . little . hex; rec = hex~x2c; text = ""; c = .nil; recs += 1; end
    when "c " then text ||= l~substr(3) || "0a"x
    otherwise do
      if c == .nil then do
        c = .OodCopybook~new(text); r = c~records[1]; at = .directory~new; do f over r~fields; at[f~name] = f; end
        if r~length \= rec~length | c~problems~items > 0 then wrong = wrong recs "length" r~length rec~length
      end
      parse var l . name v
      f = at[name]; b = rec~substr(f~at + 1, f~length); g = f~read(b, iso, little); fields += 1
      if g \== v & \(g~dataType("N") & v~dataType("N") & g = v) then wrong = wrong recs name "read"
      if f~write(v, b, iso, little) \== b then wrong = wrong recs name "written"
      b = f~write(v, "40"x~copies(f~length), e, little); g = f~read(b, e, little)
      if g \== v & \(g~dataType("N") & v~dataType("N") & g = v) then wrong = wrong recs name "EBCDIC"
    end
  end
end
call ok "GnuCOBOL's" fields "fields in" recs "records", wrong, ""
/* how it may be written */
c = .OodCopybook~new(.resources~CUSTOMER~makeString); r = c~records[1]; out = ""
do f over r~fields; out = out f~name":"f~at":"f~length; end
call ok "a customer's record", c~records~items r~length c~problems~items out, "1 80 0  CUST-REC:0:80 CUST-ID:0:6 CUST-NAME:6:20 BALANCE:26:5 KIND:31:1 ORDERS(1):32:11 ORD-NO(1):32:4 ORD-AMT(1):36:7 ORDERS(2):43:11 ORD-NO(2):43:4 ORD-AMT(2):47:7 D1:54:8 D2:54:8 YY:54:4 MM:58:2 DD:60:2 EDIT:62:10 R:72:8"
call ok "the field at a byte", r~fields[r~fieldAt(7)]~name r~fields[r~fieldAt(44)]~name r~fieldAt(99), "CUST-NAME ORD-NO(2) 0"
c = .OodCopybook~new("01 a. 05 b pic x(3). 05 pic 9(2) comp. 05 c pic s9(3)v9 packed-decimal value is -1.5."); r = c~records[1]
call ok "free, small letters, a field without a name", r~length r~fields[3]~name r~fields[4]~about, "8 FILLER PIC S9(3)V9 COMP-3"
c = .OodCopybook~new("05 X PIC X." || "0a"x || "05 Y PIC 99." || "0a"x || "66 Z RENAMES X." || "0a"x || "05 Q PIC X SYNC.")
call ok "no level 01: each alone", c~records~items c~problems~items, "3 2"
c = .OodCopybook~new("01 R. 05 T PIC X OCCURS 1 TO 9 TIMES DEPENDING ON N INDEXED BY I. 05 U PIC XX.")
call ok "a table that depends: its largest", c~records[1]~length, 11
c = .OodCopybook~new("01 R. 05 A USAGE COMP-3. 10 B PIC 9(5). 10 C PIC S999. 05 P PIC 9(3)PP. 05 Q PIC VP9(2) COMP.")
r = c~records[1]; call ok "a group's usage; places that are not kept", r~length r~fields[3]~length r~fields[5]~read("F1F2F3"x, e) r~fields[6]~read("0011"x, e), "10 3 12300 0.017"
call ok "no copybook", .OodCopybook~new("hello world. 1 2 3")~records[1]~length .OodCopybook~new("")~records~items, "0 0"
/* what does not go in, what is no number */
r = .OodCopybook~new("01 R. 05 A PIC 9(3). 05 B PIC S9(3)V9 COMP-3. 05 C PIC S9(4) COMP. 05 D PIC X(4). 05 E PIC S99.")~records[1]; f = r~fields
call ok "does not go in", (f[2]~write(1000, "F0F0F0"x, e) == .nil) (f[2]~write(-1, "F0F0F0"x, e) == .nil) (f[3]~write("1.25", "00000C"x, e) == .nil) (f[4]~write(40000, "0000"x, e) == .nil) (f[5]~write("HELLO", "40404040"x, e) == .nil) (f[2]~write("ab", "F0F0F0"x, e) == .nil), "1 1 1 1 1 1"
call ok "no number: as it is", f[2]~read("404040"x, e) f[3]~read("404040"x, e), "'404040'x '404040'x"
call ok "a sign kept as it was", f[6]~write(12, "F0F5"x, e)~c2x f[6]~write(12, "F0C5"x, e)~c2x f[6]~write(-12, "F0F5"x, e)~c2x f[6]~read("F1D2"x, e), "F1F2 F1C2 F1D2 -12"
/* records in a file */
d = .OodHexDoc~new(.OodBytes~new("0000"x || "F1F2F3"x~copies(5))); d~layout = .OodCopybook~new("01 R. 05 A PIC 999.")~records[1]; d~first = 3
call ok "the record a byte is in", d~recordAt(1) d~recordAt(3) d~recordAt(5) d~recordAt(6), "3 3 3 6"
say "t79_copybook:" .t.n - .t.bad "of" .t.n "checks passed"
exit .t.bad > 0
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got~string == want~string then return
  .local~t.bad = .t.bad + 1
  say "NOT OK" what; say "  got " got; say "  want" want
::requires "OodCopybook.cls"
::requires "OodHexView.cls"
::resource CUSTOMER
      * customer
       01  CUST-REC.
           05  CUST-ID            PIC 9(6).
           05  CUST-NAME          PIC X(20) VALUE "A. B".
           05  BALANCE            PIC S9(7)V99 COMP-3.
           05  KIND               PIC X.
               88  IS-GOOD        VALUE 'G'.
           05  ORDERS OCCURS 2 TIMES INDEXED BY IX.
               10  ORD-NO         PIC S9(8) COMP.
               10  ORD-AMT        PIC S9(5)V99.
           05  D1                 PIC 9(8).
           05  D2 REDEFINES D1.
               10  YY PIC 9(4). 10 MM PIC 99. 10 DD PIC 99.
           05  EDIT               PIC ZZ,ZZ9.99-.
           05  R                  COMP-2.
::END
::resource RECORDS
== 1 ebcdic 7A0BEE
c  01 REC.
c  05 F1 PIC X(1).
c  05 F2 PIC S9(4) COMP-5.
v F1 z
v F2 -4597
== 1 ebcdic 01207F0384020D
c  01 REC.
c  05 F1 PIC 9(2)V9(2) COMP-3.
c  05 F2 PIC S9(6) PACKED-DECIMAL.
v F1 12.07
v F2 -384020
== 1 ascii 2B34383633332D3536313233383132793433
c  01 REC.
c  05 F1 PIC S9(3)V9(2) SIGN LEADING SEPARATE OCCURS 2 TIMES.
c  05 F2 PIC S9(3) SIGN IS LEADING OCCURS 2 TIMES.
v F1(1) 486.33
v F1(2) -561.23
v F2(1) 812
v F2(2) -943
== 1 ascii 000000000000F83F0000000000000E40000000000000F83F2020202032312E3837202020203133342E343820
c        01 REC.
c        05 F1 COMP-2 OCCURS 3 TIMES.
c        05 F2 PIC ZZ,ZZ9.99- OCCURS 2 TIMES.
v F1(1) 1.5
v F1(2) 3.75
v F1(3) 1.5
== 0 ebcdic 2D3432353932353038302D3937353934383836312B3233393733303136352D3432333636393038
c        01 REC.
c        05 F1 PIC S9(9) SIGN LEADING SEPARATE OCCURS 3 TIMES.
c        05 F2 PIC S9(7)V9(1) SIGN LEADING SEPARATE.
v F1(1) -425925080
v F1(2) -975948861
v F1(3) 239730165
v F2 -4236690.8
== 1 ascii 2B333634343938562C439C909D00007A44
c        01 REC.
c        05 F1 PIC S9(3) SIGN LEADING SEPARATE.
c        05 F2 PIC S9(3).
c        05 F3.
c        10 F4 PIC S9(3) PACKED-DECIMAL OCCURS 3 TIMES.
c        10 F5 COMP-1.
v F1 364
v F2 498
v F4(1) 562
v F4(2) 439
v F4(3) -909
v F5 1000
== 0 ebcdic 5C000CE062000401FE1C7E5C33CFA4C28F38312B
c  01 REC.
c  05 F1 PIC S9(1) PACKED-DECIMAL.
c  05 F2 PIC 9(6) COMP OCCURS 2 TIMES.
c  05 F3 PIC S9(9) BINARY OCCURS 2 TIMES.
c  05 F4 PIC S9(1)V9(1) SIGN TRAILING SEPARATE CHARACTER.
v F1 5
v F2(1) 843874
v F2(2) 262654
v F3(1) 478043187
v F3(2) -811285873
v F4 8.1
== 1 ebcdic 40051F0016DD7CFF956D45FB2020203931382E37302D373734453633357B2020203239332E37302D3639394D3934354B
c  01 REC.
c  05 F1 PIC S9(8) COMP-5 OCCURS 3 TIMES.
c  05 F2 OCCURS 2 TIMES.
c  10 F3 PIC ZZ,ZZ9.99-.
c  10 F4 PIC S9(4) OCCURS 2 TIMES.
v F1(1) 02032960
v F1(2) -08594154
v F1(3) -79336043
v F4(1,1) 7745
v F4(1,2) 6350
v F4(2,1) -6994
v F4(2,2) -9452
== 0 ebcdic 342B4CFFFEE6ECFFFF0F60FFFED4B7363733363631364B229F
c        01 REC.
c        05 F1 PIC S9(1) SIGN TRAILING SEPARATE CHARACTER.
c        05 F2 PIC S9(1).
c        05 F3.
c        10 F4 PIC S9(4)V9(1) BINARY OCCURS 3 TIMES.
c        10 F5 PIC S9(8).
c        05 F6 PIC 9(3) COMP-3.
v F1 4
v F2 -3
v F4(1) -7195.6
v F4(2) -6160.0
v F4(3) -7661.7
v F5 -67366162
v F6 229
== 0 ascii 313134703430333032303034352020203238332E3331202020203235352E31342D272C2B342B312B32
c  01 REC.
c  05 F1 PIC S9(4) OCCURS 2 TIMES.
c  05 F2 PIC S9(5).
c  05 F3.
c  10 F4 PIC ZZ,ZZ9.99- OCCURS 2 TIMES.
c  10 F5 PIC S9(2)V9(1) PACKED-DECIMAL.
c  05 F6 PIC S9(1) SIGN LEADING SEPARATE OCCURS 3 TIMES.
v F1(1) -1140
v F1(2) 4030
v F2 20045
v F5 27.2
v F6(1) 4
v F6(2) 1
v F6(3) 2
== 0 ebcdic 383330362D2020203336322E34302DFFF4CF54FFF3AF94000EA995FFDAFFAEFFAE462C
c  01 REC.
c  05 F1 PIC S9(3)V9(1) SIGN TRAILING SEPARATE CHARACTER.
c  05 F2 PIC ZZ,ZZ9.99-.
c  05 F3.
c  10 F4 PIC S9(6) BINARY OCCURS 3 TIMES.
c  10 F5 PIC S9(1)V9(1) BINARY OCCURS 3 TIMES.
c  05 F6 PIC S9(2)V9(1) PACKED-DECIMAL.
v F1 -830.6
v F4(1) -733356
v F4(2) -807020
v F4(3) 960917
v F5(1) -3.8
v F5(2) -8.2
v F5(3) -8.2
v F6 46.2
== 0 ebcdic 132134733F00873F333631413636357B39373243064076203F44924F53135F34343548393832493930344A076221578F
c  01 REC.
c  05 F1 PIC 9(4) COMP.
c  05 F2 OCCURS 2 TIMES.
c  10 F3 PIC 9(5) COMP-3 OCCURS 2 TIMES.
c  10 F4 PIC S9(4) OCCURS 3 TIMES.
c  10 F5 PIC 9(8) COMP-3.
v F1 4897
v F3(1,1) 34733
v F3(1,2) 00873
v F3(2,1) 44924
v F3(2,2) 53135
v F4(1,1) 3611
v F4(1,2) 6650
v F4(1,3) 9723
v F4(2,1) 4458
v F4(2,2) 9829
v F4(2,3) -9041
v F5(1) 64076203
v F5(2) 76221578
== 1 ebcdic 1BFEEE01CA014B373434343937423939353430332B36383926640000DAD5FFFFEF130000
c        01 REC.
c        05 F1.
c        10 F2 PIC S9(3) COMP-5 OCCURS 2 TIMES.
c        10 F3 PIC S9(3) COMP-5.
c        10 F4 PIC S9(6)V9(1) SIGN IS LEADING OCCURS 2 TIMES.
c        05 F5 PIC S9(3) SIGN LEADING SEPARATE.
c        05 F6 PIC S9(4)V9(1) COMP-5 OCCURS 3 TIMES.
v F2(1) -485
v F2(2) 494
v F3 458
v F4(1) -274449.7
v F4(2) 299540.3
v F5 689
v F6(1) 2563.8
v F6(2) -1079.0
v F6(3) 0510.3
== 1 ebcdic 000000000000D0BF000000000000F83F0000000000000E402020203134342E36342D00007040000080BE000080BE312D342D382B00007A44000070400000C03F312B352B382D
c        01 REC.
c        05 F1 COMP-2 OCCURS 3 TIMES.
c        05 F2 PIC ZZ,ZZ9.99-.
c        05 F3 OCCURS 2 TIMES.
c        10 F4 COMP-1 OCCURS 3 TIMES.
c        10 F5 PIC S9(1) SIGN TRAILING SEPARATE CHARACTER OCCURS 3 TIMES.
v F1(1) -0.25
v F1(2) 1.5
v F1(3) 3.75
v F4(1,1) 3.75
v F4(1,2) -0.25
v F4(1,3) -0.25
v F4(2,1) 1000
v F4(2,2) 3.75
v F4(2,3) 1.5
v F5(1,1) -1
v F5(1,2) -4
v F5(1,3) 8
v F5(2,1) 1
v F5(2,2) 5
v F5(2,3) -8
== 0 ascii EC88E2F939313635362D2B302B372D3762269F05978D3800FBC7F87C010489609F
c        01 REC.
c        05 F1 PIC S9(2)V9(2) BINARY OCCURS 2 TIMES.
c        05 F2.
c        10 F3.
c        15 F4 PIC S9(5) SIGN TRAILING SEPARATE CHARACTER.
c        15 F5.
c        20 F6 PIC S9(1) SIGN LEADING SEPARATE OCCURS 3 TIMES.
c        20 F7 PIC 9(4)V9(1) COMP-3.
c        15 F8 PIC 9(6)V9(2) COMP OCCURS 2 TIMES.
c        10 F9 PIC S9(1) PACKED-DECIMAL.
c        05 F10 PIC 9(8) COMP-3.
v F1(1) -49.84
v F1(2) -74.31
v F4 -91656
v F6(1) 0
v F6(2) 7
v F6(3) -7
v F7 6226.9
v F8(1) 938181.68
v F8(2) 165007.28
v F9 7
v F10 10489609
== 1 ebcdic 0000C03F312D322D3733333235383933353934353530393030354DDCEA042020203736302E313920463235333439363343327932312041203233793232437A3331792020203330302E3932202020203738392E3138200000C03F
c        01 REC.
c        05 F1 COMP-1.
c        05 F2 PIC S9(1) SIGN TRAILING SEPARATE CHARACTER OCCURS 2 TIMES.
c        05 F3 PIC 9(6) OCCURS 3 TIMES.
c        05 F4.
c        10 F5 PIC S9(8) COMP-5.
c        10 F6.
c        15 F7 PIC ZZ,ZZ9.99-.
c        15 F8.
c        20 F9 PIC S9(6)V9(2) SIGN IS LEADING.
c        20 F10 PIC X(9) OCCURS 2 TIMES.
c        15 F11 PIC ZZ,ZZ9.99- OCCURS 2 TIMES.
c        10 F12 COMP-1.
v F1 1.5
v F2(1) -1
v F2(2) -2
v F3(1) 733258
v F3(2) 935945
v F3(3) 509005
v F5 82500685
v F9 625349.63
v F10(1) C2y21 A 2
v F10(2) 3y22Cz31y
v F12 1.5
== 1 ascii 7A7842417879314143784243412078787832787A784121D23ED80000000000408F400000000000408F4033313034343831302BE98A0C00753430333833364D02D9FE42204120203141084D72
c        01 REC.
c        05 F1.
c        10 F2.
c        15 F3 PIC X(11) OCCURS 2 TIMES.
c        15 F4 PIC S9(9) COMP-5.
c        15 F5.
c        20 F6 COMP-2 OCCURS 2 TIMES.
c        20 F7 PIC S9(6)V9(2) SIGN TRAILING SEPARATE CHARACTER.
c        10 F8 PIC S9(6) COMP-5.
c        10 F9 PIC S9(7) SIGN IS LEADING.
c        10 F10 PIC S9(2)V9(1) COMP-5 OCCURS 2 TIMES.
c        05 F11 PIC X(7).
c        05 F12 PIC S9(2) PACKED-DECIMAL.
c        05 F13 PIC S9(1) SIGN IS LEADING.
v F3(1) zxBAxy1ACxB
v F3(2) CA xxx2xzxA
v F4 -666971615
v F6(1) 1000
v F6(2) 1000
v F7 310448.10
v F8 821993
v F9 -5403836
v F10(1) 58.9
v F10(2) -29.5
v F11 B A  1A
v F12 -84
v F13 -2
== 1 ebcdic 33507A7842793836357D433233323337313533322D99FD7A312041324279424278782DFC7A43433141313332797A3368FE3133414231433331417931303437312B3801317A78414220337931434176FC43423333413378787943322FFE3132323232207832783331
c        01 REC.
c        05 F1 OCCURS 2 TIMES.
c        10 F2 PIC S9(2).
c        10 F3 PIC X(4).
c        10 F4 PIC 9(2).
c        05 F5 OCCURS 2 TIMES.
c        10 F6 PIC S9(4) SIGN TRAILING SEPARATE CHARACTER.
c        10 F7 OCCURS 3 TIMES.
c        15 F8 PIC S9(3) COMP-5.
c        15 F9 PIC X(11).
v F2(1) -37
v F2(2) -50
v F3(1) zxBy
v F3(2) C232
v F4(1) 86
v F4(2) 37
v F6(1) -1532
v F6(2) 0471
v F8(1,1) -615
v F8(1,2) -979
v F8(1,3) -408
v F8(2,1) 312
v F8(2,2) -906
v F8(2,3) -465
v F9(1,1) z1 A2ByBBxx
v F9(1,2) zCC1A132yz3
v F9(1,3) 13AB1C31Ay1
v F9(2,1) 1zxAB 3y1CA
v F9(2,2) CB33A3xxyC2
v F9(2,3) 12222 x2x31
== 1 ascii 0000000000000E40E301303933333236323936712D363632332D363836322B39343738FB00372D2020203736302E39372D3CFC352B2020203435332E34372D3939383736772D373431392B323936342D33323139F4FD302B2020203130362E37362DE7FD362B2020203334342E343920
c        01 REC.
c        05 F1 COMP-2.
c        05 F2 PIC S9(3) COMP-5.
c        05 F3 PIC 9(4).
c        05 F4 OCCURS 2 TIMES.
c        10 F5 PIC 9(1)V9(2).
c        10 F6.
c        15 F7 PIC S9(2)V9(1).
c        15 F8 PIC S9(4) SIGN LEADING SEPARATE OCCURS 3 TIMES.
c        10 F9 OCCURS 2 TIMES.
c        15 F10 PIC S9(2)V9(1) COMP-5.
c        15 F11 PIC S9(1) SIGN TRAILING SEPARATE CHARACTER.
c        15 F12 PIC ZZ,ZZ9.99-.
v F1 3.75
v F2 483
v F3 0933
v F5(1) 2.62
v F5(2) 9.98
v F7(1) -96.1
v F7(2) -76.7
v F8(1,1) -6623
v F8(1,2) -6862
v F8(1,3) 9478
v F8(2,1) -7419
v F8(2,2) 2964
v F8(2,3) -3219
v F10(1,1) 25.1
v F10(1,2) -96.4
v F10(2,1) -52.4
v F10(2,2) -53.7
v F11(1,1) -7
v F11(1,2) 5
v F11(2,1) 0
v F11(2,2) 6
== 1 ascii 39372D9503290286FE020233333532312B06FEDD0135FE7100353339AC0D703A2B33303830393032322B32333636343135367F2412023E91EE05A700DFFFB650BA04154F7F003EFCBAFE0000000000000E40
c        01 REC.
c        05 F1.
c        10 F2 OCCURS 2 TIMES.
c        15 F3.
c        20 F4 PIC S9(2) SIGN TRAILING SEPARATE CHARACTER.
c        20 F5 PIC S9(2)V9(1) COMP-5 OCCURS 3 TIMES.
c        20 F6 PIC S9(2)V9(1) COMP-5.
c        15 F7 PIC 9(1)V9(1).
c        15 F8 PIC S9(1).
c        10 F9 PIC 9(7)V9(2) COMP-5.
c        10 F10 PIC S9(6)V9(2) SIGN LEADING SEPARATE OCCURS 2 TIMES.
c        05 F11 OCCURS 2 TIMES.
c        10 F12 PIC S9(8) COMP-5 OCCURS 2 TIMES.
c        10 F13 PIC S9(3) COMP-5 OCCURS 2 TIMES.
c        05 F14 COMP-2.
v F4(1) -97
v F4(2) 21
v F5(1,1) 91.7
v F5(1,2) 55.3
v F5(1,3) -37.8
v F5(2,1) -50.6
v F5(2,2) 47.7
v F5(2,3) -45.9
v F6(1) 51.4
v F6(2) 11.3
v F7(1) 3.3
v F7(2) 5.3
v F8(1) 5
v F8(2) 9
v F9 9804220.60
v F10(1) 308090.22
v F10(2) 236641.56
v F12(1,1) 34743423
v F12(1,2) 99520830
v F12(2,1) 79319222
v F12(2,2) 08343317
v F13(1,1) 167
v F13(1,2) -033
v F13(2,1) -962
v F13(2,2) -326
v F14 3.75
::END
