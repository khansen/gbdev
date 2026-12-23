# frozen_string_literal: true

require_relative "check_xm2gb"
require "tempfile"

# xm2gb emits RGBDS directives. Both WLA-GB demos still assemble .db and .dw.
converter, xm, instruments, output = ARGV
XM2GB.check(converter)
generated, status = Open3.capture2(converter, "--instruments-map=#{instruments}", xm)
abort "#{converter} failed" unless status.success?

Tempfile.create([".song-", ".inc"], File.dirname(output)) do |file|
  file.write(generated.gsub(/^([ \t]*)(db|dw)\b/i, "\\1.\\2"))
  file.chmod(0o644)
  file.close
  File.rename(file.path, output)
end
