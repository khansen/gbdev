# frozen_string_literal: true

require "fileutils"
require "tmpdir"
require_relative "credits"
require_relative "check_xm2gb"
require_relative "use_xm_speed"

module GBS
  LIB = File.expand_path("..", __dir__)
  LOAD = 0x400
  HEADER = 0x70
  BANK_SIZE = 0x4000
  Source = Struct.new(:source, :xm, :instruments, :song_asm, :main_asm, :source_assembler, :xm_speed)

  module_function

  def metadata(songs)
    %w[GBS_TITLE GBS_ARTIST GBS_COPYRIGHT].map do |key|
      value = ENV.fetch(key) { key == "GBS_ARTIST" ? Credits.gbs_artist(songs) : "" }.b
      raise "GBS_TITLE cannot be blank" if key == "GBS_TITLE" && value.strip.empty?
      unless value.bytesize <= 32 && value.match?(/\A[ -~]*\z/)
        raise "#{key} must contain at most 32 printable ASCII characters"
      end
      value.ljust(32, "\0")
    end.join
  end

  def run(*cmd, **options)
    # Resolve project-relative overrides before entering the private directory.
    cmd[0] = File.expand_path(cmd.first) if cmd.first.include?("/")
    raise "#{cmd.first} failed" unless system(*cmd, **options)
  end

  def write_sources(dir, songs)
    converter = ENV.fetch("XM2GB", "xm2gb")
    XM2GB.check(converter)
    names = songs.each_with_index.map do |song, index|
      bank = index + 1
      prefix = "track_#{bank}"
      source = File.expand_path(song.source)
      inc = "#{prefix}.inc"
      run(converter, "--label-prefix=#{prefix}",
          "--instruments-map=#{File.join(source, song.instruments)}",
          File.join(source, song.xm), out: File.join(dir, inc), chdir: dir)
      XMSpeed.apply(File.join(dir, inc), prefix) if song.xm_speed
      run(RbConfig.ruby, File.join(__dir__, "generate_song_asm.rb"), prefix, prefix, bank.to_s,
          File.join(source, song.song_asm), File.join(source, song.main_asm),
          inc, "#{prefix}.s", song.source_assembler, chdir: dir)
      prefix
    end
    File.open(File.join(dir, "playlist.inc"), "w") do |file|
      names.each do |name|
        file.puts "db BANK(#{name}_song)", "dw #{name}_song, #{name}_wave_ram"
      end
    end
    File.write(File.join(dir, "songs.inc"), names.map { |name| "INCLUDE \"#{name}.s\"\n" }.join)
  end

  def assemble(dir, count)
    run(ENV.fetch("RGBASM", "rgbasm"), "-I", LIB, "-o", "gbs.o", File.join(LIB, "gbs.s"), chdir: dir)
    run(ENV.fetch("RGBLINK", "rgblink"), "-o", "image.bin", "gbs.o", chdir: dir)
    image = File.binread(File.join(dir, "image.bin"))
    # SongsEnd is the first free CPU address in the last switchable bank.
    last = image.unpack1("v")
    raise "invalid final bank" unless last && last.between?(BANK_SIZE + 1, 2 * BANK_SIZE)

    stop = (count - 1) * BANK_SIZE + last
    data = image.byteslice((LOAD - HEADER)...stop)
    unless image.size == (count + 1) * BANK_SIZE &&
           data.start_with?("GBS\x01") && data.getbyte(4) == count
      raise "invalid linked GBS layout"
    end
    data
  end

  def build(output, songs)
    # Common GBS players mask bank writes to five bits.
    raise "expected 1..31 songs" unless songs.size.between?(1, 31)

    fields = metadata(songs)
    parent = File.dirname(output)
    FileUtils.mkdir_p(parent)
    Dir.mktmpdir(".gbs-", parent) do |dir|
      File.binwrite(File.join(dir, "metadata.bin"), fields)
      write_sources(dir, songs)
      bytes = assemble(dir, songs.size)
      stat = File.lstat(output) if File.exist?(output) || File.symlink?(output)
      raise "refusing non-regular file #{output}" if stat && !stat.file?
      next if stat && File.binread(output) == bytes

      tmp = File.join(dir, "out.gbs")
      File.binwrite(tmp, bytes)
      File.chmod(stat.mode & 0o777, tmp) if stat
      File.rename(tmp, output)
    end
  end
end

if $PROGRAM_NAME == __FILE__
  xm_speed = ARGV.delete("--xm-speed")
  output, xm, assembler = ARGV
  song = GBS::Source.new(".", xm, "instruments.txt", "song.s", "main.s", assembler, xm_speed)
  GBS.build(output, [song])
end
