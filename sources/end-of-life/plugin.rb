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

def give_up(message, again: true)
  say(error: {message:, retry: again})
  exit
end

# What endoflife.date says about its products.
module Site
  API = "https://endoflife.date/api/v1"

  class << self
    # The "result" of an answer, or nil when there is no such page.
    def read(path)
      reply = fetch("#{API}/#{path}")
      status = reply["status"]
      return if status == 404
      give_up("endoflife.date wants no more requests for now. Belay asks again later") if status == 429
      give_up("endoflife.date did not answer properly: #{status || reply["error"]["message"]}") unless status == 200

      JSON.parse(reply["body"]).fetch("result")
    rescue JSON::ParserError, KeyError, NoMethodError, TypeError
      give_up("endoflife.date sent something that Belay's end-of-life plugin cannot read")
    end

    def product(name) = read("products/#{URI.encode_uri_component(name)}")
  end
end

# An image name such as "docker.io/library/postgres", and the names that endoflife.date has for it.
class Image
  HUB = "docker.io"

  def initialize(name)
    parts = name.split("/")
    @registry = (parts.size > 1 && parts.first.match?(/[.:]|\Alocalhost\z/)) ? parts.shift : HUB
    parts.unshift("library") if @registry == HUB && parts.size == 1
    @name = parts.pop.to_s
    @space = parts.join("/")
  end

  # Most images are called like their product, which takes one small request. Only an image for which that
  # is not sure needs the list of all identifiers.
  def product
    guessed = Site.product(@name) if @name.match?(/\A[a-z0-9][a-z0-9._-]*\z/)
    return guessed if guessed && this?(guessed)

    found = listed
    found && Site.product(found)
  end

  private

  def identifiers
    return ["pkg:docker/#{@space}/#{@name}"] if @registry == HUB

    ["pkg:oci/#{@name}?repository_url=#{[@registry, @space].reject(&:empty?).join("/")}"]
  end

  # Is the product of the same name really what is in this image?
  def this?(product)
    return true if @registry == HUB && @space == "library"
    return true if @space == product["name"]

    known = product["identifiers"].to_a.map { it["id"] }
    known.intersect?(identifiers + ["pkg:github/#{@space}/#{@name}"])
  end

  def listed
    list = Site.read("identifiers/purl/") or give_up("endoflife.date has no list of identifiers any more. Is there a newer end-of-life plugin?")
    list.find { identifiers.include?(it["identifier"]) }&.dig("product", "name")
  end
end

# The lines of one product that have a last day, each as one warning.
class Lines
  NUMBERS = /\A\d+(\.\d+){0,3}\z/

  def initialize(product)
    @id = product.fetch("name")
    @label = product.fetch("label")
    @url = product.dig("links", "html")
    @releases = product.fetch("releases")
    @names = @releases.map { it.fetch("name") }.grep(NUMBERS)
  end

  def warnings
    @releases.filter_map { warning(it.fetch("name"), it["eolFrom"]) }.first(300)
  end

  private

  def warning(name, day)
    return unless day.is_a?(String) && name.match?(NUMBERS)

    {id: "eol-#{@id}-#{name}", kind: "end_of_life", title: "#{@label} #{name} gets no more updates after #{day}",
     url: @url, affected: ranges(name), on: day}.compact
  end

  # "3.5" ends before "3.6". Where a product also has "9.6" beside "9", the line "9" leaves exactly that
  # line out, so it needs a range before it and one after it.
  def ranges(name)
    from = name
    found = inner(name).filter_map do |child|
      piece = (">= #{from}, < #{child}" if before?(from, child))
      from = after(child)
      piece
    end
    found << ">= #{from}, < #{after(name)}" if before?(from, after(name))
    return [">= #{name}, < #{after(name)}"] if found.empty?

    (found.size > 20) ? ["unknown"] : found # Belay reads 20 ranges for one warning
  end

  def inner(name)
    @names.select { it.start_with?("#{name}.") }.sort_by { Gem::Version.new(it) }
  end

  def before?(one, other) = Gem::Version.new(one) < Gem::Version.new(other)

  def after(name)
    parts = name.split(".")
    parts[-1] = parts.last.succ
    parts.join(".")
  end
end

ask = JSON.parse($stdin.gets)
image, written = ask["settings"].values_at("image", "product").map { it.to_s.strip }

begin
  product = if !written.empty?
    Site.product(written.downcase) or give_up("endoflife.date has no product #{written}. Take the name from the address of its page there, such as postgresql", again: false)
  elsif !image.empty?
    Image.new(image).product
  end
  say(answer: {warnings: product ? Lines.new(product).warnings : []})
rescue KeyError, NoMethodError, TypeError, ArgumentError
  give_up("endoflife.date sent something that Belay's end-of-life plugin cannot read")
end
