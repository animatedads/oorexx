/* sd06_cobol.rex -- COBOL in the running studio: COBOL/400 run and stepped, ANS COBOL punched for MVS
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
.OodUi~use("en")
here = directory(); dir = here"/sd06_shop"; call SysMkDir dir
p = .OodProject~new("Shop"); d = .OodDesign~new("Shopfront"); p~addForm(d)
p~addDoc("WAGES4", "WAGES4.cbl", .resources["WAGES4"]~makeString || "0a"x)
p~addDoc("WTAX4", "WTAX4.cbl", .resources["WTAX4"]~makeString || "0a"x)
p~addDoc("WAGES", "WAGES.cob", .resources["WAGES"]~makeString || "0a"x)
p~addDoc("WTAX", "WTAX.cob", .resources["WTAX"]~makeString || "0a"x)
why = p~save(dir"/shop.oodproj"); if why \== "" then say "not saved:" why
.local["SD.PICKS"] = .queue~of("Programs (RPG, COBOL, CL, PL/I)")
studio = .TestStudio~new(dir"/shop.oodproj")
studio~execute("SHOWTOP")
do x over studio~project~docs; if x~file~right(4) == ".jcl" then say x~file":" x~text~countStr("PGM=IKFCBL00") "compilations"; end
say "sd06 ended"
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
::resource WAGES4
       IDENTIFICATION DIVISION.
       PROGRAM-ID. WAGES4.
      * The wages of WAGES.cob as COBOL/400 has it, for AlchemyOS4.
      * Design: Tom Dyer.  Code: Claude (Opus 5.6).
       ENVIRONMENT DIVISION.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  CARDS.
           05  FILLER      PIC X(20) VALUE "SMITH     0400001050".
           05  FILLER      PIC X(20) VALUE "JONES     0455001200".
           05  FILLER      PIC X(20) VALUE "BROWN     0100000800".
       01  CARD.
           05  C-NAME      PIC X(10).
           05  C-HOURS     PIC 9(3)V9.
           05  C-RATE      PIC 9(4)V99.
       01  GROSS           PIC S9(7)V99 COMP-3.
       01  TAX             PIC S9(7)V99 COMP-3.
       01  TOTAL           PIC S9(7)V99 COMP-3 VALUE 0.
       01  AT-CARD         PIC S9(4) BINARY.
       01  LINE-OUT.
           05  L-NAME      PIC X(12).
           05  L-GROSS     PIC Z,ZZ9.99.
           05  FILLER      PIC X(3) VALUE SPACES.
           05  L-TAX       PIC Z,ZZ9.99.
       PROCEDURE DIVISION.
       BEGIN.
           PERFORM VARYING AT-CARD FROM 1 BY 20 UNTIL AT-CARD > 60
               MOVE CARDS(AT-CARD:20) TO CARD
               MULTIPLY C-HOURS BY C-RATE GIVING GROSS ROUNDED
               CALL "WTAX4" USING GROSS TAX
               ADD GROSS TO TOTAL
               MOVE C-NAME TO L-NAME
               MOVE GROSS TO L-GROSS
               MOVE TAX TO L-TAX
               DISPLAY LINE-OUT
           END-PERFORM.
           MOVE TOTAL TO L-GROSS.
           DISPLAY "TOTAL       " L-GROSS.
           STOP RUN.
::END
::resource WTAX4
       IDENTIFICATION DIVISION.
       PROGRAM-ID. WTAX4.
      * A fifth of what is above 100.
       ENVIRONMENT DIVISION.
       DATA DIVISION.
       LINKAGE SECTION.
       01  GROSS           PIC S9(7)V99 COMP-3.
       01  TAX             PIC S9(7)V99 COMP-3.
       PROCEDURE DIVISION USING GROSS TAX.
       BEGIN.
           MOVE ZERO TO TAX.
           IF GROSS > 100
               COMPUTE TAX ROUNDED = (GROSS - 100) * .2
           END-IF.
           GOBACK.
::END
::resource WAGES
000010 IDENTIFICATION DIVISION.
000020 PROGRAM-ID. WAGES.
000030* WAGES READS A CARD A PERSON AND ASKS WTAX FOR THE TAX.
000040* ANS COBOL 1968, FOR ALCHEMYOS3XX.  DESIGN TOM DYER, CODE CLAUDE.
      *//GO.CARDS DD *
      *<SMITH     0400001050
      *<JONES     0455001200
      *<BROWN     0100000800
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT CARD-FILE ASSIGN TO UT-S-CARDS.
       DATA DIVISION.
       FILE SECTION.
       FD  CARD-FILE LABEL RECORDS ARE OMITTED.
       01  CARD.
           05  C-NAME      PIC X(10).
           05  C-HOURS     PIC 999V9.
           05  C-RATE      PIC 9(4)V99.
           05  FILLER      PIC X(60).
       WORKING-STORAGE SECTION.
       77  GROSS           PIC S9(7)V99 COMP-3.
       77  TAX             PIC S9(7)V99 COMP-3.
       77  TOTAL           PIC S9(7)V99 COMP-3 VALUE ZERO.
       01  LINE-OUT.
           05  L-NAME      PIC X(12).
           05  L-GROSS     PIC Z,ZZ9.99.
           05  FILLER      PIC X(3) VALUE SPACES.
           05  L-TAX       PIC Z,ZZ9.99.
       PROCEDURE DIVISION.
       BEGIN.
           OPEN INPUT CARD-FILE.
       NEXT-CARD.
           READ CARD-FILE AT END GO TO FINISH.
           MULTIPLY C-HOURS BY C-RATE GIVING GROSS ROUNDED.
           CALL 'WTAX' USING GROSS TAX.
           ADD GROSS TO TOTAL.
           MOVE C-NAME TO L-NAME.
           MOVE GROSS TO L-GROSS.
           MOVE TAX TO L-TAX.
           DISPLAY LINE-OUT.
           GO TO NEXT-CARD.
       FINISH.
           CLOSE CARD-FILE.
           MOVE TOTAL TO L-GROSS.
           DISPLAY 'TOTAL       ' L-GROSS.
           STOP RUN.
::END
::resource WTAX
       IDENTIFICATION DIVISION.
       PROGRAM-ID. WTAX.
      * A FIFTH OF WHAT IS ABOVE 100.
       ENVIRONMENT DIVISION.
       DATA DIVISION.
       LINKAGE SECTION.
       77  GROSS           PIC S9(7)V99 COMP-3.
       77  TAX             PIC S9(7)V99 COMP-3.
       PROCEDURE DIVISION USING GROSS TAX.
       BEGIN.
           MOVE ZERO TO TAX.
           IF GROSS GREATER THAN 100
               COMPUTE TAX ROUNDED = (GROSS - 100) * .2.
           GOBACK.
::END
