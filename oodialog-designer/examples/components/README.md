# The bank demonstration: two components on one form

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
