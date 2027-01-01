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

# The packages of one advisory that are about the server. What nobody can tell stays in.
class Packages
  # Apps for a phone or a desk, command line tools and build actions have versions of their own.
  CLIENT = /\b(android|ios|mobile|desktop|companion|cli)\b/i
  # Holes in the Go toolchain are counted in Go's versions, not in the server's.
  TOOLCHAIN = /\A(go|golang|the go programming language|golang\.org\/x\/.*)\z/i

  def initialize(repo, only, others)
    @repo = repo
    @only = list(only)
    @others = list(others)
  end

  def server?(entry)
    ecosystem, name = entry["package"].to_h.values_at("ecosystem", "name").map { it.to_s.strip }
    return true if name.empty? && ecosystem != "actions"
    return false if match?(@others, name)
    return match?(@only, name) if @only.any?

    ecosystem != "actions" && !name.match?(TOOLCHAIN) && !client?(name) && !client?(ecosystem)
  end

  private

  # A repository that is itself a desktop app must not lose its own advisories.
  def client?(text) = text.scan(CLIENT).flatten.any? { !@repo.downcase.include?(it.downcase) }

  def list(text) = text.to_s.split(",").map(&:strip).reject(&:empty?)

  def match?(patterns, name) = patterns.any? { File.fnmatch?(it, name, File::FNM_CASEFOLD) }
end

# The version ranges of one entry, changed only where the meaning stays the same.
class Ranges
  ENDING = /(?:-[0-9A-Za-z.]+|[ab]\d+)?/ # such as -rc.1, or b12 as Python writes it
  PLAIN = /\A(?:>=|=)?\s*v?(\d+(?:\.\d+){0,3})#{ENDING}\z/
  ONLY_A_START = /\A>=?\s*v?(\d+(?:\.\d+){0,3})#{ENDING}\z/

  # Belay reads no "-ea". For a version that it can compare, ">= 3.7.0-ea.1" is ">= 3.7.0".
  EARLY_START = /\A(>=\s*v?\d+(?:\.\d+){0,3})-ea\.\d+(?=\s*,\s*<=?\s*v?\d+(?:\.\d+){0,3}\z)/
  THROUGH = /\A(v?\d[0-9A-Za-z.-]*) through (v?\d[0-9A-Za-z.-]*)\z/

  def initialize(entry)
    @written = entry["vulnerable_version_range"].to_s.strip
    @patched = entry["patched_versions"].to_s.split(",").map(&:strip).reject(&:empty?)
  end

  def affected
    return ["unknown"] if @written.empty?

    @written.gsub("≤", "<=").gsub("≥", ">=").split("||").map(&:strip).reject(&:empty?).map { closed(spelled(it)) }
  end

  # Only what looks like a version, and no commit or "main@…".
  def fixed = @patched.grep(/\d+\.\d+/).grep_v(/@/)

  # Nobody says where this ends. Then the repair of another package must not count for it.
  def open? = fixed.empty? && !@written.match?(/<|≤|\s(?:-|to|through)\s/)

  private

  def spelled(range) = range.sub(THROUGH, '\1 - \2').sub(EARLY_START, '\1')

  # ">= 10.0.0" with "patched in 10.0.3" would otherwise mean every version to come.
  def closed(range)
    start = range[ONLY_A_START, 1] or return range
    numbers = @patched.map { it[PLAIN, 1] }
    return range if numbers.empty? || numbers.any?(&:nil?)

    last = numbers.max_by { order(it) }
    ((order(last) <=> order(start)) == 1) ? "#{range}, < #{last}" : range
  end

  def order(number) = number.split(".").map(&:to_i).fill(0, number.count(".") + 1, 3 - number.count("."))
end

# One warning for one advisory, or nothing when it is about something else.
class Advice
  SEVERITIES = %w[low medium high critical].freeze

  def initialize(advisory, packages)
    @advisory = advisory
    all = advisory["vulnerabilities"].to_a
    @entries = all.select { packages.server?(it) }
    @elsewhere = all.any? && @entries.empty?
  end

  def to_h
    return if @elsewhere || @advisory["withdrawn_at"]

    ranges = @entries.map { Ranges.new(it) }
    affected = ranges.flat_map(&:affected).uniq
    # Belay reads 20 ranges for one warning. Leaving some out would look like "not affected".
    affected = ["unknown"] if affected.size > 20
    fixed = ranges.any?(&:open?) ? [] : ranges.flat_map(&:fixed).uniq
    names = @entries.filter_map { it.dig("package", "name").to_s.strip }.reject(&:empty?).uniq
    severity = @advisory["severity"]
    {id: @advisory.fetch("ghsa_id"), kind: "security", severity: (severity if SEVERITIES.include?(severity)),
     title: title, url: @advisory["html_url"], published: @advisory["published_at"],
     package: (names.join(", ") unless names.empty?), affected: affected.empty? ? ["unknown"] : affected,
     fixed: (fixed unless fixed.empty?)}.compact
  end

  private

  def title
    text = @advisory["summary"].to_s.strip
    text.empty? ? "Security advisory #{@advisory["ghsa_id"]}" : text
  end
end

# The published advisories of one repository, newest first, page by page.
class Advisories
  API = "https://api.github.com/"
  MOST = 300
  PAGES = 8 # a token-less address has 60 requests an hour
  NEXT = %r{<(https://api\.github\.com/[^>]*)>;\s*rel="next"}

  def initialize(repo, token)
    @repo = repo
    @headers = {"Accept" => "application/vnd.github+json", "User-Agent" => "belay-github-advisories", "X-GitHub-Api-Version" => "2022-11-28"}
    @headers["Authorization"] = "Bearer #{token}" if token
    @token = token
  end

  def warnings(packages)
    url = "#{API}repos/#{@repo}/security-advisories?state=published&sort=published&direction=desc&per_page=100"
    found = []
    PAGES.times do
      reply = fetch(url, headers: @headers)
      found += read(reply).filter_map { Advice.new(it, packages).to_h }
      url = reply["headers"].to_h["link"].to_s[NEXT, 1]
      break if url.nil? || found.size >= MOST
    end
    found.first(MOST)
  end

  private

  def read(reply)
    check(reply)
    list = JSON.parse(reply["body"])
    raise TypeError unless list.is_a?(Array) && list.all?(Hash)

    list.select { it["state"].nil? || it["state"] == "published" }
  rescue JSON::ParserError, TypeError
    give_up("GitHub sent something that is not a list of advisories")
  end

  def check(reply)
    status = reply["status"]
    return if status == 200

    give_up("GitHub does not accept the token. Make a new one, or remove it from belay.yml", again: false) if status == 401
    give_up("there is no repository #{@repo} on GitHub, or it is private. Write owner/repository as in its address", again: false) if status == 404
    give_up(limit_message) if status == 429 || (status == 403 && reply["headers"].to_h["x-ratelimit-remaining"] == "0")
    give_up("GitHub did not answer properly: #{status || reply["error"]["message"]}")
  end

  def limit_message
    return "GitHub wants no more requests for now. Belay asks again later" if @token

    "GitHub allows 60 requests an hour without a token, and they are used up. Add a token for github-advisories in belay.yml"
  end
end

ask = JSON.parse($stdin.gets)
repo, only, others = ask["settings"].values_at("repo", "packages", "other_packages")
repo = repo.to_s.strip
unless repo.match?(%r{\A[\w.-]+/[\w.-]+\z}) && !repo.end_with?(".git")
  give_up("repo must be owner/repository, such as team/wiki, and not #{repo.inspect}", again: false)
end

begin
  packages = Packages.new(repo.split("/").last, only, others)
  say(answer: {warnings: Advisories.new(repo, ask["secrets"]["token"]).warnings(packages)})
rescue KeyError, NoMethodError, TypeError
  give_up("GitHub sent something that is not a list of advisories")
end
