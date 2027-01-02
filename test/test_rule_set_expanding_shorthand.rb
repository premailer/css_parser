# frozen_string_literal: true

require_relative 'test_helper'

class RuleSetExpandingShorthandTests < Minitest::Test
  include CssParser

  def setup
    @cp = CssParser::Parser.new
  end

  # Dimensions shorthand
  def test_expanding_border_shorthand
    declarations = expand_declarations('border: none')
    assert_equal 'none', declarations['border-right-style']

    declarations = expand_declarations('border: 1px solid red')
    assert_equal '1px', declarations['border-top-width']
    assert_equal 'solid', declarations['border-bottom-style']

    # Regression: rgba/hsla with no leading zero on the alpha (e.g. `.1`) used
    # to fail the colour regex, causing border-*-color to be silently dropped
    # during shorthand expansion.
    declarations = expand_declarations('border: 1px solid rgba(0,0,0,.1)')
    assert_equal '1px', declarations['border-top-width']
    assert_equal 'solid', declarations['border-top-style']
    assert_equal 'rgba(0,0,0,.1)', declarations['border-top-color']
    assert_equal 'rgba(0,0,0,.1)', declarations['border-right-color']
    assert_equal 'rgba(0,0,0,.1)', declarations['border-bottom-color']
    assert_equal 'rgba(0,0,0,.1)', declarations['border-left-color']

    declarations = expand_declarations('border-left: solid #000 1px')
    assert_equal({'border-left-width' => '1px', 'border-left-color' => '#000', 'border-left-style' => 'solid'}, declarations)

    declarations = expand_declarations('border-color: red hsla(255, 0, 0, 5) rgb(2% ,2%,2%)')
    assert_equal 'red', declarations['border-top-color']
    assert_equal 'rgb(2%,2%,2%)', declarations['border-bottom-color']
    assert_equal 'hsla(255,0,0,5)', declarations['border-left-color']

    declarations = expand_declarations('border-color: #000000 #bada55 #ffffff #ff0000')

    assert_equal '#000000', declarations['border-top-color']
    assert_equal '#bada55', declarations['border-right-color']
    assert_equal '#ffffff', declarations['border-bottom-color']
    assert_equal '#ff0000', declarations['border-left-color']

    declarations = expand_declarations('border-color: #000000 #bada55 #ffffff')

    assert_equal '#000000', declarations['border-top-color']
    assert_equal '#bada55', declarations['border-right-color']
    assert_equal '#ffffff', declarations['border-bottom-color']
    assert_equal '#bada55', declarations['border-left-color']

    declarations = expand_declarations('border-color: #000000 #bada55')

    assert_equal '#000000', declarations['border-top-color']
    assert_equal '#bada55', declarations['border-right-color']
    assert_equal '#000000', declarations['border-bottom-color']
    assert_equal '#bada55', declarations['border-left-color']

    declarations = expand_declarations('border: thin dot-dot-dash')
    assert_equal 'dot-dot-dash', declarations['border-left-style']
    assert_equal 'thin', declarations['border-left-width']
    assert_nil declarations['border-left-color']
  end

  # Dimensions shorthand
  def test_getting_dimensions_from_shorthand
    # test various shorthand forms
    ['margin: 0px auto', 'margin: 0px auto 0px', 'margin: 0px auto 0px'].each do |shorthand|
      declarations = expand_declarations(shorthand)
      assert_equal({"margin-right" => "auto", "margin-bottom" => "0px", "margin-left" => "auto", "margin-top" => "0px"}, declarations)
    end

    # test various units
    ['em', 'ex', 'in', 'px', 'pt', 'pc', '%'].each do |unit|
      shorthand = "margin: 0% -0.123#{unit} 9px -.9pc"
      declarations = expand_declarations(shorthand)
      assert_equal({"margin-right" => "-0.123#{unit}", "margin-bottom" => "9px", "margin-left" => "-.9pc", "margin-top" => "0%"}, declarations)
    end
  end

  # Font shorthand
  def test_getting_font_size_from_shorthand
    ['em', 'ex', 'in', 'px', 'pt', 'pc', '%'].each do |unit|
      shorthand = "font: 300 italic 11.25#{unit}/14px verdana, helvetica, sans-serif;"
      declarations = expand_declarations(shorthand)
      assert_equal("11.25#{unit}", declarations['font-size'])
    end

    ['smaller', 'small', 'medium', 'large', 'x-large', 'auto'].each do |unit|
      shorthand = "font: 300 italic #{unit}/14px verdana, helvetica, sans-serif;"
      declarations = expand_declarations(shorthand)
      assert_equal(unit, declarations['font-size'])
    end
  end

  def test_getting_font_families_from_shorthand
    shorthand = "font: 300 italic 12px/14px \"Helvetica-Neue-Light 45\", 'verdana', helvetica, sans-serif;"
    declarations = expand_declarations(shorthand)
    assert_equal("\"Helvetica-Neue-Light 45\", 'verdana', helvetica, sans-serif", declarations['font-family'])
  end

  def test_getting_unquoted_font_families_with_spaces_from_shorthand
    declarations = expand_declarations('font: 12px -apple-system, Helvetica Neue, "A, B", X')
    assert_equal('-apple-system, Helvetica Neue, "A, B", X', declarations['font-family'])
  end

  def test_getting_font_size_without_leading_zero_from_shorthand
    declarations = expand_declarations('font: bold .9rem/1.5 Arial')
    assert_equal('.9rem', declarations['font-size'])
    assert_equal('1.5', declarations['line-height'])
  end

  def test_getting_font_size_with_function_from_shorthand
    declarations = expand_declarations('font: calc(1em / 2 + 2px)/calc(1 / 2) Arial')
    assert_equal('calc(1em / 2 + 2px)', declarations['font-size'])
    assert_equal('calc(1 / 2)', declarations['line-height'])
    assert_equal('Arial', declarations['font-family'])
  end

  def test_getting_zero_font_size_from_shorthand
    declarations = expand_declarations('font: 0/0 a')
    assert_equal('normal', declarations['font-weight'])
    assert_equal('0', declarations['font-size'])
    assert_equal('0', declarations['line-height'])
    assert_equal('a', declarations['font-family'])
  end

  def test_expanding_font_shorthand_with_css_wide_keyword
    ['inherit', 'initial', 'unset'].each do |keyword|
      declarations = expand_declarations("font: #{keyword}")
      assert_equal(['font-style', 'font-variant', 'font-weight', 'font-size', 'line-height', 'font-family'], declarations.keys)
      assert_equal([keyword], declarations.values.uniq)
    end
  end

  def test_not_expanding_font_shorthand_without_equivalent_declarations
    ['caption', 'var(--font)', '12px', 'bold Arial', 'condensed 12px Arial', '12px/ '].each do |value|
      assert_equal({'font' => value.strip}, expand_declarations("font: #{value}"))
    end
  end

  def test_getting_font_weight_from_shorthand
    ['300', 'bold', 'bolder', 'lighter', 'normal'].each do |unit|
      shorthand = "font: #{unit} italic 12px sans-serif;"
      declarations = expand_declarations(shorthand)
      assert_equal(unit, declarations['font-weight'])
    end

    # ensure normal is the default state
    ['font: normal italic 12px sans-serif;', 'font: italic 12px sans-serif;',
     'font: small-caps normal 12px sans-serif;', 'font: 12px/16px sans-serif;'].each do |shorthand|
      declarations = expand_declarations(shorthand)
      assert_equal('normal', declarations['font-weight'], shorthand)
    end
  end

  def test_getting_font_variant_from_shorthand
    shorthand = "font: small-caps italic 12px sans-serif;"
    declarations = expand_declarations(shorthand)
    assert_equal('small-caps', declarations['font-variant'])
  end

  def test_getting_font_variant_from_shorthand_ensure_normal_is_the_default_state
    [
      'font: normal italic 12px sans-serif;', 'font: italic 12px sans-serif;',
      'font: normal 12px sans-serif;', 'font: 12px/16px sans-serif;'
    ].each do |shorthand|
      declarations = expand_declarations(shorthand)
      assert_equal('normal', declarations['font-variant'], shorthand)
    end
  end

  def test_getting_font_style_from_shorthand
    ['italic', 'oblique'].each do |unit|
      shorthand = "font: normal #{unit} bold 12px sans-serif;"
      declarations = expand_declarations(shorthand)
      assert_equal(unit, declarations['font-style'])
    end

    # ensure normal is the default state
    ['font: normal bold 12px sans-serif;', 'font: small-caps 12px sans-serif;',
     'font: normal 12px sans-serif;', 'font: 12px/16px sans-serif;'].each do |shorthand|
      declarations = expand_declarations(shorthand)
      assert_equal('normal', declarations['font-style'], shorthand)
    end
  end

  def test_getting_line_height_from_shorthand
    ['em', 'ex', 'in', 'px', 'pt', 'pc', '%'].each do |unit|
      shorthand = "font: 300 italic 12px/0.25#{unit} verdana, helvetica, sans-serif;"
      declarations = expand_declarations(shorthand)
      assert_equal("0.25#{unit}", declarations['line-height'])
    end

    # ensure normal is the default state
    ['font: normal bold 12px sans-serif;', 'font: small-caps 12px sans-serif;',
     'font: normal 12px sans-serif;', 'font: 12px sans-serif;'].each do |shorthand|
      declarations = expand_declarations(shorthand)
      assert_equal('normal', declarations['line-height'], shorthand)
    end
  end

  def test_getting_line_height_from_shorthand_with_spaces
    ['em', 'ex', 'in', 'px', 'pt', 'pc', '%'].each do |unit|
      shorthand = "font: 300 italic 12px/ 0.25#{unit} verdana, helvetica, sans-serif;"
      declarations = expand_declarations(shorthand)
      assert_equal("0.25#{unit}", declarations['line-height'])
    end
  end

  # Background shorthand
  def test_getting_background_properties_from_shorthand
    expected = {
      "background-image" => "url('chess.png')", "background-color" => "gray", "background-repeat" => "repeat",
      "background-attachment" => "fixed", "background-position" => "50%"
    }

    shorthand = "background: url('chess.png') gray 50% repeat fixed;"
    declarations = expand_declarations(shorthand)
    assert_equal expected, declarations
  end

  def test_getting_background_position_from_shorthand
    ['em', 'ex', 'in', 'px', 'pt', 'pc', '%'].each do |unit|
      shorthand = "background: url('chess.png') gray 30% -0.15#{unit} repeat fixed;"
      declarations = expand_declarations(shorthand)
      assert_equal("30% -0.15#{unit}", declarations['background-position'])
    end

    ['left', 'center', 'right', 'top', 'bottom', 'inherit', '0 -20px', '10px 0', '0 0', '1.5rem 2vw', 'right 10px center', 'right 10px top 20px'].each do |position|
      shorthand = "background: url('chess.png') #000fff #{position} no-repeat fixed;"
      declarations = expand_declarations(shorthand)
      assert_equal(position, declarations['background-position'])
    end

    # a 0 that belongs to a colour is not a position
    ['rgb(0 0 0)', '#0008', '#00000080'].each do |colour|
      refute_includes(expand_declarations("background: #{colour};"), 'background-position')
    end
  end

  def test_getting_background_size_from_shorthand
    ['em', 'ex', 'in', 'px', 'pt', 'pc', '%'].each do |unit|
      shorthand = "background: url('chess.png') gray 30% -0.20/-0.15#{unit} auto repeat fixed;"
      declarations = expand_declarations(shorthand)
      assert_equal("-0.15#{unit} auto", declarations['background-size'])
    end

    ['cover', 'contain', 'auto', 'initial', 'inherit', '2rem', '0 5vmin'].each do |size|
      shorthand = "background: url('chess.png') #000fff 0% 50% / #{size} no-repeat fixed;"
      declarations = expand_declarations(shorthand)
      assert_equal(size, declarations['background-size'])
    end
  end

  def test_getting_background_colour_from_shorthand
    [
      'blue', 'lime', 'rgb(10,10,10)', 'rgb (  -10%, 99, 300)', '#ffa0a0', '#03c', 'trAnsparEnt', 'inherit',
      # Regression: alpha without a leading zero (e.g. `.1`) used to fail the
      # colour regex and silently drop background-color.
      'rgba(0,0,0,.1)'
    ].each do |colour|
      shorthand = "background:#{colour} url('chess.png') center repeat fixed ;"
      declarations = expand_declarations(shorthand)
      assert_equal(colour, declarations['background-color'])
    end
  end

  def test_getting_hex_colour_with_alpha_from_shorthand
    ['#fff8', '#FFFFFF80'].each do |colour|
      assert_equal(colour, expand_declarations("background: #{colour} url('chess.png');")['background-color'])
      assert_equal(colour, expand_declarations("border: 1px solid #{colour};")['border-top-color'])
    end
  end

  def test_getting_colour_function_from_shorthand
    [
      'rgb(0 0 0)', 'rgb(255 0 0 / 50%)', 'rgba(0 0 0 / .5)', 'hsl(120deg 100% 50%)', 'hwb(194 0% 0% / 0.5)',
      'lab(50% 40 59.5)', 'lch(52.2% 72.2 50)', 'oklab(59% 0.1 0.1)', 'OKLCH(60% 0.2 30)', 'oklch(50% none 0)',
      'color(display-p3 1 0.5 0)', 'color-mix(in srgb, red 50%, blue)', 'contrast-color(red)',
      'rgb(0 0 0 / calc(1 / 2))', 'rgb(from var(--c, rgb(0 0 0)) r g b)'
    ].each do |colour|
      ["#{colour} url('chess.png') 10px 0 / 50% no-repeat", "url('chess.png') no-repeat 10px 0 / 50% #{colour}"].each do |background|
        assert_equal(
          {
            'background-image' => "url('chess.png')", 'background-repeat' => 'no-repeat', 'background-color' => colour,
            'background-size' => '50%', 'background-position' => '10px 0'
          },
          expand_declarations("background: #{background};")
        )
      end
      assert_equal({'background-color' => colour}, expand_declarations("background: #{colour};"))

      ["1px solid #{colour}", "#{colour} 1px solid", "solid #{colour} 1px"].each do |border|
        assert_equal(
          {'border-left-width' => '1px', 'border-left-color' => colour, 'border-left-style' => 'solid'},
          expand_declarations("border-left: #{border};")
        )
      end
      # the arguments are not a width
      assert_equal({'border-left-color' => colour, 'border-left-style' => 'solid'}, expand_declarations("border-left: solid #{colour};"))
    end
  end

  def test_ignoring_colour_function_inside_other_values
    ['linear-gradient(rgb(0 0 0 / 0.5), rgb(0 0 0 / 0.8))', 'var(--bg, rgb(0 0 0))'].each do |value|
      assert_equal({'background' => value}, expand_declarations("background: #{value};"))
      assert_equal('#fff', expand_declarations("background: #{value} #fff;")['background-color'])
    end

    image = 'url("a) rgb(0 0 0).png")'
    assert_equal({'background-image' => image}, expand_declarations("background: #{image};"))

    declarations = expand_declarations('background: linear-gradient(rgb(0 0 0), red) no-repeat rgb(0 0 0);')
    assert_equal(
      {'background-image' => 'linear-gradient(rgb(0 0 0), red)', 'background-repeat' => 'no-repeat', 'background-color' => 'rgb(0 0 0)'},
      declarations
    )
  end

  def test_getting_background_attachment_from_shorthand
    ['scroll', 'fixed', 'inherit'].each do |attachment|
      shorthand = "background:#0f0f0f url('chess.png') center repeat #{attachment};"
      declarations = expand_declarations(shorthand)
      assert_equal(attachment, declarations['background-attachment'])
    end
  end

  def test_getting_background_repeat_from_shorthand
    ['repeat-x', 'repeat-y', 'no-repeat', 'inherit'].each do |repeat|
      shorthand = "background:#0f0f0f none #{repeat};"
      declarations = expand_declarations(shorthand)
      assert_equal(repeat, declarations['background-repeat'])
    end
  end

  def test_getting_background_image_from_shorthand
    ['url("chess.png")', 'url("https://example.org:80/~files/chess.png?123=abc&test#5")',
     'url(https://example.org:80/~files/chess.png?123=abc&test#5)',
     "url('https://example.org:80/~files/chess.png?123=abc&test#5')", 'none', 'inherit'].each do |image|
      shorthand = "background: #0f0f0f #{image} ;"
      declarations = expand_declarations(shorthand)
      assert_equal(image, declarations['background-image'])
    end
  end

  def test_getting_background_gradient_from_shorthand
    ['linear-gradient(top, hsla(0, 0%, 0%, 0.00) 0%, hsla(0, 0%, 0%, 0.20) 100%)',
     '-webkit-gradient(linear, left top, left bottom, color-stop(0, hsla(0, 0%, 0%, 0.00)), color-stop(1, hsla(0, 0%, 0%, 0.20)))',
     '-moz-linear-gradient(bottom, blue, red)'].each do |image|
      shorthand = "background: #0f0f0f #{image} repeat ;"
      declarations = expand_declarations(shorthand)
      assert_equal(image, declarations['background-image'])
    end
  end

  # List-style shorthand
  def test_getting_list_style_properties_from_shorthand
    expected = {
      'list-style-image' => 'url(\'chess.png\')', 'list-style-type' => 'katakana',
      'list-style-position' => 'inside'
    }

    shorthand = "list-style: katakana inside url('chess.png');"
    declarations = expand_declarations(shorthand)
    assert_equal expected, declarations
  end

  def test_getting_list_style_position_from_shorthand
    ['inside', 'outside'].each do |position|
      shorthand = "list-style: katakana #{position} url('chess.png');"
      declarations = expand_declarations(shorthand)
      assert_equal(position, declarations['list-style-position'])
    end
  end

  def test_getting_list_style_type_from_shorthand
    ['disc', 'circle', 'square', 'decimal', 'decimal-leading-zero', 'lower-roman', 'upper-roman', 'lower-greek', 'lower-alpha', 'lower-latin', 'upper-alpha', 'upper-latin', 'hebrew', 'armenian', 'georgian', 'cjk-ideographic', 'hiragana', 'katakana', 'hira-gana-iroha', 'katakana-iroha', 'none'].each do |type|
      shorthand = "list-style: #{type} inside url('chess.png');"
      declarations = expand_declarations(shorthand)
      assert_equal(type, declarations['list-style-type'])
    end
  end

  def test_getting_list_style_image_named_like_a_keyword
    ['url(circle.png)', 'url("square.gif")', "url('/img/inside/decimal.png')"].each do |url|
      declarations = expand_declarations("list-style: #{url} outside;")
      assert_equal({'list-style-image' => url, 'list-style-position' => 'outside'}, declarations)
    end
  end

  def test_getting_list_style_type_and_image_both_none
    declarations = expand_declarations('list-style: none none;')
    assert_equal({'list-style-type' => 'none', 'list-style-image' => 'none'}, declarations)
  end

  def test_expanding_shorthand_with_replaced_properties_after
    shorthand = 'line-height: 0.25px !important; font-style: normal; font: small-caps italic 12px sans-serif; font-size: 12em;'
    declarations = expand_declarations(shorthand)
    expected_declarations = {
      'line-height' => '0.25px',
      'font-style' => 'italic',
      'font-variant' => 'small-caps',
      'font-weight' => 'normal',
      'font-family' => 'sans-serif',
      'font-size' => '12em'
    }
    assert_equal expected_declarations, declarations
  end

  def test_expanding_important_shorthand_with_replaced_properties
    shorthand = 'line-height: 0.25px !important; font-style: normal; font: small-caps italic 12px sans-serif !important; font-size: 12em; font-family: emoji !important;'
    declarations = expand_declarations(shorthand)
    expected_declarations = {
      'font-style' => 'italic',
      'font-variant' => 'small-caps',
      'font-weight' => 'normal',
      'line-height' => 'normal',
      'font-family' => 'emoji',
      'font-size' => '12px'
    }
    assert_equal expected_declarations, declarations
  end

  def test_functions_with_many_spaces
    shorthand = 'margin: calc(1em / 4 * var(--foo));'
    declarations = expand_declarations(shorthand)
    expected_declarations = {
      'margin-top' => 'calc(1em / 4 * var(--foo))',
      'margin-bottom' => 'calc(1em / 4 * var(--foo))',
      'margin-left' => 'calc(1em / 4 * var(--foo))',
      'margin-right' => 'calc(1em / 4 * var(--foo))'
    }
    assert_equal expected_declarations, declarations
  end

  def test_functions_with_no_spaces
    shorthand = 'margin: calc(1em/4*4);'
    declarations = expand_declarations(shorthand)
    expected_declarations = {
      'margin-top' => 'calc(1em/4*4)',
      'margin-bottom' => 'calc(1em/4*4)',
      'margin-left' => 'calc(1em/4*4)',
      'margin-right' => 'calc(1em/4*4)'
    }
    assert_equal expected_declarations, declarations
  end

  def test_functions_with_one_space
    shorthand = 'margin: calc(1em /4);'
    declarations = expand_declarations(shorthand)
    expected_declarations = {
      'margin-top' => 'calc(1em /4)',
      'margin-bottom' => 'calc(1em /4)',
      'margin-left' => 'calc(1em /4)',
      'margin-right' => 'calc(1em /4)'
    }
    assert_equal expected_declarations, declarations
  end

  def test_functions_with_commas
    shorthand = 'margin: clamp(1rem, 2.5vw, 2rem)'
    declarations = expand_declarations(shorthand)
    expected_declarations = {
      'margin-top' => 'clamp(1rem, 2.5vw, 2rem)',
      'margin-bottom' => 'clamp(1rem, 2.5vw, 2rem)',
      'margin-left' => 'clamp(1rem, 2.5vw, 2rem)',
      'margin-right' => 'clamp(1rem, 2.5vw, 2rem)'
    }
    assert_equal expected_declarations, declarations
  end

  def test_nested_functions
    shorthand = 'margin: calc(min(1px, 2px) + 3px);'
    declarations = expand_declarations(shorthand)
    expected_declarations = {
      'margin-top' => 'calc(min(1px, 2px) + 3px)',
      'margin-bottom' => 'calc(min(1px, 2px) + 3px)',
      'margin-left' => 'calc(min(1px, 2px) + 3px)',
      'margin-right' => 'calc(min(1px, 2px) + 3px)'
    }
    assert_equal expected_declarations, declarations
  end

  def test_functions_with_parentheses
    declarations = expand_declarations('margin: calc((1em + 2px) / 2) max(0px, calc((100% - 10px)/2))')
    expected_declarations = {
      'margin-top' => 'calc((1em + 2px) / 2)',
      'margin-right' => 'max(0px, calc((100% - 10px)/2))',
      'margin-bottom' => 'calc((1em + 2px) / 2)',
      'margin-left' => 'max(0px, calc((100% - 10px)/2))'
    }
    assert_equal expected_declarations, declarations
  end

  def test_unclosed_function_does_not_hang
    # the balanced x() gets the value past the unmatched-parenthesis check in parse_declarations!
    padding = 'a' * 10_000
    shorthand = "margin: x() calc(#{padding};"
    declarations = expand_declarations(shorthand)
    expected_declarations = {
      'margin-top' => 'x()',
      'margin-bottom' => 'x()',
      'margin-left' => "calc(#{padding}",
      'margin-right' => "calc(#{padding}"
    }
    assert_equal expected_declarations, declarations
  end

protected

  def expand_declarations(declarations)
    ruleset = RuleSet.new(block: declarations)
    ruleset.expand_shorthand!

    collected = {}
    ruleset.each_declaration do |prop, val, _imp|
      collected[prop.to_s] = val.to_s
    end
    collected
  end
end
