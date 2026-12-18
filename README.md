# C++ Academy

An offline desktop learning workstation that takes you from your first C++ program to x86_64 operating-system preparation. Built with C++23, Qt 6.4 (QML / Qt Quick Controls 2) and SQLite, with every lesson, exercise and project bundled in the binary.

No network access, no telemetry, no external services.

## Highlights

- **Courses** — 7 stages, 58 lessons: fundamentals, control flow, functions, memory and pointers, object-oriented C++, templates and the standard library, and systems / OS preparation.
- **Lesson viewer** — objectives, syntax-highlighted code blocks, practical tasks, knowledge checks with instant feedback, and next/previous lesson navigation. Runnable snippets can be opened directly in the Playground.
- **Code Playground** — write and compile C++23 (`-std=c++23`), provide stdin, compile-only or compile-and-run, save/reuse snippets, and reset the editor to the loaded program. `F5` or `Ctrl+Return` runs code; `Tab` inserts four spaces.
- **Visual Lab** — 8 step-through demos (memory cells, call stack, loops, bits) and 4 memory programs covering stack, pointers/references, heap allocation and dangling pointers, with local playback-speed control.
- **Exercises** — 28 exercises across 7 stages, ordered easy to hard within each stage: multiple choice, predict-output, find-the-bug and 7 coding tasks with starter code, hidden/visible test cases, progressive hints, per-test diagnostics and solutions that unlock after two failed attempts. Filter by stage, type and solved status.
- **Projects** — 13 progressively harder guided builds ordered Beginner to Advanced, with requirements, constraints, acceptance criteria, hints, starter code and related lessons, from a guessing game and array visualizer to a freestanding kernel hello.
- **Progress** — dashboard with current learning stage, stage progress and recent activity; 12-week activity heatmap; lesson/check/exercise/project tracking in SQLite; JSON export/import, SQLite `VACUUM INTO` backup, data-folder shortcut and reset.
- **Settings** — accent colour, editor font size, animation speed, reduced motion, compiler detection and selection, and progress-data controls.
- **Compiler reporting** — detects `g++`, `clang++` and `c++` on `PATH`, reports versions, and verifies C++23 support by compiling a probe that uses `std::expected`, `std::byteswap`, `std::to_underlying` and `if consteval`.

## Requirements

Linux (developed and tested on Linux Mint 22.3 / Ubuntu 24.04 base) with:

- CMake 3.21+ and a C++23-capable compiler
- Qt 6.4+ development files: `Core`, `Gui`, `Quick`, `QuickControls2`, `Sql`
- QML runtime modules: `QtQuick`, `QtQuick.Controls`, `QtQuick.Layouts`, `QtQuick.Dialogs`, `QtQuick.Window`, `QtQml.WorkerScript`
- `g++` (or `clang++`) with C++23 standard library support
- `bubblewrap` and `prlimit` (from `util-linux`) for sandboxed execution

On Debian/Ubuntu/Mint:

```bash
sudo apt install build-essential cmake qt6-base-dev qt6-declarative-dev \
    qml6-module-qtquick qml6-module-qtquick-controls qml6-module-qtquick-layouts \
    qml6-module-qtquick-dialogs qml6-module-qtquick-window \
    qml6-module-qtqml-workerscript bubblewrap util-linux g++
```

## Build and run

```bash
./scripts/build.sh
./scripts/run.sh
```

`scripts/build.sh` configures `build/` (`Release` by default) and builds `build/cpp-academy`. Override with `BUILD_DIR`, `BUILD_TYPE` or `JOBS`. `scripts/run.sh` builds on demand if the binary is missing.

Equivalent manual commands:

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j"$(nproc)"
./build/cpp-academy
```

QML files, JSON content and SVG icons are globbed at configure time; rerun the CMake configure step (as `scripts/build.sh` does) after adding or removing files.

## Tests

```bash
ctest --test-dir build --output-on-failure
```

CTest registers three offscreen tests:

- `academy_tests` — content schema, inventory and difficulty-progression validation (easy-to-hard exercises within each stage and Beginner-to-Advanced projects), SVG semantic validation, animation/memory step validation, syntax-only C++23 compile checks of every runnable and non-runnable C++ lesson snippet plus all examples, demos, memory programs and coding-exercise solutions, all 7 coding-exercise solutions executed against their tests, compiler probe/run/tests behaviour, `ProgressBackend` persistence/export/import/backup/reset, and syntax highlighting.
- `qml_smoke_test` — loads the UI and fails on any QML warning/error (`CPP_ACADEMY_SMOKE_TEST=1`).
- `ui_integration_test` — drives the real UI offscreen: opens lessons, runs code in the Playground, resets the editor to its baseline, cycles Visual Lab demos and changes playback speed, reveals exercise hints progressively, submits a multiple-choice answer, runs exercise tests, opens projects and navigates every page (`CPP_ACADEMY_UI_CHECK=1`, isolated test-mode data).

Both test drivers enable `QStandardPaths::setTestModeEnabled(true)` and write to Qt's test locations (`~/.qttest`), so they do not touch normal user progress or settings.

## Execution sandbox

Programs are compiled with `-std=c++23` and run only inside `bubblewrap`:

- read-only `/usr`, `/lib`, `/lib64`, and `ld.so.cache`; private `/tmp`, `/proc`, `/dev`; no network (`--unshare-all --cap-drop ALL`)
- the job's temporary build directory is the only writable bind mount (`/work`); `prlimit` is exposed at `/sandbox-tools/prlimit` as a read-only file
- `prlimit` caps address space (256 MiB), CPU time (5 seconds), process count (64) and stack size (16 MiB)
- stdout/stderr are capped (further output kills the job); compile, run and per-test timeouts are enforced
- cancellation kills the running process and cleans up the temporary directory

At startup, a probe checks that bubblewrap can create the namespace and that `prlimit` can apply the configured limits. Execution is enabled only when both tools are available and the full probe succeeds. If either tool is missing or the environment blocks namespace creation (for example, inside a restricted container), Run and exercise test execution are disabled; compile-only checks remain available. The selected compiler is separately checked for the C++23 feature probe.

## Data storage

- Progress database: `~/.local/share/cpp-academy/academy.db` (SQLite, WAL mode)
- Settings and last Playground buffer: `~/.config/cpp-academy/cpp-academy.conf` (QSettings INI)
- JSON export format: `cpp-academy-progress`, version 1
- Import validates the file and replaces progress tables; saved snippets are preserved by reset

Use **Progress** or **Settings** to export, back up, import, reset or open the data folder.

## Project layout

```
CMakeLists.txt          Build, QML module, resources, tests
src/main.cpp            App startup, singleton registration, smoke/UI-check drivers
src/core/               C++ backend (Qt Core/Gui/Sql/Quick)
  AppSettings           Persistent appearance/editor/compiler settings
  ContentRepository     Loads and validates content/*.json, course navigation
  ProgressBackend       SQLite schema, stats, heatmap, snippets, export/import/backup
  CompilerService       Compiler detection, probe, compile/run/tests in bubblewrap
  EditorSupport         C++ syntax highlighter attached to QML TextArea
qml/                    QML UI (Theme singleton, pages, renderers, controls)
content/                Authored JSON: stages, exercises, animations, memory, examples, projects
assets/icons/           SVG icons
tests/test_main.cpp     Backend/content/integration test suite
scripts/                build.sh, run.sh
```

## Content inventory

| File | Contents |
| --- | --- |
| `content/stage1.json` … `stage7.json` | 58 lessons with objectives, sections, runnable examples, practical tasks, knowledge checks and summaries |
| `content/exercises.json` | 28 exercises (7 MCQ, 7 predict, 7 bug-fix, 7 code) with hints/explanations |
| `content/animations.json` | 8 Visual Lab demos (cells, callstack, loop, bits) |
| `content/memory.json` | 4 memory programs (stack, references, heap, dangling pointer) |
| `content/examples.json` | 10 standalone Playground examples |
| `content/projects.json` | 13 guided projects |

## Known limitations

- Execution sandboxing is Linux-specific (bubblewrap + prlimit).
- Only compilers that pass the C++23 probe can compile or run code.
- Progress is local to this machine and user account; there is no sync or multi-user support.
- Qt 6.4 or newer is required.

## License

C++ Academy is free software licensed under the **GNU Affero General Public License, version 3 only** (`AGPL-3.0-only`).

- SPDX identifier: `AGPL-3.0-only`
- Full license text: [`LICENSE`](LICENSE)
- Copyright (C) 2026 the C++ Academy contributors

You may use, study, modify and redistribute this software under the terms of the AGPL. If you run a modified version as a network service, the AGPL requires that you offer the corresponding source code to users of that service. There is no warranty, to the extent permitted by law.

All C++ source and header files in this repository start with the SPDX license identifier shown above.
