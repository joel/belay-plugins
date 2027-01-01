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

# A setting that says where something is: names and list positions with dots between them. * is every entry.
class Path
  Missing = Class.new(StandardError)

  def initialize(setting, text)
    @setting, @text, @steps = setting, text, text.split(".", -1)
    give_up("#{self} is not a path. Write names with dots between them, such as releases.0.version", again: false) if @steps.any?(&:empty?)
  end

  def to_s = "#{@setting}: #{@text}"

  def every? = @steps.include?("*")

  # All places that the path leads to, each with the name under which the last * found it.
  def all(data) = @steps.each_with_index.reduce([[nil, data]]) { |found, (step, i)| found.flat_map { take(step, i, *it) } }

  def one(data) = all(data).first.last

  private

  def take(step, index, name, data)
    return entries(index, data) if step == "*"
    return [[name, data[step]]] if data.is_a?(Hash) && data.key?(step)
    return [[name, data[step.to_i]]] if data.is_a?(Array) && step.match?(/\A\d+\z/) && step.to_i < data.size

    missing(index, data)
  end

  def entries(index, data)
    case data
    when Hash then data.to_a
    when Array then data.map { [nil, it] }
    else missing(index, data)
    end
  end

  def missing(index, data)
    place = index.zero? ? "the answer" : @steps.first(index).join(".")
    raise Missing, "#{self} finds nothing: #{place} is #{describe(data)}"
  end

  def describe(data)
    case data
    when Hash then data.empty? ? "empty" : "an object with #{data.keys.first(8).join(", ")}"
    when Array then "a list of #{data.size}"
    when nil then "null"
    else data.to_s[0, 40].inspect
    end
  end
end

# Takes the versions out of what the address answered.
class Versions
  NUMBER = /\Av?(\d+(?:\.\d+){0,3})\z/
  DAY = /\A\d{4}-\d\d-\d\d\z/
  TIME = /\A\d{4}-\d\d-\d\d[T ]\d\d:\d\d(:\d\d(\.\d+)?)?(Z|[+-]\d\d:?\d\d)\z/

  def initialize(settings)
    @list, @version, @date, @link = %w[list version date link].map { Path.new(it, settings[it]) if settings[it] }
    starred = [@version, @date, @link].compact.find(&:every?)
    give_up("#{starred}: * is only for list", again: false) if starred
  end

  def from(data)
    entries = entries_of(data)
    found = entries.filter_map { |name, entry| version_of(name, entry) }
    give_up(none_of(entries)) if found.empty?
    check_paths(found)
    found.uniq { it[:version] }.sort_by { Gem::Version.new(it[:version]) }.last(1000).reverse
  end

  private

  def entries_of(data)
    give_up('the answer is a list. Write list: "*" to take every entry', again: false) if !@list && data.is_a?(Array)
    entries = @list ? @list.all(data) : [[nil, data]]
    give_up("#{@list} finds no entries", again: true) if entries.empty?
    if !@list&.every? && entries.first.last.is_a?(Array)
      give_up("#{@list} is a list. Write #{@list.to_s.delete_prefix("list: ")}.* to take every entry", again: false)
    end
    entries
  end

  def version_of(name, entry)
    number = number_of(name, entry) or return
    {version: number, published: time(at(@date, entry)), url: page(at(@link, entry))}.compact
  end

  # Without "version", a name such as 1.2.0 in {"1.2.0": {...}} is the number, and otherwise the entry itself.
  def number_of(name, entry)
    value = if @version then at(@version, entry)
    elsif name&.match?(NUMBER) then name
    else entry
    end
    value.to_s[NUMBER, 1] if value.is_a?(String) || value.is_a?(Integer)
  end

  def at(path, entry)
    path&.one(entry)
  rescue Path::Missing
    nil
  end

  def time(text)
    case text
    when DAY then "#{text}T00:00:00Z"
    when TIME then text.sub(" ", "T")
    end
  end

  def page(text) = (text if text.is_a?(String) && text.match?(%r{\Ahttps?://}))

  # Says what stands in the first entry, so that an owner can correct the path.
  def none_of(entries)
    first = entries.first.last
    found = @version ? @version.one(first) : first
    where = @version ? "at #{@version}" : "without a version setting"
    shown = found.is_a?(Hash) ? "an object with #{found.keys.first(8).join(", ")}" : found.inspect[0, 60]
    "no version that Belay can compare #{where}. The first of #{entries.size} entries has #{shown}"
  rescue Path::Missing => e
    "no version: in the first entry, #{e.message}"
  end

  def check_paths(found)
    give_up("#{@date} finds no date such as 2027-01-31 or 2027-01-31T12:00:00Z. Correct it, or leave it out", again: false) if @date && found.none? { it[:published] }
    give_up("#{@link} finds no address that starts with https://. Correct it, or leave it out", again: false) if @link && found.none? { it[:url] }
  end
end

# Takes the one version that runs.
class Running
  # 1.22.0+build and 7.16.2 (stable) run 1.22.0 and 7.16.2. 2.0.0-rc1 is not 2.0.0.
  NUMBER = /\Av?(\d+(?:\.\d+){0,3})(?:\+[\w.-]+| \(.*\))?\z/

  def initialize(settings)
    give_up("say where the number is, with number: such as number: version", again: false) unless settings["number"]
    @path = Path.new("number", settings["number"])
    give_up("#{@path}: * is only for list", again: false) if @path.every?
  end

  def from(data)
    value = @path.one(data)
    number = value.to_s[NUMBER, 1] if value.is_a?(String) || value.is_a?(Integer)
    number or give_up("#{@path} is #{value.inspect[0, 60]}, not a version such as 1.2.3")
  end
end

def read(address)
  reply = fetch(address, headers: {"Accept" => "application/json"})
  case reply["status"]
  when 200 then parse(address, reply["body"])
  when 301, 302, 303, 307, 308 then give_up("#{address} sends us somewhere else. Write the address where it ends up", again: false)
  when 401, 403 then give_up("#{address} does not let us in. This plugin sends no login, so the address must be open", again: false)
  when 404 then give_up("there is nothing at #{address}. Check address", again: false)
  when nil then give_up("no answer from #{address}: #{reply["error"]["message"]}", again: reply["error"]["code"] != "not_allowed")
  else give_up("#{address} did not answer properly: #{reply["status"]}")
  end
end

# decimal_class keeps 1.10 as it is written; as a number it would become 1.1.
def parse(address, body)
  JSON.parse(body.delete_prefix("\uFEFF"), decimal_class: String)
rescue JSON::ParserError
  give_up("#{address} answers with something that is not JSON")
end

ask = JSON.parse($stdin.gets)
settings = ask["settings"]
# Built before the request, so that a wrong setting costs none.
reader = ((ask["ask"] == "running") ? Running : Versions).new(settings)
data = read(settings["address"])

begin
  say(answer: (ask["ask"] == "running") ? {version: reader.from(data)} : {versions: reader.from(data)})
rescue Path::Missing => e
  give_up(e.message)
end
