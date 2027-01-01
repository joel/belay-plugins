# frozen_string_literal: true

require "json"
require "time"
require "uri"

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

# One annotation that Grafana already has.
Mark = Struct.new(:id, :time, :time_end, :tags) do
  def self.of(json)
    new(Integer(json.fetch("id")), Integer(json.fetch("time")), json["timeEnd"].to_i, Array(json.fetch("tags")))
  end

  def about?(event)
    tags.include?("belay-event:#{event}")
  end

  def latest
    [time, time_end].max
  end

  def open?
    tags.include?("result:started")
  end
end

# The annotations of Grafana, which are all that is remembered from one event to the next.
class Grafana
  def initialize(server, dashboard, token)
    @server = server
    @dashboard = dashboard
    @headers = {"Authorization" => "Bearer #{token}", "Content-Type" => "application/json"}
  end

  def marks(service)
    query = [["type", "annotation"], ["limit", "100"], ["tags", "belay"], ["tags", "service:#{service}"]]
    query << ["dashboardUID", @dashboard] if @dashboard
    body = ask("GET", "/api/annotations?#{query.map { |name, value| "#{name}=#{URI.encode_uri_component(value)}" }.join("&")}")
    give_up(not_grafana) unless body.is_a?(Array)
    body.map { |one| Mark.of(one) }
  rescue KeyError, TypeError, ArgumentError, NoMethodError
    give_up(not_grafana)
  end

  def add(mark)
    mark = mark.merge(dashboardUID: @dashboard) if @dashboard
    confirm(ask("POST", "/api/annotations", mark), "id")
  end

  def change(id, fields)
    confirm(ask("PATCH", "/api/annotations/#{id}", fields), "message")
  end

  private

  def confirm(body, field)
    give_up(not_grafana) unless body.is_a?(Hash) && body[field]
  end

  def ask(method, path, body = nil)
    more = body ? {body: JSON.generate(body)} : {}
    reply = fetch("#{@server}#{path}", method:, headers: @headers, **more)
    case reply["status"]
    when 200 then JSON.parse(reply["body"])
    when 401 then give_up("Grafana does not accept the token. Make a new one for the service account, and write it into the file of the secret")
    when 403 then give_up(forbidden)
    else give_up("Grafana did not take the mark: #{reply["status"] || reply["error"]["message"]}#{unknown_dashboard}")
    end
  rescue JSON::ParserError
    give_up(not_grafana)
  end

  def forbidden
    return "The token may not write annotations. Without 'dashboard', its service account needs the role Editor" unless @dashboard

    "The token may not write on the dashboard #{@dashboard.inspect}. Give its service account the permission Edit on it, and check the UID"
  end

  def unknown_dashboard
    @dashboard ? ". Is there a dashboard with the UID #{@dashboard.inspect}?" : ""
  end

  def not_grafana
    "#{@server} did not answer like Grafana. Is 'server' the address of Grafana itself, with https:// if it uses that?"
  end
end

# A start and its end further apart than this are not taken for one update.
LONGEST_UPDATE = 6 * 60 * 60 * 1000

ask = JSON.parse($stdin.gets)
event = ask["event"]
server, dashboard = ask["settings"].values_at("server", "dashboard")
grafana = Grafana.new(server, dashboard, ask["secrets"]["token"])

# The time of the event, not of its arrival: it can be days late.
at = (Time.iso8601(event["time"]).to_r * 1000).to_i
service = event["subject"] || "belay"
result = event["type"].split(".").last
text = event["data"]["text"]
own = "belay-event:#{event["id"]}"

marks = grafana.marks(service)
# It came before, and what it said is there already.
if marks.any? { |mark| mark.about?(event["id"]) }
  say(answer: {})
  exit
end

# Only the latest mark of this service before the end can be its start. If another end is in between, this one's start
# is missing or late, and a region would claim a time that nobody measured.
ends = %w[installed caught refused halted].include?(result)
start = marks.select { |mark| mark.latest <= at }.max_by(&:latest) if ends

if start&.open? && at - start.time <= LONGEST_UPDATE
  kept = start.tags.grep(/\Abelay-event:/)
  grafana.change(start.id, {timeEnd: at, text:, tags: ["belay", "service:#{service}", "result:#{result}", *kept, own]})
else
  grafana.add({time: at, text:, tags: ["belay", "service:#{service}", "result:#{result}", own]})
end
say(answer: {})
