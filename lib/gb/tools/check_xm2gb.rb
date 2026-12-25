# frozen_string_literal: true

require "open3"

module XM2GB
  def self.check(*command)
    version, status = Open3.capture2(*command, "--version")
    match = version.match(/\Axm2gb (\d+)\.(\d+)\.(\d+)\s*\z/)
    return if status.success? && match && (match.captures.map(&:to_i) <=> [7, 0, 0]) >= 0

    abort "Use xm2gb 7.0.0 or newer"
  end
end

XM2GB.check(*ARGV) if $PROGRAM_NAME == __FILE__
