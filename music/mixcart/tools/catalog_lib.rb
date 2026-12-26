# frozen_string_literal: true

Song = Struct.new(
  :slug,
  :source,
  :xm,
  :instruments,
  :song_asm,
  :main_asm,
  :source_assembler,
  :xm_speed,
  :prefix,
  :title,
  :quiet_tail,
  :visualizer_bank,
  :visualizer_init,
  :visualizer_update,
  :visualizer_teardown,
  :diff_args,
  keyword_init: true
)

module CatalogLib
  module_function

  def load_manifest(path, selection = nil)
    vars = {}
    logical_manifest_lines(path).each do |line|
      next if line.empty?

      match = line.match(/\A([A-Za-z0-9_-]+)\s*(?::=|\?=|=)\s*(.*)\z/)
      raise "invalid manifest line: #{line}" unless match

      vars[match[1]] = match[2].strip
    end

    slugs = fetch(vars, "SONGS", "manifest").split(/\s+/)
    slugs.concat(vars.fetch("EXTRA_SONGS", "").split) if selection
    catalog = slugs.map do |slug|
      Song.new(
        slug: slug,
        source: fetch(vars, "#{slug}_SOURCE", slug),
        xm: fetch(vars, "#{slug}_XM", slug),
        instruments: fetch(vars, "#{slug}_INSTRUMENTS", slug),
        song_asm: fetch(vars, "#{slug}_SONG_ASM", slug),
        main_asm: fetch(vars, "#{slug}_MAIN_ASM", slug),
        source_assembler: vars.fetch("#{slug}_SOURCE_ASSEMBLER", "rgbasm"),
        xm_speed: vars.fetch("#{slug}_XM_SPEED", "0") == "1",
        prefix: fetch(vars, "#{slug}_PREFIX", slug),
        quiet_tail: vars["#{slug}_QUIET_TAIL"],
        title: fetch(vars, "#{slug}_TITLE", slug),
        visualizer_bank: Integer(vars.fetch("#{slug}_VISUALIZER_BANK", "0"), 10),
        visualizer_init: vars.fetch("#{slug}_VISUALIZER_INIT", "GenericVisualizerInit"),
        visualizer_update: vars.fetch("#{slug}_VISUALIZER_UPDATE", "GenericVisualizerUpdate"),
        visualizer_teardown: vars.fetch("#{slug}_VISUALIZER_TEARDOWN", "GenericVisualizerTeardown"),
        diff_args: vars.fetch("#{slug}_DIFF_ARGS", "")
      )
    end
    selection ? select_songs(catalog, selection) : catalog
  end

  def select_songs(catalog, slugs)
    raise "empty playlist" if slugs.empty?
    raise "duplicate project in playlist" if slugs.uniq.size != slugs.size

    by_slug = catalog.to_h { |song| [song.slug, song] }
    raise "duplicate project in manifest" if by_slug.size != catalog.size

    slugs.map { |slug| by_slug.fetch(slug) { raise "unknown project: #{slug}" } }
  end

  def rom_songs(path)
    load_manifest(path, ENV["MIXCART_ROM_SONGS"]&.split)
  end

  def logical_manifest_lines(path)
    lines = []
    pending = +""
    File.readlines(path).each do |line|
      line = line.sub(/#.*/, "").rstrip
      next if line.empty? && pending.empty?

      if line.end_with?("\\")
        pending << line.delete_suffix("\\").rstrip << " "
        next
      end

      lines << (pending << line.strip).strip
      pending = +""
    end
    raise "unterminated manifest continuation: #{path}" unless pending.empty?

    lines
  end

  def fetch(vars, key, context)
    value = vars[key]
    raise "missing #{key} for #{context}" if value.nil? || value.empty?

    value
  end
end
