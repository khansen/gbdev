# frozen_string_literal: true

require_relative "catalog_lib"
require_relative "../../../lib/gb/tools/build_gbs"

verify = ARGV.delete("--verify")
output, manifest = ARGV
songs = CatalogLib.load_manifest(manifest, ENV["GBS_SONGS"]&.split)
if verify
  verifier = File.join(GBS::LIB, "tools", "verify_gbs.py")
  exec("python3", "-B", verifier, output, *songs.map(&:source))
end

GBS.build(output, songs)
