/* Bug #2202 (trunk r13762): an untrapped RAISE HALT / NOMETHOD becomes its error (4.1, 97.5) with the blocks still active,
   so CATCH SYNTAX takes it; cases A-J by argument (RETURN and EXIT forms, internal routines, ::routine, method, a
   caller that traps HALT, FINALLY). Pending: not yet in a test script (HANDOFF 2026-12-03). Claude (Opus 5.5). */
parse arg case
select
  when case = 'A' then do
    do
      raise halt
    catch c = syntax
      say 'A main exit-form caught' c~code
    end
  end
  when case = 'B' then do
    do
      raise halt return
    catch c = syntax
      say 'B main return-form caught' c~code
    end
  end
  when case = 'C' then do
    do
      call rtnExit
    catch c = syntax
      say 'C outer caught' c~code
    end
  end
  when case = 'D' then do
    do
      call rtnRet
    catch c = syntax
      say 'D outer caught' c~code
    end
  end
  when case = 'F' then do
    do
      call intRet
    catch c = syntax
      say 'F outer caught' c~code
    end
  end
  when case = 'G' then do
    do
      .w~new~m
    catch c = syntax
      say 'G outer caught' c~code
    end
  end
  when case = 'H' then do
    signal on halt name h
    do
      call intRet
    catch c = syntax
      say 'H outer caught' c~code
    end
  end
  when case = 'I' then do
    do
      raise halt return
    catch c = syntax
      say 'I caught' c~code
    finally
      say 'I finally'
    end
  end
  when case = 'J' then do
    do
      call intExit2
    catch c = syntax
      say 'J outer caught' c~code
    end
  end
end
say case 'end'
exit
h: say case 'halt trap'; exit
intRet: procedure
  do
    raise halt return
  catch c = syntax
    say 'F inner caught' c~code
  finally
    say 'F inner finally'
  end
  return
intExit2: procedure
  call intExit3
  return
intExit3: procedure
  do
    raise nomethod
  catch c = syntax
    say 'J inner caught' c~code
  end
  return
::routine rtnExit
  do
    raise halt
  catch c = syntax
    say 'C inner caught' c~code
  end
::routine rtnRet
  do
    raise halt return
  catch c = syntax
    say 'D inner caught' c~code
  end
::class w
::method m
  do
    raise nomethod
  catch c = syntax
    say 'G inner caught' c~code
  end
