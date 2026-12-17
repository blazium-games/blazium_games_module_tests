# blazium_games_module_tests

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
