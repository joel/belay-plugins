# frozen_string_literal: true

require "json"
require "time"

$stdout.sync = true

def say(message)
  puts JSON.generate(message)
end

# Every error is tried again: also a wrong or expired token can be repaired while Belay still holds the event.
def give_up(message)
  say(error: {message:})
  exit
end

ask = JSON.parse($stdin.gets)
event, settings = ask["event"], ask["settings"]
server, project = settings["server"], settings["project"].to_i
TOKEN = ask["secrets"]["token"]

def call(method, url, body = nil, type: "application/json", success: 200)
  headers = {"Authorization" => "Bearer #{TOKEN}"}
  headers["Content-Type"] = type if body
  say(fetch: {url:, method:, headers:, body: body && JSON.generate(body)}.compact)
  reply = JSON.parse($stdin.gets)
  case reply["status"]
  when success then JSON.parse(reply["body"])
  when 401, 403 then give_up("Vikunja refuses the token: it is wrong, expired, or lacks a right that the README names")
  when 404 then give_up("Vikunja has no such address: look at the settings server and project")
  else give_up("Vikunja did not answer properly: #{reply["status"] || reply["error"]["message"]}")
  end
rescue JSON::ParserError, TypeError
  give_up("the server did not answer like Vikunja: look at the setting server")
end

def list(url)
  items = call("GET", url)
  return items if items.is_a?(Array) && items.all? { |item| item.is_a?(Hash) && item["id"].is_a?(Integer) }

  give_up("the server did not send a list, so nothing was written")
end

# The text of Vikunja is HTML. Only these three need care.
def html(text)
  text.to_s.gsub(/[&<>]/, "&" => "&amp;", "<" => "&lt;", ">" => "&gt;")
end

def urlencode(text)
  text.b.gsub(/[^A-Za-z0-9._-]/n) { |byte| format("%%%02X", byte.ord) }
end

# What we need to find a task again stands in its description, where people can see it.
def mark(event, key)
  to = event["data"]["to"].to_s.delete(";<>&")
  "<p>Belay #{key} event:#{event["id"]}; time:#{event["time"]}; to:#{to};</p>"
end

# The newest mark of a task: when it was written, and which version it is about.
def newest(task)
  task["description"].to_s.scan(/time:([^;<]+); to:([^;<]*);/).max_by { |time, _| instant(time) } || []
end

def instant(time)
  Time.iso8601(time.to_s)
rescue ArgumentError
  Time.at(0)
end

# A version as four numbers, or nil when there is none.
def version(text)
  numbers = text.to_s.delete_prefix("v")
  return unless numbers.match?(/\A\d+(\.\d+){0,3}\z/)

  parts = numbers.split(".").map(&:to_i)
  parts + [0] * (4 - parts.size)
end

def finish
  say(answer: {})
  exit
end

type, text = event["type"], event["data"]["text"].to_s
subject = (event["subject"] || "").delete("\"\\;<>&%")
finish if subject.empty?

# Two kinds of task: a version that waits for you, and a service that needs you.
key = %w[service.stayed updates.halted updates.resumed].include?(type) ? "stuck:#{subject};" : "belay:#{subject};"
creates = %w[update.waiting service.stayed updates.halted].include?(type)

tasks_of_project = "#{server}/api/v1/projects/#{project}/tasks"
search = lambda do |filter, part|
  list("#{tasks_of_project}?filter=#{urlencode(filter)}").select { |task| task["description"].to_s.include?(part) }
end

# Also done tasks: a task that you ticked off must not come back when the event comes again.
if creates
  id = "event:#{event["id"]};"
  finish unless search.call(%(description like "#{id}"), id).empty?
end

open = search.call(%(done = false && description like "#{key}"), key).first

change = lambda do |task, fields|
  reply = call("PATCH", "#{server}/api/v2/tasks/#{task["id"]}", fields, type: "application/merge-patch+json")
  give_up("Vikunja did not take the change") unless reply.is_a?(Hash) && reply["id"] == task["id"]
end

if creates
  if open.nil?
    created = call("PUT", tasks_of_project, {title: text[0, 250], description: "<p>#{html(text)}</p>#{mark(event, key)}"}, success: 201)
    give_up("Vikunja did not make the task") unless created.is_a?(Hash) && created["id"].is_a?(Integer)
  else
    # One open task for each service and kind. The newest news is its title.
    fields = {description: "#{open["description"]}<p>#{html(text)}</p>#{mark(event, key)}"}
    fields[:title] = text[0, 250] if instant(event["time"]) >= instant(newest(open).first)
    change.call(open, fields)
  end
  finish
end

# An end without a task, or one that is older than the task, is not about it.
finish if open.nil? || instant(event["time"]) < instant(newest(open).first)

# An end of a waiting update is about its version: the same one, or for an install a later one.
unless type == "updates.resumed"
  wanted, got = version(newest(open).last), version(event["data"]["to"])
  over = wanted && got && ((type == "update.installed") ? (got <=> wanted) >= 0 : got == wanted)
  finish unless over
end

said_so = (type == "update.skipped") ? "You skipped this version. " : ""
comments = "#{server}/api/v1/tasks/#{open["id"]}/comments"
note = "<p>#{said_so}#{html(text)}</p><p>Belay event:#{event["id"]};</p>"
said = list("#{comments}?order_by=desc").any? { |comment| comment["comment"].to_s.include?("event:#{event["id"]};") }
call("PUT", comments, {comment: note}, success: 201) unless said

change.call(open, {done: true}) if %w[update.installed update.skipped updates.resumed].include?(type)
finish
