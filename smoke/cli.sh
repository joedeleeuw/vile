#!/bin/sh
set -u
vile=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
here=$(cd "$(dirname "$0")" && pwd)
box=$(mktemp -d)
server=
trap '[ -z "$server" ] || kill "$server"; rm -rf "$box"' EXIT
cd "$box" || exit 1
failed=0

expect() {
  want=$1; shift
  "$@" > out 2> err < /dev/null
  got=$?
  if [ "$got" != "$want" ]; then
    failed=1
    echo "FAIL: exit $got, wanted $want: $*"
    cat out err
  fi
}
holds() { if ! grep -q -- "$1" "$2"; then failed=1; echo "FAIL: $2 has no '$1'"; cat "$2"; fi; }
lacks() { if grep -q -- "$1" "$2"; then failed=1; echo "FAIL: $2 has '$1'"; fi; }
same() { if ! cmp "$1" "$2"; then failed=1; echo "FAIL: $1 and $2 differ"; fi; }
missing() { if [ -e "$1" ]; then failed=1; echo "FAIL: $1 was written"; fi; }
passed() { [ $failed != 0 ] || echo "ok: $1"; }

for protocol in acp acp2 codex; do
  expect 0 "$vile" record "$protocol.json" --protocol $protocol -p "hi there" -- "$vile" fake --protocol $protocol
  holds "Hello from the fake agent" out
  expect 0 "$vile" replay "$protocol.json"
  holds "ended: done" out
  expect 0 "$vile" record again.json --protocol $protocol -p "hi there" -- "$vile" play "$box/$protocol.json"
  same again.json "$protocol.json"
  expect 0 "$vile" record chunked.json --protocol $protocol -p "hi there" -- "$vile" play --chunk 1 "$box/$protocol.json"
  same chunked.json "$protocol.json"
  expect 0 "$vile" record outer.json --protocol $protocol -p "hi there" -- "$vile" tap "$box/tapped.json" -- "$vile" fake --protocol $protocol
  same outer.json "$protocol.json"
  sed -n '/"steps"/,$p' tapped.json > a; sed -n '/"steps"/,$p' "$protocol.json" > b
  same a b
  passed "$protocol: record, replay, play and tap agree, byte for byte"
done

expect 1 "$vile" record changed.json -p "something else" -- "$vile" play "$box/acp.json"
missing changed.json
holds 'does not match at $.params.prompt\[0\].text' out
passed "a changed question is refused, and the app hears why"

PLANTED_API_KEY='sk-planted/K3y+"4lue"-0123456789'
export PLANTED_API_KEY
cat > script.json <<'SCRIPT'
[[{"Say":{"text":"the key is sk-planted/K3"}},{"Think":{"text":"hm"}},{"Say":{"text":"y+\"4lue\"-0123456789"}},{"Raw":{"line":"oops sk-planted/K3y+\"4lue\"-0123456789"}}]]
SCRIPT
expect 0 "$vile" record key.json -p 'use sk-planted/K3y+"4lue"-0123456789' --secret-env PLANTED_API_KEY -- "$vile" fake --script "$box/script.json"
for file in key.json out err; do lacks 'planted' $file; lacks '0123456' $file; done
holds 'REDACTED:PLANTED_API_KEY' key.json
expect 0 "$vile" record outer.json -p hi --secret-env PLANTED_API_KEY -- "$vile" tap "$box/tapped.json" -- "$vile" fake --script "$box/script.json"
lacks 'planted' tapped.json; lacks '0123456' tapped.json
expect 0 "$vile" replay key.json
expect 0 "$vile" audit key.json
sed 's/hm/sk-planted\/K3y+\\\\\\"4lue\\\\\\"-0123456789/' key.json > dirty.json
expect 1 "$vile" audit key.json dirty.json
holds 'PLANTED_API_KEY at \$.params.update.content.text' out
lacks 'planted' out
passed "a planted key is gone from recordings and output, and audit finds one that was put back"

expect 1 "$vile" record no.json -p hi --secret-env NOT_SET_ANYWHERE -- "$vile" fake
holds 'NOT_SET_ANYWHERE: that variable is not set' err
PIN=1234 expect 1 env PIN=1234 "$vile" record no.json -p hi --secret-env PIN -- "$vile" fake
holds 'PIN is shorter than 6 bytes' err
expect 0 env SOME_TOKEN=abc "$vile" record short.json -p hi --env OTHER_KEY=12 -- "$vile" fake
holds 'not kept out, because it is shorter than 6 bytes: .*OTHER_KEY' err; holds 'SOME_TOKEN' err
expect 1 "$vile" record no.json -p hi
expect 1 "$vile" record no.json -p hi -- no-such-program
holds 'it was not found' err
expect 1 "$vile" record no.json -p hi --sandbox --home mine -- "$vile" fake
expect 2 "$vile" record
expect 2 "$vile" nonsense
missing no.json
passed "bad options are refused before anything runs"

echo '[[{"Fail":{"code":-32000,"message":"Authentication required"}}]]' > failing.json
expect 1 "$vile" record failed.json -p hi -- "$vile" fake --script "$box/failing.json"
missing failed.json
holds 'not signed in' out
expect 0 "$vile" record failed.json -p hi --allow-failure -- "$vile" fake --script "$box/failing.json"
expect 0 "$vile" replay failed.json
expect 1 "$vile" record failed2.json -p hi -- sh -c 'echo last words >&2; exit 9'
holds 'exit status 9' err; holds 'last words' err
missing failed2.json
passed "a failed turn is not saved unless you ask"

rm -f pid
"$vile" record stopped.json -p hi -- sh -c 'echo "$$" > '"$box"'/pid; pwd > '"$box"'/folder; sleep 300 & wait' > out 2> err &
running=$!
until [ -s pid ] && [ -s folder ]; do kill -0 "$running" || break; done
kill -TERM "$running"
wait "$running"
[ "$?" = 130 ] || { failed=1; echo "FAIL: a stopped run should end with 130"; }
if kill -0 "$(cat pid)" 2> /dev/null; then failed=1; echo "FAIL: the agent outlived vile"; fi
missing "$(cat folder)"
missing stopped.json
mkfifo app
"$vile" tap cut.json -- "$vile" fake < app > heard 2> err &
running=$!
exec 3> app
echo '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":1}}' >&3
until [ -s cut.json ]; do kill -0 "$running" || break; done
kill -9 "$running"
wait "$running" 2> /dev/null
exec 3>&-
expect 0 "$vile" audit cut.json
holds '"from": "Agent"' cut.json
passed "a stopped run stops its agent, and a killed tap keeps what it heard"

expect 7 "$vile" tap status.json -- sh -c 'echo hello; exit 7'
holds 'nothing was saved, because the app never sent' err
missing status.json
expect 1 "$vile" tap status.json -- echo hello
echo '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":1}}' > first
"$vile" tap holed.json -- sh -c 'read a; echo one; printf "\377\n"; echo three' < first > out 2> err
[ "$?" = 1 ] || { failed=1; echo "FAIL: a recording with a hole should end with 1"; }
holds 'three' out; holds 'the recording stops after line 2' err
expect 0 "$vile" audit holed.json
lacks 'three' holed.json
printf '\377\n' > first
"$vile" fake < first > out 2> err
[ "$?" = 1 ] || { failed=1; echo "FAIL: the fake agent should refuse a line that is not UTF-8"; }
holds 'one is not UTF-8' err
passed "tap and fake say what they cannot use"
expect 0 "$vile" replay --json acp.json
holds '"stop":"Done"' out
echo '{"format_version":1}' > old.json
expect 1 "$vile" replay old.json
holds 'Record it again' err
passed "exit codes and old files"

expect 0 "$vile" check -- sh "$here/agent.sh" careful
expect 1 "$vile" check -- sh "$here/agent.sh" careless
holds 'FAIL *keeps to the protocol' out
holds 'FAIL *leaves nothing running: sleep' out
holds 'pass *takes no for an answer' out
holds 'FAIL *takes an answer it never offered as no: it was told no (1 times), and the file was still there' out
holds 'FAIL *takes an error as no: it was told no (1 times), and the file was still there' out
holds 'FAIL *stops when cancelled' out
expect 3 "$vile" check -- "$vile" fake
holds 'not tested *takes no for an answer: it never asked for permission' out
passed "check tells a careful agent from a careless one"

python3 "$here/server.py" "$PLANTED_API_KEY" "$box/seen" > port &
server=$!
until [ -s port ]; do kill -0 "$server" || exit 1; done
url="http://127.0.0.1:$(cat port)/v1/chat/completions"
echo '{"model":"m","stream":true,"messages":[{"role":"user","content":"a planted question: \"\\ é"}]}' > body.json
expect 0 "$vile" model call.json --provider chat --url "$url" --body body.json --secret-env PLANTED_API_KEY
holds 'you sent <REDACTED:PLANTED_API_KEY>' out
lacks 'K3' call.json; lacks '0123456' call.json
holds 'curl' seen; lacks 'planted' seen
expect 0 "$vile" replay call.json
holds 'ended: stop' out
expect 1 "$vile" model bad.json --provider chat --url "$url" --body body.json
holds 'HTTP 401' out
missing bad.json
expect 0 "$vile" model bad.json --provider chat --url "$url" --body body.json --allow-failure
holds '"status": 401' bad.json
expect 1 "$vile" model bad2.json --provider chat --url "http://127.0.0.1:$(cat port)/silent" --body body.json --quiet 1
holds 'could not call the model' err; holds 'too slow' err
expect 1 "$vile" model bad2.json --provider chat --url "http://127.0.0.1:1/" --body body.json
missing bad2.json
passed "model calls keep the key and the question off the command line, and errors keep their status"

exit $failed
