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

# A version that Belay can compare. 2.0.0b1 and 1.2.3-1 are not.
NUMBER = /\Av?\d+(\.\d+){0,3}\z/

def notify(server, token, send, event)
  path, body = if send == "event"
    ["events/belay_event", {id: event["id"], type: event["type"], service: event["subject"], text: event["data"]["text"]}]
  else
    # The same id for the same service: news replaces what is out of date, and an event that comes twice is shown once.
    ["services/persistent_notification/create", {title: "Belay", message: event["data"]["text"], notification_id: "belay_#{event["subject"] || "all"}"}]
  end

  reply = fetch("#{server}/api/#{path}", method: "POST", body: JSON.generate(body),
    headers: {"Authorization" => "Bearer #{token}", "Content-Type" => "application/json"})
  case reply["status"]
  when 200, 201 then say(answer: {})
  when 401, 403 then give_up("Home Assistant does not accept the token. Make a new one, and write it into the file of the secret")
  else give_up("Home Assistant did not take the message: #{reply["status"] || reply["error"]["message"]}")
  end
end

# What Home Assistant knows about one update entity.
def attributes(server, token, entity)
  give_up("say which update entity this is, with entity: such as entity: update.router_firmware", again: false) unless entity
  give_up("#{entity} is not an update entity. Its name starts with update.", again: false) unless entity.match?(/\Aupdate\.[a-z0-9_]+\z/)

  reply = fetch("#{server}/api/states/#{entity}", headers: {"Authorization" => "Bearer #{token}"})
  case reply["status"]
  when 200 then nil
  when 401, 403 then give_up("Home Assistant does not accept the token", again: false)
  when 404 then give_up("Home Assistant has no #{entity}. Look for the name under Developer tools, States", again: false)
  else give_up("Home Assistant did not answer: #{reply["status"] || reply["error"]["message"]}")
  end

  state = begin
    JSON.parse(reply["body"])
  rescue JSON::ParserError
    nil
  end
  give_up("#{server} sent something that is not a state. Is it the address of Home Assistant?") unless state.is_a?(Hash) && state["attributes"].is_a?(Hash)
  # "unknown" alone says little: one version may be missing while the other is there.
  {"state" => state["state"]}.merge(state["attributes"])
end

def number(attributes, name, entity)
  value = attributes[name]
  give_up("#{entity} is unavailable. Is its device switched on and connected?") if value.to_s.empty? && attributes["state"] == "unavailable"
  give_up("#{entity} has no #{name.tr("_", " ")}") if value.to_s.empty?
  give_up("#{entity} has the #{name.tr("_", " ")} #{value.to_s[0, 60].inspect}, which Belay cannot compare", again: false) unless value.to_s.match?(NUMBER)

  value.to_s.delete_prefix("v")
end

ask = JSON.parse($stdin.gets)
token = ask["secrets"]["token"] # a stand-in; Belay puts the real one into the header
server, send, entity = ask["settings"].values_at("server", "send", "entity")

case ask["ask"]
when "event" then notify(server, token, send, ask["event"])
when "running"
  say(answer: {version: number(attributes(server, token, entity), "installed_version", entity)})
when "versions"
  known = attributes(server, token, entity)
  url = known["release_url"]
  # Home Assistant knows the newest one only, and of its notes a short summary.
  latest = {version: number(known, "latest_version", entity), url: (url if url.to_s.match?(%r{\Ahttps?://})), notes: known["release_summary"]}.compact
  say(answer: {versions: [latest]})
end
