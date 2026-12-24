#!/usr/bin/env ruby
# frozen_string_literal: true

require "date"
require_relative "analyze_durations"
require_relative "../../../lib/gb/tools/credits"

unless [3, 4].include?(ARGV.length)
  warn "usage: #{$PROGRAM_NAME} <manifest.mk> <songs-per-page> <output.inc> [duration-override-ticks]"
  exit 64
end

manifest_path, songs_per_page_text, output_path, duration_override_text = ARGV
edition_date = ENV.fetch("EDITION_DATE")
unless edition_date.match?(/\A(?!0000)\d{4}-\d{2}-\d{2}\z/) &&
       Date.valid_date?(*edition_date.split("-").map(&:to_i), Date::GREGORIAN)
  abort "EDITION_DATE must be a valid date in YYYY-MM-DD format"
end

songs = CatalogLib.rom_songs(manifest_path)
songs_per_page = Integer(songs_per_page_text, exception: false)
if duration_override_text
  unless duration_override_text.match?(/\A[1-9][0-9]{0,4}\z/) && duration_override_text.to_i <= 65_535
    abort "duration override must be 1..65535 ticks: #{duration_override_text.inspect}"
  end
  duration_override = duration_override_text.to_i
end

credit_width = 18
max_title_length = 16
max_songs_per_page = 12

if songs_per_page.nil? || songs_per_page < 1 || songs_per_page > max_songs_per_page
  warn "songs per page must be between 1 and #{max_songs_per_page}: #{songs_per_page_text.inspect}"
  exit 1
end

page_count = (songs.length + songs_per_page - 1) / songs_per_page

durations = songs.map do |song|
  if song.title.length > max_title_length
    warn "#{song.slug} title is too long for the initial menu: #{song.title.inspect}"
    exit 1
  end

  result = DurationAnalyzer.new(song, File.dirname(output_path)).analyze
  duration_override || AutoTiming.timing(result)[:play]
end

lines = []
lines << "; Generated from #{manifest_path}; do not edit."
lines << %(def EDITION_DATE equs "#{edition_date}")
lines << "def AUTO_GAP_FRAMES equ #{AutoTiming.gap}"
lines << "def SONG_COUNT equ #{songs.length}"
lines << "def SONG_CATALOG_ENTRY_SIZE equ 14"
lines << "def SONGS_PER_PAGE equ #{songs_per_page}"
lines << "def SONG_PAGE_COUNT equ #{page_count}"
lines << ""
lines << "SongCatalog:"
songs.each_with_index do |song, index|
  lines << "    db BANK(#{song.prefix}_song)"
  lines << "    dw #{durations.fetch(index)}"
  lines << "    dw #{song.prefix}_song"
  lines << "    dw #{song.prefix}_wave_ram"
  lines << "    db #{song.visualizer_bank}"
  lines << "    dw #{song.visualizer_init}"
  lines << "    dw #{song.visualizer_update}"
  lines << "    dw #{song.visualizer_teardown}"
end
lines << "SongCatalogEnd:"
lines << ""
lines << "MenuConfig:"
lines << "    db SONGS_PER_PAGE"
lines << "    db SONG_PAGE_COUNT"
lines << ""
lines << "SongTitlePointers:"
songs.each do |song|
  lines << "    dw SongTitle_#{song.prefix}"
end
lines << ""
songs.each do |song|
  lines << "SongTitle_#{song.prefix}:"
  lines << format('    db %d, "%s"', song.title.length, song.title)
end
lines << ""
lines << "def CREDIT_WIDTH equ #{credit_width}"
lines << "SongCreditPointers:"
songs.each { |song| lines << "    dw SongCredit_#{song.prefix}" }
lines << ""
songs.each do |song|
  names = Credits.names(song.source)
  text = names.join("  *  ").upcase
  unless text.match?(/\A[A-Z0-9 :*!%'-]+\z/)
    abort "#{song.slug}: unsupported character in artist credits"
  end

  abort "#{song.slug}: artist credit exceeds 250 tiles" if text.size > 250
  # Start on a blank row and let the last letter reach the left edge
  # before the $ff marker sends the next slice back to the blank row.
  if text.size > credit_width
    timer = "CREDIT_STEP_FRAMES"
    text = " " * credit_width + text + " " * (credit_width - 1)
  else
    timer = "0"
    text = text.center(credit_width)
  end
  lines << "SongCredit_#{song.prefix}:"
  lines << format('    db "%s", %s, "%s", $ff', names.size > 1 ? "S" : " ", timer, text)
end
lines << ""
lines << "PageIndicatorPointers:"
page_count.times do |index|
  lines << "    dw PageIndicator_#{index}"
end
lines << ""
page_count.times do |index|
  text = "PAGE #{index + 1} OF #{page_count}"
  lines << "PageIndicator_#{index}:"
  lines << format('    db %d, "%s"', text.length, text)
end
lines << ""

content = lines.join("\n") + "\n"
if File.exist?(output_path) && File.binread(output_path) == content
  exit 0
end

File.write(output_path, content)
