# frozen_string_literal: true

require_relative "catalog_lib"

# Make needs the selected slugs before it can construct its dependency graph.
# Print only known slugs, and only after validating the entire selection.
manifest, mode, value = ARGV
begin
  slugs = case mode
          when "SONGS"
            value.split
          when "PLAYLIST"
            File.readlines(value, chomp: true).map(&:strip).reject(&:empty?)
          else
            raise "unknown playlist option #{mode}"
          end
  songs = CatalogLib.select_songs(CatalogLib.load_manifest(manifest), slugs)
  puts songs.map(&:slug).join(" ")
rescue StandardError => e
  abort e.message
end
