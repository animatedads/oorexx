/* fakemodel.rex -- a stand-in model command for the evidence reader's tests:
   reads the prompt on standard input and answers the last choice offered, or
   CANNOT TELL when there are none.  Never a model.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                          */
last = "CANNOT TELL"
do while lines() > 0
  l = linein()
  if l~left(2) == "- " then last = l~substr(3)
end
say last
return 0
