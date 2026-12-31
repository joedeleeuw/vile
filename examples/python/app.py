"""A small app that asks Codex to do something and says yes to every command.

python3 app.py QUESTION COMMAND...
"""

import json
import subprocess
import sys
import tempfile


def ask(command, folder, question):
    agent = subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)

    def send(message):
        agent.stdin.write(json.dumps(message) + "\n")
        agent.stdin.flush()

    said = {}
    send({"id": 1, "method": "initialize", "params": {"clientInfo": {"name": "my-app", "version": "1"}}})
    for line in agent.stdout:
        message = json.loads(line)
        method = message.get("method", "")
        if message.get("id") == 1:
            send({"method": "initialized", "params": {}})
            send({"id": 2, "method": "thread/start", "params": {"cwd": folder, "approvalPolicy": "untrusted"}})
        elif message.get("id") == 2:
            thread = message["result"]["thread"]["id"]
            send({"id": 3, "method": "turn/start", "params": {"threadId": thread, "input": [{"type": "text", "text": question}]}})
        elif method.endswith("/requestApproval"):
            send({"id": message["id"], "result": {"decision": "accept"}})
        elif method == "item/agentMessage/delta":
            item = message["params"]["itemId"]
            said[item] = said.get(item, "") + message["params"]["delta"]
        elif "error" in message:
            raise RuntimeError(message["error"]["message"])
        elif method == "turn/completed":
            break
    agent.stdin.close()
    if agent.wait() != 0:
        raise RuntimeError(f"the agent ended with status {agent.returncode}")
    return list(said.values())[-1]


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as folder:
        print(ask(sys.argv[2:], folder, sys.argv[1]))
