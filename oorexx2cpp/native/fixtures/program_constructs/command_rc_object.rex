/* RC as an object: a command handler written in Rexx answers it; bug #2332: tracing it raises no NOSTRING.   Claude (Opus 5.6), 2026-12-25. */
.CommandHandler~register('MINE', .hand~new)
address mine
'nil'; say rc~isNil rc~class~id .rs
'obj'; say rc~class~id .rs
'num'; say rc rc~class~id .rs
'str'; say rc rc~class~id .rs
do n = 1 to 4
  do
    signal on nostring
    select case n
      when 1 then 'fail nil'
      when 2 then 'error nil'
      when 3 then do; signal on failure; 'fail nil'; end
      when 4 then do; signal on error; 'error obj'; end
    end
    say n 'went on' rc~class~id .rs
  catch c = any
    say n c~condition c~description c~rc~class~id c~position
  end
end
exit
::class hand subclass CommandHandler
::method command
  use arg cmd, ctx
  parse var cmd kind what
  v = .nil
  if what == 'obj' | kind == 'obj' then v = .array~of(7)
  if kind == 'num' then return 12
  if kind == 'str' then return 'text'
  if kind == 'fail' then ctx~raiseFailure(v)
  if kind == 'error' then ctx~raiseError(v)
  return v
