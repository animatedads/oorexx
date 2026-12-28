/* sd02_mvs.rex -- the MVS view in the running studio: a BMS map set checked on the 3270 and put on a form
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
.OodUi~use("en")
here = directory(); dir = here"/sd02_shop"; call SysMkDir dir
p = .OodProject~new("Shop"); d = .OodDesign~new("Shopfront"); p~addForm(d)
p~addDoc("CUSTSET", "CUSTSET.bms", .resources["CUSTSET"]~makeString || "0a"x)
why = p~save(dir"/shop.oodproj"); if why \== "" then say "not saved:" why
.local["SD.PICKS"] = .queue~of("Screens (MVS, 3270)")
studio = .TestStudio~new(dir"/shop.oodproj")
studio~execute("SHOWTOP")
say "forms:" studio~project~forms~items
say "sd02 ended"
return 0
::requires "OodStudio.cls"
-- Plugin views... chosen without its list's window, as in the designer's own tests (st20_views)
::class TestStudio subclass OodStudio
::method pickOne
  use strict arg title, names
  want = .local["SD.PICKS"]~pull; i = names~index(want); if i == .nil then i = 0
  if i = 0 then say "offered:" names~makeString("L", "; ")
  say "chosen:" want (i > 0)
  return i
::resource CUSTSET
CUSTSET  DFHMSD TYPE=&SYSPARM,MODE=INOUT,LANG=ASM,CTRL=FREEKB,         X
               TIOAPFX=YES
CUSTREC  DFHMDI SIZE=(24,80)
         DFHMDF POS=(1,29),LENGTH=20,ATTRB=(ASKIP,BRT),                X
               INITIAL='Customer Maintenance'
DAY      DFHMDF POS=(1,71),LENGTH=6,ATTRB=(ASKIP)
         DFHMDF POS=(4,4),LENGTH=16,INITIAL='Customer number:'
CUST#    DFHMDF POS=(4,23),LENGTH=6,ATTRB=(UNPROT,NUM,IC)
         DFHMDF POS=(4,30),LENGTH=1,ATTRB=(ASKIP)
         DFHMDF POS=(5,4),LENGTH=5,INITIAL='Name:'
NAME     DFHMDF POS=(5,23),LENGTH=30,ATTRB=(UNPROT)
         DFHMDF POS=(5,54),LENGTH=1,ATTRB=(ASKIP)
         DFHMDF POS=(6,4),LENGTH=8,INITIAL='Balance:'
BALANCE  DFHMDF POS=(6,23),LENGTH=13,ATTRB=(ASKIP)
         DFHMDF POS=(7,4),LENGTH=13,INITIAL='Credit limit:'
LIMIT    DFHMDF POS=(7,23),LENGTH=7,ATTRB=(UNPROT,NUM)
         DFHMDF POS=(7,31),LENGTH=46,                                  X
               INITIAL='whole pounds; it''s checked when an order comesX
               '
MSG      DFHMDF POS=(22,4),LENGTH=70,ATTRB=(ASKIP,BRT)
         DFHMDF POS=(24,4),LENGTH=7,INITIAL='F3=Exit'
         DFHMDF POS=(24,14),LENGTH=6,INITIAL='F6=Add'
         DFHMDF POS=(24,23),LENGTH=9,INITIAL='F4=Delete'
         DFHMDF POS=(24,35),LENGTH=7,INITIAL='F8=Next'
CONFIRM  DFHMDI SIZE=(24,80)
         DFHMDF POS=(10,9),LENGTH=21,INITIAL='Delete this customer?'
ANSWER   DFHMDF POS=(10,32),LENGTH=1,ATTRB=(UNPROT,IC)
         DFHMDF POS=(10,34),LENGTH=1,ATTRB=(ASKIP)
         DFHMSD TYPE=FINAL
         END
::END
