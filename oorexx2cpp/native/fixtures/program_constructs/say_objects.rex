/* SAY and PARSE ask an object for its string as requestString does (MAKESTRING, then STRING).   Claude (Opus 5.6), 2026-12-24. */
say .array~of(1, 2); say .object~new; say .nil; say .m~new; say .st~new; say .mb~new; say .list~of(1); say .directory~new; say .mutablebuffer~new('xx'); say .r; say .bad~new; say .context~package~class
s. = 'dd'; say s.; parse value .m~new with a; say a; parse value .array~of(3,4) with b; say b; parse value .st~new with c; say c; parse value s. with d; say d
trace r; say .m~new; trace n
::class r
::class m
::method makestring
  return 'made'
::method string
  return 'str'
::class st
::method string
  return 'only string'
::class mb subclass mutablebuffer
::class bad
::method string
  return .nil
