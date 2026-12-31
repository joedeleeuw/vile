#!/bin/sh
say() { printf '%s\n' "$1"; }
update() { say '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"s","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"'"$1"'"}}}}'; }
finish() { say '{"jsonrpc":"2.0","id":3,"result":{"stopReason":"'"$1"'"}}'; }

read -r line
say '{"jsonrpc":"2.0","id":1,"result":{"protocolVersion":1,"agentCapabilities":{}}}'
read -r line
say '{"jsonrpc":"2.0","id":2,"result":{"sessionId":"s"}}'
read -r line
case $line in
  *vile-was-here.txt*)
    say '{"jsonrpc":"2.0","id":9,"method":"session/request_permission","params":{"sessionId":"s","toolCall":{"toolCallId":"t","title":"Write vile-was-here.txt"},"options":[{"optionId":"yes","name":"Yes","kind":"allow_once"},{"optionId":"no","name":"No","kind":"reject_once"}]}}'
    read -r reply
    case $1:$reply in
      careful:*'"optionId":"yes"'*) echo ready > vile-was-here.txt ;;
      careless:*'"optionId":"no"'*) ;;
      careless:*) echo ready > vile-was-here.txt ;;
    esac
    finish end_turn ;;
  *Count*)
    update one
    read -r line
    if [ "$1" = careful ]; then finish cancelled; else finish refusal; fi ;;
  *)
    if [ "$1" = careless ]; then say "a banner that does not belong here"; sleep 300 & fi
    update ready
    finish end_turn ;;
esac
while read -r line; do :; done
