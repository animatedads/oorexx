/* Exposed variables and stems shared with an INTERPRET string: dropped, unset and set again by a method it calls. Claude (Opus 5.6), 2026-12-29 */
o = .t~new
do k = 1 to 9; o~go(k); end
do k = 1 to 4; o~go2(k); end
::class t
::method go
  expose count s. other
  use arg k
  signal on novalue
  count = 5; s. = 0; s.1 = 'one'; other = 'o'
  select case k
    when 1 then interpret 'self~gone; say count var("count")'
    when 2 then interpret 'self~gone; say var("count"); count = 7; self~show; say count'
    when 3 then interpret 'count = 6; self~gone; self~show; self~set; say count; self~gone; say var("count")'
    when 4 then interpret 'self~gone; x = count; say "not here"'
    when 5 then interpret 'self~gones; say s.1 s.2; s.2 = 3; self~shows'
    when 6 then interpret 'do i = 1 to 3; if i = 2 then self~gone; else self~set; say i var("count"); end'
    when 7 then interpret 'self~gone; self~gone2; say var("count") var("other"); interpret "self~set; say count var(""other"")"'
    when 8 then interpret 'drop count; self~show; self~set; say count'
    when 9 then do i = 1 to 3; interpret 'self~gone; say var("count")'; count = i; interpret 'say count; self~show'; end
  end
  say 'after' k var('count') var('other')
  return
novalue: say 'novalue' k condition('D') var('count'); return
::method gone
  expose count
  drop count
::method gone2
  expose other
  drop other
::method set
  expose count
  count = 'set'
::method show
  expose count
  say 'show' var('count') count
::method gones
  expose s.
  drop s.
::method shows
  expose s.
  say 'shows' s.1 s.2
::method go2
  expose fresh s2.
  use arg k
  select case k
    when 1 then interpret 'self~setf; say fresh; self~gonef; say var("fresh")'
    when 2 then interpret 'say var("fresh"); self~setf; say var("fresh") fresh; fresh = "mine"; self~showf'
    when 3 then interpret 'self~sets; say s2.1 s2.2; drop s2.; self~sets; say s2.1'
    when 4 then interpret 'self~setf; interpret "self~gonef; say var(""fresh"")"; say var("fresh")'
  end
  say 'after go2' k var('fresh') s2.1
  drop fresh s2.
  return
::method setf
  expose fresh
  fresh = 'f'
::method gonef
  expose fresh
  drop fresh
::method showf
  expose fresh
  say 'showf' var('fresh') fresh
::method sets
  expose s2.
  s2. = 'd'; s2.1 = 'one'
