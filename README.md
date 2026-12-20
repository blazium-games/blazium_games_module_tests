# blazium_games_module_tests

<p align="center"><img src=".github/readme/card.png" width="100%" alt="Blazium Games SDK module tests for Blazium Engine"></p>

**Blazium Games SDK:** The Blazium Games platform SDK: loads the redistributable and pumps its callbacks once per frame.

Main classes: `BlaziumGames`, `BlaziumGamesPackHost`.

## Watch it run

<a href="https://github.com/blazium-games/blazium-assets/blob/main/Marketing/Videos/modules/module-blazium-games-walkthrough.mp4"><img src=".github/readme/results.png" width="100%" alt="The Blazium Games SDK tests running on Blazium 0.9.83"></a>

Recorded on 2026-12-19 with the released Blazium 0.9.83 editor for Windows (Godot 4.8 line): **28 tests run, 258 checks passing, 1 failing.** [Watch the walkthrough](https://github.com/blazium-games/blazium-assets/blob/main/Marketing/Videos/modules/module-blazium-games-walkthrough.mp4) (28 s). It shows the test files, the code of one test and the real run, with nothing typed by hand.

> **Known issue:** One assert fails on 0.9.83: `test_validate_lobby_dir_valid_and_invalid` finds 2 validation errors in the valid lobby fixture, where it expects none. The rest pass.

Run the same tests yourself from this folder. The [Blazium CLI](https://blazium.app/download/cli) downloads the exact editor version and gives you its path, so you test on the same build as the recording:

```bash
blazium-cli install 0.9.83
"$(blazium-cli editors path 0.9.83)" --headless --path . -s run_tests.gd
```

In PowerShell:

```powershell
blazium-cli install 0.9.83
& (blazium-cli editors path 0.9.83) --headless --path . -s run_tests.gd
```

To try another build, install it by version number (`blazium-cli install <version>`) and pass that number to `editors path`. `blazium-cli editors` lists what you have installed.

Autowork test suite for the Blazium `blazium_games` module.

## Supported Engine Branches

- `blazium-dev` (Blazium 4.3)
- `blazium_4.8` (Blazium 4.8)

## Coverage

| Test Suite | Coverage |
|---|---|
| `tests/test_blazium_games_singleton.gd` | `BlaziumGames` singleton & ClassDB registration, `BlaziumGamesEditorPlugin` ClassDB checks, `connection_changed` & `user_changed` signals, `symbol_names` & `probe_symbols`, absent-redistributable lifecycle (`init`, `init_server`, `poll`, `shutdown`, `forget_tokens`), offline connect session helpers (`login_state`, `restore_session`, `export_session`, `cancel_login`), offline error paths (`library_not_loaded` & `not_logged_on`), and static `BlaziumGames.redact` |
| `tests/test_pack_host_invoke.gd` | `BlaziumGamesPackHost` `set_kind`/`get_kind`, `data.*` CRUD/versioning/CAS/incr/listing/errors, `begin_callback`/`commit_callback`/`rollback_callback` transactions, `board.*` ranking/modes/allowlist, `secrets.get`, `config.get`, `items.*`, `std.json.*`, `std.crypto.*`, `std.time.*`/`t.clock.*`, `std.random.*`, `std.validate`, `std.ratelimit`, and lobby host invocations |
| `tests/test_pack_host_http_and_stubber.gd` | `set_http_reply`, `set_http_allow` host allowlisting (`http_disabled` & `not_declared`), Luau HTTP callback hooks in lobby mode, and `AutoworkStubber` integration via `set_stubber` |
| `tests/test_pack_host_eval_and_fixtures.gd` | `eval` Luau sandbox isolation & failure counting, `set_pack_dir`/`require_source` (including traversal rejection), `run_file` & `run_tests` against `tests/fixtures/sapi_pack` and `tests/fixtures/lobby_pack`, and `validate_sapi_dir`/`validate_lobby_dir` |

## Running Locally

```bash
blazium --headless --path . -s run_tests.gd
```

With JUnit output:

```bash
blazium --headless --path . -s run_tests.gd --aw-junit=results/junit.xml
```
