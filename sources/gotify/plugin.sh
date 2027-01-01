#!/bin/sh
# A plugin in plain shell. jq reads and writes the JSON; putting texts together by hand would break at the first quote.
set -eu

# One line comes in: the question. printf and not echo, because some shells change what is in a text.
read -r ask

# One line goes out: what Belay should fetch for us. The token is a stand-in; Belay puts the real one into the header.
printf '%s\n' "$ask" | jq -c '{
  fetch: {
    method: "POST",
    url: "\(.settings.server)/message",
    headers: {"Content-Type": "application/json", "X-Gotify-Key": .secrets.token},
    body: ({
      title: "Belay",
      message: .event.data.text,
      priority: (if .event.type == "updates.halted" then 10 else .settings.priority end)
    } | tojson)
  }
}'

# One line comes back: {"status": 200, ...} or {"error": ...}
read -r reply
case $(printf '%s\n' "$reply" | jq -r '.status // .error.message') in
  200) echo '{"answer": {}}' ;;
  401 | 403) echo '{"error": {"message": "Gotify does not accept the token. Make a new one under Apps, and write it into the file of the secret"}}' ;;
  *) printf '%s\n' "$reply" | jq -c '{error: {message: "Gotify did not take the message: \(.status // .error.message)"}}' ;;
esac
