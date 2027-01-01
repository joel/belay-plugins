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

ask = JSON.parse($stdin.gets)
package, channel = ask["settings"].values_at("package", "channel")

# The channels alone are a few lines. Everything about a package can be many megabytes.
reply = fetch("https://registry.npmjs.org/-/package/#{URI.encode_uri_component(package)}/dist-tags")
give_up("npm has no package called #{package}", again: false) if reply["status"] == 404
give_up("npm did not answer properly: #{reply["status"] || reply["error"]["message"]}") unless reply["status"] == 200

channels = begin
  JSON.parse(reply["body"])
rescue JSON::ParserError
  nil
end
give_up("npm sent something that is not a list of channels") unless channels.is_a?(Hash) && channels.any?

version = channels[channel]
give_up("#{package} has no channel #{channel}. It has: #{channels.keys.first(20).join(", ")}", again: false) unless version
give_up("the channel #{channel} of #{package} is at #{version}, and Belay can only compare plain numbers", again: false) unless version.match?(/\A\d+(\.\d+){0,3}\z/)

say(answer: {versions: [{version:, url: "https://www.npmjs.com/package/#{package}/v/#{version}"}]})
