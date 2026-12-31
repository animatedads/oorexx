/* sd03_rpg.rex -- the RPG view in the running studio: a program run at its screen, answered, and one that draws
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
.OodUi~use("en")
here = directory(); dir = here"/sd03_shop"; call SysMkDir dir
p = .OodProject~new("Shop"); d = .OodDesign~new("Shopfront"); p~addForm(d)
p~addDoc("MAINT", "MAINT.rpgle", .resources["MAINT"]~makeString || "0a"x)
p~addDoc("CUSTMNT", "CUSTMNT.dspf", .resources["CUSTMNT"]~makeString || "0a"x)
p~addDoc("CHART", "CHART.rpgle", .resources["CHART"]~makeString || "0a"x)
why = p~save(dir"/shop.oodproj"); if why \== "" then say "not saved:" why
.local["SD.PICKS"] = .queue~of("Programs (RPG, COBOL, CL, PL/I)")
studio = .TestStudio~new(dir"/shop.oodproj")
studio~execute("SHOWTOP")
do x over studio~project~docs; if x~file~right(4) == ".svg" then say x~file":" (x~text~pos("<svg") > 0); end
say "sd03 ended"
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
::resource MAINT
      * MAINT - customer maintenance on the screen CUSTMNT: RPG IV
     FCUSTMNT   CF   E             WORKSTN
     C                   EVAL      CUST# = 1042
     C                   EVAL      NAME = 'Smith'
     C                   EVAL      BALANCE = 1250.5
     C                   EVAL      LIMIT = 1000
     C                   DOU       *IN03
     C                   EVAL      *IN40 = (BALANCE > LIMIT)
     C                   EXFMT     CUSTREC
     C                   SELECT
     C                   WHEN      *IN03
     C                   LEAVE
     C                   WHEN      *IN06
     C                   EVAL      CUST# = CUST# + 1
     C                   EVAL      NAME = ' '
     C                   EVAL      BALANCE = 0
     C                   EVAL      MSG = 'New customer'
     C                   OTHER
     C                   EVAL      MSG = 'Kept: ' + NAME
     C                   ENDSL
     C                   ENDDO
     C                   EXFMT     CONFIRM
     C     ANSWER        DSPLY
     C                   SETON                                        LR
::END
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
::resource CHART
      * CHART.rpgle - RPG IV that draws with GDDM: press Run, then type F3 and press Send.
      * Architecture: Tom Dyer.  Code: Claude (Opus 5.6).
     D                 DS
     D  N1                     1      4B 0
     D  N2                     5      8B 0
     D  KIND                   9     12B 0
     D  KEY                   13     16B 0
     D  CNT                   17     20B 0
     D NAME            S              8
     D SET             S              8
     D X               S              7  2
     D Y               S              7  2
     D W               S              7  2
     D H               S              7  2
     D X2              S              7  2
     D Y2              S              7  2
     D TXT             S             32
     D VAL             S              9  2 DIM(8)
     D WHO             S              8    DIM(8)
     D WH              S              3    DIM(8)
     D I               S              3  0
     D N               S              3  0
     D TOP             S              9  2
     C                   DOW       N < 4
     C                   EVAL      N = N + 1
     C                   EVAL      VAL(N) = 125 * N
     C                   EVAL      WHO(N) = 'Item ' + %CHAR(N)
     C                   IF        N > 2
     C                   EVAL      WH(N) = 'GLA'
     C                   ENDIF
     C                   IF        VAL(N) > TOP
     C                   EVAL      TOP = VAL(N)
     C                   ENDIF
     C                   ENDDO
     C                   EVAL      NAME = 'FSINIT'
     C                   EXSR      CALL0
     C                   EVAL      SET = 'ADMUWCSP'
     C                   EVAL      N2 = 65
     C                   EXSR      LOADST
     C                   EVAL      SET = 'ADMUWTRP'
     C                   EVAL      N2 = 66
     C                   EXSR      LOADST
     C                   EVAL      NAME = 'GSWIN'
     C                   EVAL      X = 0
     C                   EVAL      X2 = 100
     C                   EVAL      Y = 0
     C                   EVAL      Y2 = 53
     C                   CALL      'GDDM'
     C                   PARM                    NAME
     C                   PARM                    X
     C                   PARM                    X2
     C                   PARM                    Y
     C                   PARM                    Y2
     C                   EVAL      NAME = 'GSCM'
     C                   EVAL      N1 = 3
     C                   EXSR      CALL1
     C                   EVAL      NAME = 'GSCS'
     C                   EVAL      N1 = 65
     C                   EXSR      CALL1
     C                   EVAL      NAME = 'GSCOL'
     C                   EVAL      N1 = 5
     C                   EXSR      CALL1
     C                   EVAL      NAME = 'GSCB'
     C                   EVAL      X = 4.4
     C                   EVAL      Y = 6.6
     C                   EXSR      CALL2
     C                   EVAL      X = 32
     C                   EVAL      Y = 45
     C                   EVAL      TXT = 'Four values'
     C                   EXSR      DRAWTX
     C                   EVAL      NAME = 'GSCS'
     C                   EVAL      N1 = 66
     C                   EXSR      CALL1
     C                   EVAL      NAME = 'GSCB'
     C                   EVAL      X = 2.4
     C                   EVAL      Y = 3.2
     C                   EXSR      CALL2
     C                   DO        N             I
     C                   EVAL      H = VAL(I) / TOP * 30
     C                   EVAL      X = 10 + (I - 1) * 22
     C                   EVAL      Y = 9
     C                   IF        WH(I) = 'GLA'
     C                   EVAL      N1 = 4
     C                   EVAL      N2 = 0
     C                   ELSE
     C                   EVAL      N1 = 6
     C                   EVAL      N2 = 11
     C                   ENDIF
     C                   EVAL      W = 14
     C                   EXSR      BAR
     C                   EVAL      NAME = 'GSCOL'
     C                   EVAL      N1 = 7
     C                   EXSR      CALL1
     C                   EVAL      X = 10 + (I - 1) * 22
     C                   EVAL      Y = 4
     C                   EVAL      TXT = WHO(I)
     C                   EXSR      DRAWTX
     C                   EVAL      X = 10 + (I - 1) * 22
     C                   EVAL      Y = H + 10
     C                   EVAL      TXT = %TRIM(%EDITC(VAL(I):'1'))
     C                   EXSR      DRAWTX
     C                   ENDDO
     C                   EVAL      NAME = 'GSCOL'
     C                   EVAL      N1 = 7
     C                   EXSR      CALL1
     C                   EVAL      NAME = 'GSMOVE'
     C                   EVAL      X = 6
     C                   EVAL      Y = 9
     C                   EXSR      CALL2
     C                   EVAL      NAME = 'GSLINE'
     C                   EVAL      X = 97
     C                   EVAL      Y = 9
     C                   EXSR      CALL2
     C                   EVAL      NAME = 'GSCM'
     C                   EVAL      N1 = 0
     C                   EXSR      CALL1
     C                   EVAL      X = 6
     C                   EVAL      Y = 0.5
     C                   EVAL      TXT = 'F3=Exit'
     C                   EXSR      DRAWTX
     C                   EVAL      NAME = 'ASREAD'
     C                   CALL      'GDDM'
     C                   PARM                    NAME
     C                   PARM                    KIND
     C                   PARM                    KEY
     C                   PARM                    CNT
     C                   EVAL      NAME = 'FSTERM'
     C                   EXSR      CALL0
     C                   EVAL      *INLR = *ON
     C     CALL0         BEGSR
     C                   CALL      'GDDM'
     C                   PARM                    NAME
     C                   ENDSR
     C     CALL1         BEGSR
     C                   CALL      'GDDM'
     C                   PARM                    NAME
     C                   PARM                    N1
     C                   ENDSR
     C     CALL2         BEGSR
     C                   CALL      'GDDM'
     C                   PARM                    NAME
     C                   PARM                    X
     C                   PARM                    Y
     C                   ENDSR
     C     LOADST        BEGSR
     C                   EVAL      NAME = 'GSLSS'
     C                   EVAL      N1 = 2
     C                   CALL      'GDDM'
     C                   PARM                    NAME
     C                   PARM                    N1
     C                   PARM                    SET
     C                   PARM                    N2
     C                   ENDSR
     C     DRAWTX        BEGSR
     C                   EVAL      NAME = 'GSCHAR'
     C                   EVAL      N1 = %LEN(%TRIMR(TXT))
     C                   CALL      'GDDM'
     C                   PARM                    NAME
     C                   PARM                    X
     C                   PARM                    Y
     C                   PARM                    N1
     C                   PARM                    TXT
     C                   ENDSR
     C     BAR           BEGSR
     C                   EVAL      NAME = 'GSCOL'
     C                   EXSR      CALL1
     C                   EVAL      N1 = N2
     C                   EVAL      NAME = 'GSPAT'
     C                   EXSR      CALL1
     C                   EVAL      NAME = 'GSAREA'
     C                   EVAL      N1 = 1
     C                   EXSR      CALL1
     C                   EVAL      X2 = X
     C                   EVAL      Y2 = Y
     C                   EVAL      NAME = 'GSMOVE'
     C                   EXSR      CALL2
     C                   EVAL      NAME = 'GSLINE'
     C                   EVAL      X = X2 + W
     C                   EXSR      CALL2
     C                   EVAL      NAME = 'GSLINE'
     C                   EVAL      Y = Y2 + H
     C                   EXSR      CALL2
     C                   EVAL      NAME = 'GSLINE'
     C                   EVAL      X = X2
     C                   EXSR      CALL2
     C                   EVAL      NAME = 'GSENDA'
     C                   EXSR      CALL0
     C                   ENDSR
::END
