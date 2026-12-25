# frozen_string_literal: true

require_relative '../test_helper'
require 'timeout'

class ParseDeclarationsTest < Minitest::Test
  def test_keeps_semicolons_inside_parentheses
    rule_set = parse('background: url(data:image/png;base64,abc); color: red')

    assert_equal 'url(data:image/png;base64,abc);', rule_set['background']
    assert_equal 'red;', rule_set['color']
  end

  def test_resumes_after_a_parenthesized_chunk_that_is_not_a_declaration
    assert_equal 'red;', parse('(;); color: red')['color']
  end

  def test_unclosed_parenthesis_with_many_semicolons_is_fast
    Timeout.timeout(5) { parse("color: (#{';' * 1_000_000}x") }
  end

  def test_long_parenthesized_chunk_without_colon_is_fast
    Timeout.timeout(5) { parse("(#{';' * 400_000})#{';)' * 400_000}") }
  end

private

  def parse(declarations)
    CssParser::RuleSet.new(selectors: 'p', block: declarations)
  end
end
