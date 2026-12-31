# vile

Records coding agents and replays them in tests. Written in Blood; works with 0.0.26 and 0.0.28.

## Layout

- `src/`: the library `vile`. Works on text only, `caps: []`, no dependencies.
- `cli/`: the command, built from `vile_cli.main`. `cli/src/live/` starts real programs, the sandbox, and model calls through `curl`.
- `examples/`: run by the gates.

## Gates

```sh
blood check && blood lint && blood lint --dead && blood test
blood build vile_cli.main -o target/vile
sh smoke/cli.sh target/vile
python3 examples/python/smoke_app.py target/vile
```

## Rules

- No comments in source, except `///` on public items.
- Only smoke tests that run the public interface, a real program or the built command. File names end in `_smoke_tests.blood`.
- A key must never reach a file, an error message or the list of running programs. A fix for a leak comes with a planted key.
- Nothing fails quietly. What cannot be done is an error, or, while cleaning up, a line on standard error.
- No recording goes in without reading every line of it.
- `README.md` claims nothing that a test or a real run has not shown.
