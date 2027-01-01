# frozen_string_literal: true

require "json"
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

# No answer to the question, which Belay never takes for a yes.
def give_up(message, again: true)
  say(error: {message:, retry: again})
  exit
end

def verdict(state, why = nil)
  say(answer: {state:, why:}.compact)
  exit
end

# What Prometheus writes for the numbers that Float() does not read.
SPECIAL = {"NaN" => Float::NAN, "+Inf" => Float::INFINITY, "Inf" => Float::INFINITY, "-Inf" => -Float::INFINITY}.freeze

# One series of the result: its labels, and its value as a number.
Series = Struct.new(:labels, :number) do
  def self.of(labels, text)
    new(labels.except("__name__"), SPECIAL.fetch(text) { Float(text) })
  end

  def name
    labels.empty? ? "" : " for {#{labels.map { |key, value| "#{key}=#{value.inspect}" }.join(", ")}}"
  end

  def shown
    (number.finite? && number == number.to_i) ? number.to_i.to_s : number.to_s
  end
end

# What the owner wants of every value, such as "< 0.01".
class Condition
  FORM = /\A\s*(<=|>=|==|!=|<|>)\s*(-?\d+(?:\.\d+)?(?:e-?\d+)?)\s*\z/i

  def initialize(text)
    @text = text.strip
    @operator, limit = FORM.match(text)&.captures
    @limit = Float(limit) if limit
  end

  def readable?
    !@operator.nil?
  end

  def holds?(number)
    number.public_send(@operator, @limit)
  end

  def to_s
    @text
  end
end

# "up == 1" drops the series that are not 1, and what is left would pass. A comparison inside brackets, as in
# count(up == 1), counts something on purpose.
def filters?(query)
  rest = query.gsub(/"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|`[^`]*`/, "").gsub(/\{[^}]*\}/, "")
  nil while rest.gsub!(/\([^()]*\)/, "")
  rest.match?(/(==|!=|<=|>=|<|>)(?!=|\s*bool\b)/)
end

def series_in(body)
  data = JSON.parse(body).fetch("data")
  case data.fetch("resultType")
  when "vector" then data.fetch("result").map { |one| Series.of(one.fetch("metric"), one.fetch("value").fetch(1)) }
  when "scalar" then [Series.of({}, data.fetch("result").fetch(1))]
  else give_up("the query gives a #{data["resultType"]}, and it must give numbers of one moment. Remove a range such as [5m] at its end", again: false)
  end
rescue JSON::ParserError, IndexError, NoMethodError, TypeError, ArgumentError
  give_up("the server did not answer like Prometheus. Is 'server' the address of Prometheus itself?")
end

def complaint_of(body)
  JSON.parse(body)["error"]
rescue JSON::ParserError, TypeError, NoMethodError
  nil
end

ask = JSON.parse($stdin.gets)

# A condition that has nothing to do with the new version may hold an update back, and must never take a good one back.
verdict("ok") if ask["settings"]["moments"] == "before" && ask["moment"] == "after"

server, query, must, otherwise = ask["settings"].values_at("server", "query", "must", "otherwise")
condition = Condition.new(must)
give_up("'must' is #{must.inspect}. Write a comparison and a number, such as \"< 0.01\" or \"== 1\"", again: false) unless condition.readable?

give_up("'query' compares, which hides the numbers that are wrong. Move the comparison into 'must': #{query}", again: false) if filters?(query)

# %20 and not "+", which is how Belay wants spaces.
url = "#{server}/api/v1/query?query=#{URI.encode_uri_component(query)}"
login = ask["secrets"]["authorization"]
reply = fetch(url, headers: login ? {"Authorization" => login} : {})

case reply["status"]
when 200 then nil
when 401, 403
  give_up(login ? "Prometheus does not accept the login. The secret 'authorization' must hold the whole header, such as \"Basic …\" or \"Bearer …\"" : "Prometheus wants a login. Give the secret 'authorization'", again: false)
when 400, 422 then give_up("Prometheus cannot run the query: #{complaint_of(reply["body"]) || "no reason given"}", again: false)
when 404 then give_up("#{server} has no /api/v1/query. Is 'server' the address of Prometheus itself?", again: false)
else give_up("Prometheus at #{server} did not answer: #{reply["status"] || reply["error"]["message"]}")
end

series = series_in(reply["body"])
verdict("wait", "Prometheus has no data for #{query}") if series.empty?

missing = series.find { |one| one.number.nan? }
verdict("wait", "no number (NaN)#{missing.name}, such as nothing divided by nothing: #{query}") if missing

wrong = series.reject { |one| condition.holds?(one.number) }
verdict("ok") if wrong.empty?

more = (wrong.size > 1) ? " (and #{wrong.size - 1} more)" : ""
# The query comes last: Belay cuts a long sentence.
verdict(otherwise, "it is #{wrong.first.shown}#{wrong.first.name}#{more}, and it must be #{condition}: #{query}")
