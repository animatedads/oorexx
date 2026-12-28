/* sd01_screens.rex -- the screens views in the running studio: a DDS checked, on a form, and over the form to BMS.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
.OodUi~use("en")
here = directory(); dir = here"/sd01_shop"; call SysMkDir dir
p = .OodProject~new("Shop"); d = .OodDesign~new("Shopfront"); p~addForm(d)
p~addDoc("CUSTMNT", "CUSTMNT.dspf", .resources["CUSTMNT"]~makeString || "0a"x)
why = p~save(dir"/shop.oodproj"); if why \== "" then say "not saved:" why
.local["SD.PICKS"] = .queue~of("AS/400 display file (DDS, 5250)", "Screens (MVS, 3270)")
studio = .TestStudio~new(dir"/shop.oodproj")
studio~execute("SHOWTOP")
say "forms:" studio~project~forms~items
do x over studio~project~docs; if x~file~right(4) == ".bms" then say x~file":" (x~text~pos("INITIAL='Customer number:'") > 0); end
say "sd01 ended"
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
::resource CUSTMNT
     A* Customer maintenance: one record to edit, one to confirm a delete.
     A                                      DSPSIZ(24 80 *DS3)
     A          R CUSTREC
     A                                      CA03(03 'Exit')
     A                                      CF06(06)
     A                                  1 30'Customer Maintenance'
     A                                      DSPATR(HI)
     A                                  1 72DATE
     A                                      EDTCDE(Y)
     A                                  4  5'Customer number:'
     A            CUST#          6  0O  4 24EDTCDE(Z)
     A                                  5  5'Name:'
     A            NAME          30A  B  5 24CHECK(LC)
     A* The balance is shown in red when indicator 40 is on.
     A                                  6  5'Balance:'
     A            BALANCE        9  2O  6 24EDTCDE(J)
     A  40                                  COLOR(RED)
     A                                  7  5'Credit limit:'
     A            LIMIT          7  0B  7 24EDTCDE(3)
     A                                    +2'whole pounds; it''s checked when a-
     A                                      n order comes'
     A            LASTKEY        6A  H
     A            MSG           70A  O 22  5DSPATR(HI)
     A                                 24  5'F3=Exit'
     A                                 24 15'F6=Add'
     A          R CONFIRM
     A                                 10 10'Delete this customer?'
     A            ANSWER         1A  I 10 33VALUES('Y' 'N')
::END
