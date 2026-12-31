# Numbers

## Speed

```sh
blood build vile_cli.main --release -o target/vile
time target/vile replay examples/recordings/codex-hello.json
python3 smoke/big_recording.py 20000 > target/big.json
time target/vile audit target/big.json
```

The middle one of nine runs, December 2026:

| | Ryzen 9 9900X, Linux | Apple silicon, macOS, under heavy load |
| --- | --- | --- |
| Replay a real Codex turn, 28 lines. The turn itself took 6.4 s | under 1 ms | 6 ms |
| Look for keys in 20,000 lines, 4 MB | 96 ms | 238 ms |

## How long an agent stays silent

`vile record` prints the longest silence of each run. `--quiet` sets how much vile allows; the default is 120 seconds.
These are all the runs that were measured to choose it:

| Agent | Runs | Longest silence |
| --- | --- | --- |
| Codex 0.180.0, `gpt-5.6-luna`, low effort | 16 | 37.3 s |
| Claude Code through `claude-agent-acp` 0.120.1, Haiku | 6 | 2.0 s |

The questions were short: say one word, write a file, count to 400. An agent that thinks hard or runs a long command
without showing its output will be silent for longer. Then raise `--quiet`.
