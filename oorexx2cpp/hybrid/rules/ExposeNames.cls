/* The C++ of an EXPOSE list. Simple variables and stems are known when it is compiled: a table made once. A compound
   variable (only the element its tails name when it runs) or a (list) is exposed when it runs, name after name, as
   written (rx::ExposedElements). Used by PROCEDURE EXPOSE (every way an internal routine is entered) and by EXPOSE. */
::class RxExposeNames public
::method dynamic class
  use arg names
  do n over names
    dot = n~pos('.')
    if n~left(1) == '(' | (dot > 0 & dot < n~length) then return .true
  end
  return .false
::method quoted class
  use arg names
  list = ''
  do n over names
    if list \== '' then list = list || ', '
    list = list || .RxQuote~cpp(n)
  end
  return list
/* the new pool of an internal routine with PROCEDURE: _rxProcVars, from the caller's pool vars */
::method procedurePool class
  use arg names
  if self~dynamic(names) then return 'static const rx::ExposeTable _rxProcExposed{}; rx::Variables _rxProcVars(vars, _rxProcExposed); ' || -
    'const rx::ExposedElements _rxProcNames(_rxProcVars, vars, false, {' || self~quoted(names) || '}); '
  return 'static const rx::ExposeTable _rxProcExposed{' || self~quoted(names) || '}; rx::Variables _rxProcVars(vars, _rxProcExposed); '
::requires 'core/RxQuote.cls'
