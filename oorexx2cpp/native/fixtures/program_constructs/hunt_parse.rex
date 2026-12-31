/* cases: 1 2 3 4 5 6 7 8 9 */
parse arg n .
signal on syntax
select case n
 when 1 then do; parse value 'abcdefghij' with a +3 b -2 c =5 d; say '[' || a || '][' || b || '][' || c || '][' || d || ']'; end
 when 2 then do; p = 'de'; parse value 'abcdefghij' with a (p) b; say '[' || a || '][' || b || ']'; parse value 'a.b.c' with x '.' y '.' z; say x y z; end
 when 3 then do; parse value 'k=v;x=y' with a '=' ';' b; say '[' || a || '][' || b || ']'; end
 when 4 then do; parse value '  one   two   three  ' with . w . ; say '['w']'; parse value ' one two ' with a b; say '[' || a || '][' || b || ']'; end
 when 5 then do; parse upper value 'MiXed Case' with a b; say a b; parse lower value 'MiXed Case' with a b; say a b; end
 when 6 then do; parse caseless value 'abcXdef' with a 'x' b; say a b; parse caseless upper value 'abcXdef' with a 'X' b; say a b; end
 when 7 then do; parse value 'abc' || 'def' with a 3 b 1 c; say '[' || a || '][' || b || '][' || c || ']'; end
 when 8 then do; parse value with a; say '['a']'; end
 when 9 then do; n2 = 2; parse value 'abcdefgh' with a +(n2) b >(n2) c <(n2) d; say '[' || a || '][' || b || '][' || c || '][' || d || ']'; end
end
exit
syntax: say condition("o")~code condition("o")~message "line" sigl
