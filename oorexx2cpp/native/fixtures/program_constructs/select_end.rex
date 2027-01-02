/* 7.3 at the END of a SELECT: the indentation of its line in the traceback. Claude (Opus 5.6), 2027-01-02 */
parse arg k
signal on syntax
if k = 1 then do
  do i = 1 to 2
    select
      when i = 1 then nop
      when i = 5 then nop
    end
  end
end
if k = 2 then select case k
  when 7 then nop
end
if k = 3 then call sub
if k = 4 then do
  do
    select
      when k = 9 then nop
      catch c = any; say 'caught' c~code; do l over c~traceback; say l; end
    end
  catch c = any
    do l over c~traceback; say l; end
  end
end
if k = 5 then do
  select label x
    when k = 9 then nop
    finally
      say 'finally'
  end
end
exit
sub: do; select; when 0 then nop; end; end; return
syntax:
  say condition('o')~code condition('o')~position
  do l over condition('o')~traceback; say l; end
