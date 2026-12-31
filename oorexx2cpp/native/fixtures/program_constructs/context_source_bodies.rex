/* What .CONTEXT~EXECUTABLE~SOURCE must be. Claude (Opus 5.6), 2026-12-31 */
say .context~executable~source~items            -- main
do l over .context~executable~source; say '['l']'; end
call r
.t~new~m
.t~c
exit
sub: return
::routine r /* note */ public
  -- comment first

  e = .context~executable; say e~source~items '['e~source[1]']' '['e~source[e~source~last]']'
  return
::class t
::method m; say .context~executable~source~items; do l over .context~executable~source; say '['l']'; end
  return


::method c class
  do l over .context~executable~source
    say '['l']'
  end
::attribute x
