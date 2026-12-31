/* cases: 1 2 3 4 5 6 7 8 9 10 */
parse arg n .
signal on syntax
select case n
 when 1 then say '['substr('abc', 5, 3, '*')']['substr('abc', 2, 0)']['substr('', 1)']'
 when 2 then say '['substr('abc', 0)']'
 when 3 then say '['overlay('XY', 'abc', 6, 4, '.')']['overlay('', 'abc', 2, 0)']['overlay('XY', '', 1, 1)']'
 when 4 then say '['insert('XY', 'abc', 5, 4, '-')']['insert('', 'abc')']['insert('Z', 'abc', 0, 0)']'
 when 5 then say '['delstr('abcdef', 3, 0)']['delstr('abcdef', 9)']['delstr('', 1)']'
 when 6 then say '['changestr('', 'abc', 'x')']['changestr('a', 'aaaa', 'aa', 2)']['changestr('a', 'aaaa', '', 0)']'
 when 7 then say '['translate('abc', 'x', 'ab', '.')']['translate('abc')']['translate('abcdef', '123456', 'abcdef', , 3, 2)']'
 when 8 then say '['space('  a  b   c ', 0)']['space('a b', 3, '-')']['space('', 2)']'
 when 9 then say '['strip('  x  ', 'L')']['strip('00x00', , '0')']['strip('aaa', 'B', 'a')']['strip(' x ', 'T', 'xy ')']'
 when 10 then say '['space('a', -1)']'
end
exit
syntax: say condition("o")~code condition("o")~message "line" sigl
