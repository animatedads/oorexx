# Prepackaged elements: components from plugins

Architecture: Tom Dyer. Code and these notes: Claude (Opus 5.5).
The mainframe component uses the Terminal Machine (ChatGPT). The logon
component's LDAP client is the estate's Identity Directory (ChatGPT).

## Why

Quick business-app generators get the parts people see right: a logon box,
a list, a form. They get the parts that matter wrong:
- where the credentials go;
- which host the data comes from, and in which country it is kept;
- what happens when a check fails.

Most of what they write is new glue code, which nobody reviewed, behind a
subscription.

A component in this designer is the other way round:
- The glue is a reviewed, versioned ooRexx class from a plugin.
- The design only chooses and configures it.
- Where its data goes is declared, and is checked when the program is made
  and again when it runs.

## What a component is

A plugin offers one or more components. Each is a palette entry under the
built-in kinds. When it is placed on the form, three things appear:
- **Its member controls.** These are ordinary controls (texts, entry
  fields, buttons) laid out from the component's template. They can be
  moved, resized and restyled like any other control. Their names are the
  designer's, and their roles are the component's.
- **One component object in the tray.** This is a non-visual control of kind
  `COMPONENT`. Its properties are:
  - which component it is;
  - its runtime class and file;
  - its events;
  - the member events it handles;
  - its members (role=control);
  - its settings (key=value).
- **Its builder, when it has one.** This is the plugin's own dialog for the
  settings: a host, a directory, a screen map. A component without one is
  set in the property grid.

The design keeps a copy of everything needed to make the program. So a
design opens, and its program is made, with the plugin switched off or
absent.

## The descriptor

`plugins/<id>/<id>-component.txt` holds data, not code, in the catalogue's
idiom (`oodFields`). It is a `.txt` file so that every runner and editor
takes it as text:

    component id=logon class=OodLogonComponent file=OodLogonComponent.cls
      label="Logon panel" label.de="Anmeldefeld" builder=OodLogonBuilder
      events="LOGGEDON REFUSED"
    setting key=source value=file
    member role=user kind=EDIT x=55 y=0 w=120 h=12
    handles role=logon event=CLICKED call=logon

In the file, each of these is one line: the component line above is wrapped
only for display. `plugins/index.txt` names a plugin's components with
`components = logon`.

### Builders drawn from the descriptor (v0.59)

A `setting` line can say how to ask for its value: `kind=` choice, text,
residency, check (its value `test` when ticked), panel (one of the form's
components of type `of=`), or users (a users file). It can also give
`label=`/`label.de=` and `choices="value=Label|..."`. A setting with no kind
is kept but not asked for.

`settingsclass=` names the plugin's class (no ooDialog) whose class method
`apply(design, name, values)` checks and applies a builder's values. It
returns "" when they are taken, or why they are refused.
`OodComponentShelf~configure` calls it with "key TAB value" lines. Both the
native ooDialog builder and the page's drawn form go through it.

`samples=` names files beside the descriptor that a page run is given (the
mainframe's recorded screens). `runs=native` keeps a component off the page's
palette.

## The program

For each component object, the generated program:
- requires its runtime file, which the studio copies beside the design when
  it saves and runs;
- makes it in `initDialog`:
  `self~logon1 = .OodLogonComponent~new(self, settings, members)`;
- connects each handled member event to a method that calls the component
  first, then the user's own code for that event, if there is any;
- passes the component's events to the user's code. When it logs a user
  on, `logon1_loggedOn(user)` runs, if the design has code for it.

Runtime classes are subclasses of `OodComponent` (`src/OodComponent.cls`,
shipped with the program). It holds the dialog, the settings and the
members, finds a member's control by its role, and raises events.

## Rules every component keeps

1. **No secret in the design, the program or its command line.** A user's
   password is typed at run time and dropped after use. A service
   credential is a Secret Broker reference (`secret://...`), never a value.
   The builder refuses a setting that looks like a secret.
2. **Every endpoint is declared:** host, port, protocol, TLS and residency.
   **Project > Data map** lists them, one row per endpoint: the component,
   what flows over it, where it goes, and whether it is protected.
3. **Residency.** The form has a `residency` (for example `UK`, `EU`,
   `LOCAL`, or `ANY`, the default). Each endpoint is labelled with where its
   host is. The builder takes that label from the person who knows: the
   designer does not guess a country from an address. An endpoint whose
   label does not satisfy the form's residency is refused twice:
   - when the program is made (a finding, and no program);
   - when it runs (the component will not connect).
4. **TLS, unless the host is this computer.** A plain connection to another
   host needs the setting `plain=test`. The data map shows that connection
   as unprotected.
5. **Fail closed.** A refused logon says only that it was refused; the
   reason goes to the log, not the screen. After the set number of tries
   (default 3) the panel stays shut until the program starts again.
6. **No generated glue.** The program's only code beyond the design's is
   the reviewed runtime class.

## The first two components

### Logon panel (`plugins/logon`)

It has user and password fields, a Log on button and a message line.

The **source** setting chooses what the user is checked against:
- **ldap:** the estate's LDAP client (Identity Directory, simple bind) with
  a DN template, for example `uid=%u,ou=people,dc=example,dc=org`. It works
  where the interpreter has sockets (native ooRexx, and the Qt6 runner),
  not on ooDialog/WASM.
- **file:** a users file. Each line is
  `user:iterations:salt:PBKDF2-HMAC-SHA-512`, made by
  `tools/oodusers.rex`, which reads the password from standard input,
  never from its arguments. This source is for development and
  demonstrations: production logons go to a directory.

Its events are LOGGEDON(user) and REFUSED.

### Mainframe screen (`plugins/mainframe`)

This is an object data source over an IBM 3270 screen, through the
Terminal Machine's TN3270 wire.

The **host** setting is either:
- `host:port`, over TCP (TLS by the rule above); or
- `scripted:<file>`, a recorded set of screens served in-process for
  demonstrations and tests.

The builder's **screen map** names fields of the screen
(`name=row,column,length`). Each named field becomes a member: a label and
a value control. On each new screen the component reads the fields into
its object, so `mf1~field("BALANCE")` gives the value, and fills the
members.

The component can take its credentials from a logon panel on the same form
(`credentials=logon1`). The user then logs on once, and the mainframe
sign-on uses the same name and password without storing them.

Its events are SCREEN(name) and ERROR.

The Terminal Machine's `TN3270LiveSession.cls` does not load at present
(three stray CR bytes; reported to its lane, REQ-00011095). Until it is
mended, the component drives `TN3270Wire` and the transport itself. It
honours the same one-writer rule, because only the component writes.

### Evidence reader (`plugins/reader`, v0.58)

It has a document, a question, its choices (one per line), an Ask button
and the answer. The **engine** setting chooses what reads it:
- **slam:** the estate's SLAM reader, Boston Crab (`setting slam`: its
  package), on this computer.
  - It answers only what the document supports, with how firmly (SUPPORTED,
    inferred, not settled). Otherwise it says CANNOT TELL and gives each
    choice's standing.
  - Its endpoint is `local:boston-crab`, LOCAL, so any residency allows it.
  - It runs as a child process with the package's own environment
    (`wordnet/env.sh`). So it needs native ooRexx, not ooDialog/WASM, and an
    estate checkout (`ESTATE_PACKAGES`, its packages folder).
  - Its vocabulary is compiled once into a cache in the temporary folder,
    never into the estate's package.
- **command:** a model command (for example `claude -p`). It is given the
  document, the question and the choices on standard input, and its
  standard output is the answer.
  - The command sends them to its endpoint, so the endpoint and its
    residency are declared, and the form's residency decides whether the
    program is made at all.
  - The command keeps its own credentials. The design holds none.

Its events are ANSWERED(answer) and ERROR(why).

## Not yet

- 5250 screens (the Terminal Machine has them): the component's next
  setting.
- A component with `runs=native` (the evidence reader) is not offered on the
  page: its SLAM engine is a child process.
