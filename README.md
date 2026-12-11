# ooRexx projects — Animated Ads / Rasen Falcon

Architecture: Tom Dyer. This repository contains independent ooRexx porting, compiler and application-development projects. It is not the upstream ooRexx interpreter repository. Each component has its own build instructions, prerequisites, tests, licence and compatibility scope.

## Which project should I use?

| What you want to do | Use | Status |
| --- | --- | --- |
| Run existing ooDialog programs on a Linux desktop | [ooDialog-Qt6](oodialog-qt6/README.md) | Recommended Linux implementation, v0.21.0 |
| Run ooDialog programs in a web browser, including mobile browsers | [ooDialog-WASM](oodialog-wasm/README.md) | Browser implementation, v0.37.0 |
| Investigate the original Linux compatibility prototype | [ooDialog-Linux](oodialog-linux/README.md) | Superseded CPython/Qt6 experiment; not recommended for new work |
| Run existing Windows ooDialog programs on Windows | Upstream ooRexx and its native Windows ooDialog | Use the upstream distribution, not the Linux or WASM renderer |
| Compile ooRexx programs to C++ on Linux | [ooRexx2Cpp](oorexx2cpp/README.md) | Compiler and runtime development |
| Explore the MVS 3.8j-compatible ooRexx port | [ooRexx-MVS](oorexx-mvs/README.md) | Mainframe port development |
| Design forms visually and generate ooDialog programs | [ooDialog Designer](https://github.com/animatedads/oorexx/tree/oodialog-designer/oodialog-designer) | Separate development branch, v0.33.0 |
| Inspect and edit ooRexx classes, methods and libraries | [ooRexx Object Editor](https://github.com/animatedads/oorexx/tree/oodialog-designer/object-editor) | Separate development branch, v0.8.1 |

## ooDialog: one compatibility layer, two active renderers

The current ports retain upstream ooDialog's Rexx class architecture. The WASM project generates the shared class files and implements the replacement native layer in ooRexx (`oodWeb.cls`). The renderer is selected by the host:

```text
Existing ooDialog application (::requires "ooDialog.cls")
    -> shared ooDialog classes / oodWeb.cls
       -> browser renderer (JavaScript DOM, ooRexx/WASM)
       -> native Linux renderer (Qt6 Widgets, ooRexx native API)
```

**Linux desktop:** build [ooDialog-Qt6](oodialog-qt6/README.md) against ooRexx 5.3 and Qt6 Widgets/PrintSupport. It uses the sibling `oodialog-wasm/dist` classes; keep both directories from the same checkout. It does not require Python at runtime, a browser, or a separate renderer process. From `oodialog-qt6/`:

```sh
cmake -S native -B build -DOOREXX_PREFIX=/usr
cmake --build build -j
export LD_LIBRARY_PATH="$PWD/build${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export REXX_PATH="$PWD/src:$PWD/../oodialog-wasm/dist${REXX_PATH:+:$REXX_PATH}"
rexx myDialog.rex
```

Adjust the ooRexx installation prefix and application path to your environment. See the [renderer contract](oodialog-qt6/RENDERER_CONTRACT.md) and Qt6 README for resource handling, runtime dependencies and tests.

**Browser:** follow the [ooDialog-WASM build and demo instructions](oodialog-wasm/README.md). This uses Josep Maria Blasco's ooRexx/WASM runtime (0.2.5; the port also documents 0.2.4 compatibility), its JavaScript bridge and a browser renderer. The demo requires the WASM web release assets and a server supplying the necessary isolation headers; opening the HTML directly is not sufficient. The WASM README documents native coverage, limitations and the ooPaint demonstration.

**Historical Linux prototype:** `oodialog-linux/` is already present on main. It is an earlier, superseded implementation with an alternative class layer and CPython/Qt6 bridge. Retained for engineering history, not as a second recommended Linux installation. Do not combine its class files with the current ports.

These are compatibility projects, not a guarantee that every Windows-specific API or application runs unchanged. Consult the respective coverage reports and tests before deploying. Windows-native DLL-dependent functionality may require adaptation.

## Other development tools and branches

- [ooRexx-MVS](oorexx-mvs/README.md): MVS 3.8j-compatible port, runtime and qualification work.
- [ooRexx2Cpp](oorexx2cpp/README.md): ooRexx-to-C++ compiler for Linux, with runtime, test and qualification infrastructure.
- [ooDialog Designer](https://github.com/animatedads/oorexx/tree/oodialog-designer/oodialog-designer): drag-and-drop visual development, generating ooDialog Rexx source, with examples and a database lab.
- [Object Editor](https://github.com/animatedads/oorexx/tree/oodialog-designer/object-editor): reflection-based class/source editing, documentation and library discovery. The Designer and Object Editor currently remain on the `oodialog-designer` branch.
- [Fluent controls experiment](https://github.com/animatedads/oorexx/tree/experiment/oodialog-fluent-sdk-2-7-20261207) and other [feature/experimental branches](https://github.com/animatedads/oorexx/branches): development work, not required for normal Qt6 or WASM use.

## Source, compatibility and licences

Start from `main` for the integrated Qt6/WASM projects. The current integrated baselines are WASM v0.37.0 and Qt6 v0.21.0; older versioned branches remain historical snapshots. See each component's README and licence notices rather than assuming a repository-wide licence or production qualification. The ooDialog ports use CPL 1.0, with third-party parts identified in their notices.

Clone the repository with:

```sh
git clone https://github.com/animatedads/oorexx.git
cd oorexx
```

