require "minitest/autorun"
require "open3"

class HTTPTypeCheckTest < Minitest::Test
  def test_timeout_mapping
    puts "bundle exec rake steep"
    output, status = Open3.capture2e({ "RAKEOPT" => "-r./demo/provenance.rb" }, "bundle", "exec", "rake", "steep")
    puts output
    raise "Missing RBS parser evidence" unless output.include?("/core/array.rbs sha256=")
    raise "Steep did not complete" unless output.match?(/No type error detected|Detected \d+ problems? from/)
    assert status.success?, output.lines.grep(/^lib\//).join
  end
end
