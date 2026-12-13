require "rbs"
require "digest"
require "rubygems/package"

root = Gem.loaded_specs.fetch("rbs").full_gem_path
puts RUBY_DESCRIPTION
puts "Steep #{Gem.loaded_specs.fetch('steep').version}, RBS #{RBS::VERSION} from #{root}"
puts $LOADED_FEATURES.grep(/\/(rbs\.rb|rbs_extension\.so)$/)
archive = File.expand_path("../../cache/rbs-#{RBS::VERSION}.gem", root)
File.open(archive, "rb") do |file|
  epoch = Gem::Package::TarReader.new(file).first.header.mtime
  puts "Installed RBS archive sha256=#{Digest::SHA256.file(archive).hexdigest} build_epoch=#{epoch}"
end
puts "Non-RBS bundle: #{Digest::SHA256.hexdigest(Bundler.load.specs.reject { |s| s.name == 'rbs' }.map(&:full_name).sort.join("\n"))}"

# Observe the real parser input, including when Steep forks a worker.
TracePoint.new(:return) do |point|
  next unless point.method_id == :parse_signature && point.self == RBS::Parser

  buffer, = point.return_value
  next unless buffer.name.to_s.end_with?("/core/array.rbs")

  path = File.realpath(buffer.name)
  abort "Wrong RBS core" unless path == File.realpath("#{root}/core/array.rbs")
  digest = Digest::SHA256.hexdigest(buffer.content)
  abort "Different signature bytes" unless digest == Digest::SHA256.file(path).hexdigest
  puts "Parsed #{path} sha256=#{digest}"
  puts buffer.content.scan(/^  def (?:sum|to_h):[^\n]*(?:\n +\|[^\n]*)*/).join("\n")
  STDOUT.flush
  point.disable
end.enable
