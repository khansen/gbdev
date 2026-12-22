# frozen_string_literal: true

require "json"

module Credits
  PROJECTS = JSON.parse(File.read(File.expand_path("../credits.json", __dir__))).freeze

  module_function

  # Resolve the source directory, even when a playlist aliases its slug.
  def project(source)
    File.basename(File.expand_path(source))
  end

  def names(source)
    key = project(source)
    names = PROJECTS.fetch(key).fetch("credits")
    unless names.is_a?(Array) && !names.empty? &&
           names.all? { |s| s.is_a?(String) && s.match?(/\A[ -~]+\z/) && !s.strip.empty? }
      raise "#{key}: expected nonblank printable ASCII artist names"
    end
    names
  end

  # GBS v1 has one 32-byte artist field for the whole file. As with the
  # NES exports, give the originals priority over the arrangement credit.
  def gbs_artist(songs)
    if songs.size == 1
      source = songs.first.source
      key = project(source)
      return "Kent Hansen" unless PROJECTS.key?(key)

      artist = PROJECTS.fetch(key).fetch("artist", names(source).join(", "))
      unless artist.is_a?(String) && artist.match?(/\A[ -~]{1,32}\z/) && !artist.strip.empty?
        raise "#{key}: supply a GBS artist byline of 1-32 printable ASCII bytes"
      end
    else
      artist = "Various Artists"
    end
    [" / arr. Kent Hansen", " / arr. K.Hansen"].each do |suffix|
      return artist + suffix if artist.bytesize + suffix.bytesize <= 32
    end
    artist
  end
end
