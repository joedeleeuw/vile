# Contributing

Bug reports and small fixes are welcome. For a larger change, open an issue first.

You need Blood 0.0.26 or 0.0.28, Clang 16 or newer, Python 3 and `curl`. On Linux also `bwrap`.

```sh
blood check && blood lint && blood test
blood build vile_cli.main -o target/vile
sh smoke/cli.sh target/vile
python3 examples/python/smoke_app.py target/vile
```

CI runs the same commands on macOS and Linux, with both versions of Blood. None of them need an agent, a key or a
network.

- `src/` is the library `vile`. It must not touch the computer: `caps: []`.
- `cli/` is the command, and `cli/src/live/` starts real programs. `examples/` is run by the tests.
- A fix for a leaked key needs a test that plants a fake key where the real one was.
- A claim in the README needs a test, or the word "not tested".
- Never add a recording that you have not read line by line.

Found a way to get a key into a recording? Please report it privately, through "Report a vulnerability" on the Security
tab.
