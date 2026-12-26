# frozen_string_literal: true

# xm2gb adds one tick to the XM header speed. D-Pad Hero and its standalone
# ROMs subtract it in StartSong. Mixed players use the speed as stored, so
# adjust only their private copies, leaving order and pattern commands alone.
module XMSpeed
  def self.apply(path, prefix)
    lines = File.readlines(path)
    index = lines.index { |line| line.strip == "#{prefix}_song:" }
    raise "Missing song header in #{path}" unless index

    4.times do |channel|
      row = index + 1 + channel
      line = lines.fetch(row).strip
      next if line == "db $FF"

      match = /\Adb (\d+),(\d+)\z/.match(line)
      raise "Unexpected track header in #{path}: #{line}" unless match && match[2].to_i > 1

      lines[row] = "db #{match[1]},#{match[2].to_i - 1}\n"
    end
    File.write(path, lines.join)
  end
end

XMSpeed.apply(*ARGV) if $PROGRAM_NAME == __FILE__
