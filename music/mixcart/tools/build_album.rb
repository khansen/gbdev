# frozen_string_literal: true

require_relative "catalog_lib"
require_relative "../../../lib/gb/tools/build_gbs"

verify = ARGV.delete("--verify")
output, manifest = ARGV
catalog = CatalogLib.load_manifest(manifest)
# The ROM playlist never changes the GBS selection.
slugs = ENV.key?("GBS_SONGS") ? ENV.fetch("GBS_SONGS").split : catalog.map(&:slug)
songs = CatalogLib.select_songs(catalog, slugs)
if verify
  verifier = File.join(GBS::LIB, "tools", "verify_gbs.py")
  exec("python3", "-B", verifier, output, *songs.map(&:source))
end

GBS.build(output, songs)
