require "kramdown"

class KramdownTableTest < Minitest::Test
  def test_table_with_alignment
    markdown = <<~MARKDOWN
      | Name | Count |
      | ---- | ----: |
      | Ruby | 42    |
    MARKDOWN
    html = Kramdown::Document.new(markdown).to_html
    assert_includes html, "<th>Name</th>"
    assert_includes html, "<td>Ruby</td>"
    assert_includes html, '<td style="text-align: right">42</td>'
  end
end
