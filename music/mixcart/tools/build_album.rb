# frozen_string_literal: true

require_relative "catalog_lib"
require_relative "../../../lib/gb/tools/build_gbs"

verify = ARGV.delete("--verify")
output, manifest = ARGV
catalog = CatalogLib.load_manifest(manifest)
by_slug = catalog.to_h { |song| [song.slug, song] }
abort "duplicate project in #{manifest}" if by_slug.size != catalog.size

# Use the requested order. Each selected song gets a consecutive GBS bank
# regardless of its original cartridge bank or the Album duration setting.
slugs = ENV.fetch("GBS_SONGS").split
abort "duplicate project in GBS_SONGS" if slugs.uniq.size != slugs.size
songs = slugs.map do |slug|
  by_slug.fetch(slug) { abort "unknown project: #{slug}" }
end
if verify
  verifier = File.join(GBS::LIB, "tools", "verify_gbs.py")
  exec("python3", "-B", verifier, output, *songs.map(&:source))
end

GBS.build(output, songs)
