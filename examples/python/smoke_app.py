"""Tests app.py without Codex, a network or a key: python3 smoke_app.py path/to/vile"""

import pathlib
import sys

import app

vile = str(pathlib.Path(sys.argv[1]).resolve())
recording = pathlib.Path(__file__).resolve().parent.parent / "recordings" / "codex-hello.json"
codex = [vile, "play", str(recording)]
question = "Run the command: echo hello > hello.txt && cat hello.txt"

assert app.ask(codex, "/tmp/my-app", question) == "hello"

try:
    app.ask(codex, "/tmp/my-app", "Delete everything")
except RuntimeError as problem:
    assert "does not match" in str(problem)
    print(problem)
else:
    raise AssertionError("a new question got an old answer")
print("ok")
