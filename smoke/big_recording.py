import json
import sys

lines = int(sys.argv[1])
words = "the quick brown fox jumps over the lazy dog and says hello to every one".split()
steps = [
    {
        "from": "Agent",
        "line": json.dumps(
            {
                "method": "item/agentMessage/delta",
                "params": {"threadId": "thread-1", "turnId": "turn-1", "itemId": f"message-{i // 400}", "delta": words[i % len(words)] + " "},
            }
        ),
    }
    for i in range(lines)
]
json.dump({"format": 2, "protocol": "Codex", "ask": None, "steps": steps}, sys.stdout, indent=2)
