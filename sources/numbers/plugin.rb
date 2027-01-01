# frozen_string_literal: true

require "json"

$stdout.sync = true # otherwise Belay would wait for lines that are still in a buffer

def say(message)
  puts JSON.generate(message)
end

# Asks Belay for an address. The reply has a "status" and a "body", or an "error".
def fetch(url, **more)
  say(fetch: {url:, **more})
  JSON.parse($stdin.gets)
end

# The service may still be starting. Belay asks again until the service had enough time.
def wait(why)
  say(answer: {state: "wait", why:})
  exit
end

ask = JSON.parse($stdin.gets)
path, names = ask["settings"].values_at("path", "names")

# "service:" is the service that is being checked. During a rehearsal it is the copy, and we are not told.
reply = fetch("service:#{path}")
wait("#{path} does not answer: #{reply["status"] || reply["error"]["message"]}") unless reply["status"] == 200

stats = begin
  JSON.parse(reply["body"])
rescue JSON::ParserError
  wait("#{path} does not answer with JSON")
end

numbers = names.split(",").map(&:strip).to_h do |name|
  value = name.split(".").reduce(stats) { |inside, key| inside.is_a?(Hash) ? inside[key] : nil }
  value = value.size if value.is_a?(Array)
  wait("#{path} has no number called #{name}") unless value.is_a?(Numeric)
  [name, value]
end
say(answer: {state: "ok", numbers:})
