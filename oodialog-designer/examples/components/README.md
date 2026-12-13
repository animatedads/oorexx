# Component demonstrations

Architecture: Tom Dyer. Code: Claude (Opus 5.5). TN3270 wire: ChatGPT
(Terminal Machine).

`BankDemo.rex` is a design with:
- a **logon panel**, checked against `users.txt`;
- a **mainframe screen**, signed on as the same user, showing the
  demonstration bank's account.

The screens come from `bank-screens.txt`, played in-process. They are
recorded screens, not a live system.

The user is TOM. His password is demo, which is the recorded host's sign-on
too. `users.txt` keeps only a salted HMAC of the password. To make your own
users file, give the password on standard input, never on the command line:

    rexx tools/oodusers.rex users.txt ANNE

Open the design in the studio and choose Run. Saving or running puts the
components' runtimes (`OodComponent.cls`, `OodLogonComponent.cls`,
`OodMainframeComponent.cls`) beside the design. The mainframe screen needs
the Terminal Machine from the Alchemy estate (`ESTATE_PACKAGES`).

Project > Data map lists the two endpoints:
- `users.txt`, LOCAL;
- the recorded screens, LOCAL.

To point the screen at a real host, set its endpoint to
`tn3270s://host:992` and its residency to where the host is. The form's
residency is UK, so a host labelled anything else is refused: the program
is not made.


## The evidence reader: SLAM in place of a model

`ReaderDemo.rex` is a form with an **evidence reader**. It asks the
estate's SLAM reader, Boston Crab, who Pip found in the bush. The story says
a nose appeared and that it was Molly the mouse. It never says she was
found in the bush. So the reader answers CANNOT TELL and shows each
choice's standing: it will not guess. Change the story ("Pip found Molly
the mouse in the bush.") and ask again.

The SLAM reader runs on this computer (endpoint `local:boston-crab`,
LOCAL), so it passes the form's UK residency. It runs as a child process,
which needs native ooRexx and `ESTATE_PACKAGES`.

The reader's builder can instead name a model command, such as
`claude -p`. Its endpoint is then declared, for example
`https://api.anthropic.com` in the US. Under this form's UK residency, that
program is not made: Project > Data map says why.
