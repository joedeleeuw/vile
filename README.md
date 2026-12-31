# vile

[![CI](https://github.com/joedeleeuw/vile/actions/workflows/ci.yml/badge.svg)](https://github.com/joedeleeuw/vile/actions/workflows/ci.yml)

Record a real coding agent once, then replay it in your tests: no network, no key, the same answer every time.

Let your app talk to the real agent once, with `vile tap` in between. From then on, `vile play` is the agent:

```console
$ time python3 app.py "Write a haiku about tests" vile tap $PWD/hello.json \
    -- codex app-server -c 'model="gpt-5.6-luna"'
Quiet tests reveal
Old bugs hide beneath green lights
Code blooms strong and clear
real    0m6.884s

$ time python3 app.py "Write a haiku about tests" vile play $PWD/hello.json
Quiet tests reveal
Old bugs hide beneath green lights
Code blooms strong and clear
real    0m0.052s

$ python3 app.py "Write a haiku about cats" vile play $PWD/hello.json
vile: line 10 of the recording does not match at $.params.input[0].text
  recorded: "Write a haiku about tests"
  now:      "Write a haiku about cats"
```

That is a real run of Codex and [a small Python app](examples/python/app.py), without Python's own error text at the end.
The second run needs no Codex and no network. The third shows what a test tells you when your app starts to say something
else.

vile is for people who build apps on top of coding agents. Your app can be in any language. The agent has to speak the
[Agent Client Protocol](https://agentclientprotocol.com) (ACP), as Claude Code does through
[claude-agent-acp](https://github.com/agentclientprotocol/claude-agent-acp), or be Codex, through `codex app-server`.

## Install

**The command.** You need [Blood](https://github.com/anomalyco/blood) 0.0.26 or 0.0.28, and Clang 16 or newer.

```sh
git clone https://github.com/joedeleeuw/vile && cd vile && blood build vile_cli.main --release -o vile
```

Or unpack a ready-made program for macOS (Apple silicon) or Linux (x86-64 and Arm64) from the
[releases](https://github.com/joedeleeuw/vile/releases).

**The Blood library.** It has no dependencies and asks for no access to your computer.

```sh
blood pkg add github:joedeleeuw/vile@v0.2.0 --test
```

## Try it without an agent

`vile fake` is a tiny agent with no model behind it:

```sh
./vile record hello.json -p "hi" -- "$PWD/vile" fake
./vile replay hello.json
```

In Blood you can write the agent's part yourself. Run `blood new my-app`, add the library as above, save this as
`agent_tests.blood` and run `blood test`:

```blood
namespace my_app

test "the agent leaves the files alone when it is told no" {
    let agent = vile.FakeAgent.new(.AcpV1, [[
        vile.Beat.AskPermission {
            title: "Delete old files", options: ["allow_once", "reject_once"]
            allowed: [vile.Beat.Say { text: "Deleted." }], refused: [vile.Beat.Say { text: "Left alone." }]
        }
    ]])
    provide { vile.Wire.Fake(agent) } {
        let turn = vile.ask(.AcpV1, "/work", vile.Ask { prompt: "Clean up", answer: .Reject })?
        assert turn.text == "Left alone."
        assert turn.permissions[0].title == "Delete old files"
    }
}
```

[`examples/`](examples) has the rest: a [Python app](examples/python) and a
[Blood app](examples/src/your_app_smoke_tests.blood) tested against the same Codex recording, and a
[model client](examples/src/model_smoke_tests.blood) tested against good, busy, broken and cut answers.

## The command

| Command | What it does |
| --- | --- |
| `vile tap FILE -- AGENT` | Sits between your app and its agent, passes everything on, and saves it |
| `vile play FILE` | Is the agent: answers your app from a recording |
| `vile record FILE -p TEXT -- AGENT` | Asks a real agent one question itself, for when you have no app yet |
| `vile replay FILE` | Shows what happened in a recording made with `record` or `model` |
| `vile audit FILE` | Looks for keys in recordings |
| `vile check -- AGENT` | Asks a real agent five things and tells you whether it respects "no", stops when cancelled and cleans up after itself |
| `vile fake` | Is a small scripted agent |
| `vile model FILE` | Sends one request to a model server and saves the answer |

`vile COMMAND -h` lists the options. With `tap` the agent runs just as your app would run it. `record` and `check` start
the agent themselves, and there these matter most:

- **The agent works in a new, empty folder.** So give full paths to its program and files.
- **`--home fresh`** is the default. The agent finds no settings and no sign-in, so give it a key, as in
  `--secret-env ANTHROPIC_API_KEY`.
- **`--home mine`** lets it use your home folder, and so your sign-in. vile never opens or copies those files. Your settings
  then count too: an agent that you allow to work without asking will not ask vile either. And the agent keeps the
  conversation in its own history, as always.
- **`--answer`** is what the agent hears when it asks for permission. The default is `reject`.

The exit status is 0 when all went well, 1 when something failed, and 2 when the options are wrong. `check` ends with 3
when nothing failed but something could not be tested.

## In Blood

| You want | Use |
| --- | --- |
| Test your own client against a recording | `vile.Player`: give it your line, get the agent's lines |
| Test your own client against a script | `vile.FakeAgent`: the same, from a list of beats |
| Ask an agent something | `vile.ask`, with `Wire.Replay`, `Wire.Fake` or your own layer for `vile.Wire` |
| Read a model's streamed answer, or make one up | `vile.read_model_stream`, `vile.model_stream` |
| Replay calls to a model server | `vile.ModelPlayer`, which also gives back the HTTP status |

The library only works on text. Starting real programs is the command's job. If your app has its own pipe to an agent, put
a `vile.Wire` layer around it, as [the command does](cli/src/live/program.blood), and `vile.ask` works on that too.

## Keys stay out of recordings

A recording is cleaned before it is written, never after. Nothing is written if a key is still there after cleaning.
vile takes out:

- the value of every `--secret-env` variable, and of every variable of yours with a name such as `..._KEY`, `..._TOKEN` or `..._PASSWORD`
  (under 6 bytes is too short to look for, and then vile names the variable),
- anything that looks like a well-known key, such as `sk-...`, `ghp_...`, `AKIA...`, a JWT or a private key block,
- fields with names such as `password` or `authorization`.

It looks in every text, name and number of every line, also when a key is split over many lines of a stream, or written
as JSON inside JSON, in a URL, in hex or in base64. The [tests](src/secrets_smoke_tests.blood) plant fake keys in all of
those places, split at every position. Your home folder and the name of your computer are taken out too.

**What it cannot catch:**

- a secret that you did not name and that looks like ordinary text,
- a key that was changed first: cut short, turned around, encrypted or compressed,
- a key spread over different kinds of messages,
- private things that are not keys: file contents, your user name, your plan, the names of your tools.

So read a recording before you share it. With `--home fresh` there is much less in it that is yours. You may delete
notices that the agent sent, such as those about your account; the recording still replays.

## The sandbox

`--sandbox` starts the agent under `sandbox-exec` on macOS and `bwrap` on Linux.

| | macOS | Linux |
| --- | --- | --- |
| Write outside its folder | No | No |
| Read [your keys and sign-ins](cli/src/live/sandbox.blood) | No | No |
| Read your other files | **Yes** | **Yes** |
| Use the network, also ports on your computer | **Yes** | **Yes** |
| See your other programs, or the keys they were started with | No | No |
| Use the keychain, the clipboard or other apps | No | Not tested |

Some Linux systems, such as Ubuntu 24.04, do not let ordinary programs make a sandbox. Then `--sandbox` fails and the agent
does not start.

It stops accidents. It is not a wall against a program that wants to get out, and Apple has long called `sandbox-exec`
deprecated. For code you do not trust, use a virtual machine.

## Limits

- This is an early version. The recording format can still change; vile then tells you to record again.
- Run on macOS 27 (Apple silicon) and on Linux x86-64, with Blood 0.0.26 and 0.0.28. Linux Arm64 is left to the CI
  workflow. Windows is not supported. The ready-made programs need macOS 15 or glibc 2.34.
- Tried with Codex 0.180.0 and with Claude Code through `claude-agent-acp` 0.120.1. Version 2 of ACP is a draft, and has
  only been tested with vile's own fake agent.
- `record` asks one question. `tap` keeps a conversation of any length.
- `play` expects your app to say the same things in the same order. Ids, the working folder and your app's name may differ.
  A time or a random number in what your app sends will not match.
- On macOS, vile cannot find a program that an agent started in a process group of its own, if it is one of Apple's.

Speed and waiting times, with the commands to measure them, are in [docs/benchmarks.md](docs/benchmarks.md).

## How this compares

| Tool | Use it when |
| --- | --- |
| [bproxy](https://github.com/vilmerfrost/bproxy) | You want to record and replay calls to **model servers** or **MCP servers**. It is a proxy, so your app only needs a new address, and it is better at this than `vile model`. It does not speak ACP or Codex's protocol |
| [blood-cassette](https://github.com/lestercrafton/blood-cassette) | You have a list of **tool calls** and want to compare a new run with it, or inject faults. Its replay slots are linear, so the compiler makes you use each one |
| [Blood-Libs/acp](https://github.com/Blood-Libs/acp), [acp-blood](https://github.com/phil65/acp-blood) | You want to **build** an ACP client or agent in Blood. Then test it with vile |
| [acp-tck](https://github.com/agentclientprotocol/acp-tck) | You wrote an ACP agent and want to know whether it **follows the protocol**. `vile check` is no replacement: it looks at eight things a user would notice |
| vile | You build an app on top of ACP agents or Codex, and want tests that run without them |

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Changes are in [CHANGELOG.md](CHANGELOG.md). [MIT licence](LICENSE).
