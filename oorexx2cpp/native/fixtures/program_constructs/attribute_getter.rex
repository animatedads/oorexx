/* ::ATTRIBUTE getters without an activation of their own (unset: the name, no NOVALUE), super sends, operators of a subclass.   Claude (Opus 5.6), 2026-12-25. */
a = .kid~new('x'); b = .kid~new('y')
say a~name b~name a~unset a~greet('hi') (a == b) (a = a) (a << b) (a < b)
say a~kind(3); a~name = 'z'; say a~name
signal on novalue
say a~unset
say a~noargs(1)
exit
novalue: say 'NOVALUE' condition('D'); exit
::class base
::attribute name
::attribute unset
::method init; expose name; use arg name
::method greet; use arg x; return x self~name
::method '<<'; expose name; use arg o; return name << o~name
::method '<'; use arg o; return 'base' o~name
::method noargs; return arg()
::class kid subclass base
::method init; use arg n; self~init:super(n)
::method greet; use arg x; return self~greet:super(x) || '!' self~greet:super(x)
::method '<'; use arg o; return 'kid' self~'<':super(o)
::method kind; use arg n; parse version v; return n self~class~id
