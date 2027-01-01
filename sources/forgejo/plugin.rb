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

ask = JSON.parse($stdin.gets)
server, repo = ask["settings"].values_at("server", "repo")
token = ask["secrets"]["token"] # a stand-in; Belay puts the real one into the header

url = "#{server}/api/v1/repos/#{repo}/releases?limit=30&draft=false&pre-release=false"
reply = fetch(url, headers: token ? {"Authorization" => "token #{token}"} : {})
case reply["status"]
when 200 then nil
when 401, 403 then give_up("#{server} does not let us read #{repo}. Is the token right?", again: false)
when 404 then give_up("there is no repository #{repo} on #{server}, or it needs a token", again: false)
else give_up("#{server} did not answer properly: #{reply["status"] || reply["error"]["message"]}")
end

releases = begin
  JSON.parse(reply["body"])
rescue JSON::ParserError
  nil
end
give_up("#{server} sent something that is not a list of releases") unless releases.is_a?(Array) && releases.all?(Hash)

versions = releases.reject { it["draft"] || it["prerelease"] }.filter_map do |release|
  # v1.25.0 and wiki-1.25.0 are releases; 1.25.0-rc1 and nightly are not.
  version = release["tag_name"].to_s[/\A\D*(\d+(?:\.\d+){1,3})\z/, 1] or next
  {version:, published: release["published_at"], url: release["html_url"], notes: release["body"]}.compact
end
say(answer: {versions: versions.uniq { it[:version] }})
