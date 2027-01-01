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

def give_up(message, again: true)
  say(error: {message:, retry: again})
  exit
end

# For each event: the title, and the type that Apprise knows.
EVENTS = {
  "update.waiting" => ["An update waits for you", "info"],
  "update.installed" => ["Updated", "success"],
  "update.refused" => ["Not updated", "warning"],
  "update.caught" => ["Update taken back", "warning"],
  "service.adopted" => ["Looked after from now on", "success"],
  "service.went_back" => ["Back to the version before", "info"],
  "service.stayed" => ["Could not go back", "failure"],
  "service.not_adopted" => ["Not looked after, it runs as before", "warning"],
  "drill.passed" => ["Fire drill passed", "success"],
  "drill.failed" => ["Fire drill failed", "warning"],
  "look.failing" => ["Cannot find out the versions", "warning"],
  "warning.found" => ["A warning", "warning"],
  "plugin.stopped" => ["A plugin was taken out of use", "warning"],
  "updates.halted" => ["All updates are stopped", "failure"],
  "updates.resumed" => ["Updates go on", "success"]
}.freeze

# Apprise lists what it did in "details". An empty list says that no address was chosen at all.
def undelivered(body, tags)
  details = begin
    JSON.parse(body.to_s)
  rescue JSON::ParserError
    nil
  end
  details = details["details"] if details.is_a?(Hash)
  reason = if details != []
    "An address failed."
  elsif tags
    "No address has the tags #{tags}."
  else
    "No address without a tag. Set tags, for example to all."
  end
  "Apprise could not send to every address. #{reason} Its log says more"
end

ask = JSON.parse($stdin.gets)
event = ask["event"]
server, key, tags = ask["settings"].values_at("server", "key", "tags")

give_up("key may hold only letters, digits, - and _, as in the address of your configuration", again: false) unless key.match?(/\A[A-Za-z0-9_-]{1,128}\z/)

title, type = EVENTS.fetch(event["type"], ["News", "info"])
title = "#{title}: #{event["subject"]}" if event["subject"]
# "text", so that Apprise does not read the sentence as Markdown or HTML.
message = {title: "Belay: #{title}", body: event["data"]["text"], type:, format: "text"}
message[:tag] = tags unless tags.to_s.strip.empty?

reply = fetch("#{server}/notify/#{key}", method: "POST", body: JSON.generate(message),
  headers: {"Content-Type" => "application/json", "Accept" => "application/json"})

nothing = "#{server} has nothing under the key #{key}. Open #{server}, save your addresses under this key, and check server and key"
case reply["status"]
when 200 then say(answer: {})
when 204, 404 then give_up(nothing, again: false)
when 401, 403 then give_up("#{server} asks for a login. This plugin cannot log in, so let Belay reach Apprise without one", again: false)
# No second try: Apprise does not say which addresses got it, and they would get it again.
when 424 then give_up(undelivered(reply["body"], tags), again: false)
else give_up("#{server} did not take the message: #{reply["status"] || reply["error"]["message"]}")
end
