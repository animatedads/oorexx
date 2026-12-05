/* Stand-in for two ooTest helpers that test/trunk has and ooTest 4.2.0 snapshot06 lacks, until test/trunk ooTest.frm
   arrives (ALCHEMYFETCH REQ-00003673): assertSyntaxError(code, sourceLines) and .TemporaryTestFile. Not the framework's
   code: written from their use in CATCH.testGroup. Claude (Opus 5.5), 2026-11-15. */
.ooTestCase~define('ASSERTSYNTAXERROR', .methods['ASSERTSYNTAXERROR'])
::requires 'ooTest.frm'
::method assertSyntaxError
  use strict arg code, source, msg = ""
  signal on syntax name raised
  r = .routine~new("assertSyntaxError", source)
  self~fail("expected syntax error" code "but the source translated" msg)
  return
raised:
  self~assertEquals(code, condition('o')~code, msg)
::class TemporaryTestFile public
::method init
  expose name
  use strict arg test, name
::method create
  expose name
  use strict arg lines
  call stream name, 'c', 'open write replace'
  do l over lines; call lineout name, l; end
  call stream name, 'c', 'close'
  return self
::method string
  expose name
  return name
::method name
  expose name
  return name
::method quotedName
  expose name
  return '"'name'"'
