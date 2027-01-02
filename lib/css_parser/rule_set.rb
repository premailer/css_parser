# frozen_string_literal: true

require 'forwardable'

module CssParser
  class RuleSet
    # Patterns for specificity calculations
    RE_ELEMENTS_AND_PSEUDO_ELEMENTS = /((^|[\s+>]+)\w+|:(first-line|first-letter|before|after))/i.freeze
    RE_NON_ID_ATTRIBUTES_AND_PSEUDO_CLASSES = /(\.\w+)|(\[\w+)|(:(link|first-child|lang))/i.freeze

    BACKGROUND_PROPERTIES = ['background-color', 'background-image', 'background-repeat', 'background-position', 'background-size', 'background-attachment'].freeze
    LIST_STYLE_PROPERTIES = ['list-style-type', 'list-style-position', 'list-style-image'].freeze
    FONT_STYLE_PROPERTIES = ['font-style', 'font-variant', 'font-weight', 'font-size', 'line-height', 'font-family'].freeze
    BORDER_STYLE_PROPERTIES = ['border-width', 'border-style', 'border-color'].freeze
    BORDER_PROPERTIES = ['border', 'border-left', 'border-right', 'border-top', 'border-bottom'].freeze
    DIMENSION_DIRECTIONS = [:top, :right, :bottom, :left].freeze

    NUMBER_OF_DIMENSIONS = 4

    NORMALIZED_PROPERTY_RX = /\A[-a-z0-9_]+\z/.freeze
    BLANK_VALUE_RX = /\A[\s\0]*\z/.freeze
    SURROUNDING_WHITESPACE_RX = /\A[\s\0]|[\s\0]\z/.freeze
    TRAILING_SEMICOLON_RX = /\s*;\s*\Z/.freeze

    DIMENSIONS = [
      ['margin', %w[margin-top margin-right margin-bottom margin-left]],
      ['padding', %w[padding-top padding-right padding-bottom padding-left]],
      ['border-color', %w[border-top-color border-right-color border-bottom-color border-left-color]],
      ['border-style', %w[border-top-style border-right-style border-bottom-style border-left-style]],
      ['border-width', %w[border-top-width border-right-width border-bottom-width border-left-width]]
    ].freeze

    WHITESPACE_REPLACEMENT = '___SPACE___'

    # Tokens for parse_declarations!
    COLON = ':'.freeze
    SEMICOLON = ';'.freeze
    LPAREN = '('.freeze
    RPAREN = ')'.freeze
    IMPORTANT = '!important'.freeze
    class Declarations
      EMPTY_DECLARATIONS = {}.freeze

      class Value
        attr_reader :value
        attr_accessor :important

        def initialize(value, important: nil)
          self.value = value
          @important = important unless important.nil?
        end

        def value=(value)
          # sub and strip always return a copy, and the caller's string must not be mutated:
          # only copy when there is something to remove, so a clean value allocates nothing
          value = value.to_s
          value = value.sub(TRAILING_SEMICOLON_RX, '') if value.match?(TRAILING_SEMICOLON_RX)
          self.important = value.match?(CssParser::IMPORTANT_IN_PROPERTY_RX)
          value = value.sub(CssParser::IMPORTANT_IN_PROPERTY_RX, '') if important
          value = value.strip if value.match?(SURROUNDING_WHITESPACE_RX)
          raise ArgumentError, 'value is empty' if value.empty?

          # value may still be the caller's string: -value freezes a copy instead of it
          @value = -value
        end

        def to_s
          important ? "#{value} !important" : value
        end

        def ==(other)
          return false unless other.is_a?(self.class)

          value == other.value && important == other.important
        end
      end

      extend Forwardable

      def_delegators :declarations, :each, :each_value

      def initialize(declarations = EMPTY_DECLARATIONS)
        self.declarations = {}
        declarations.each { |property, value| add_declaration!(property, value) }
      end

      # Add a CSS declaration
      # @param [#to_s] property that should be added
      # @param [Value, #to_s] value of the property
      #
      # @example
      #   declarations['color'] = 'blue'
      #
      #   puts declarations['color']
      #   => #<CssParser::RuleSet::Declarations::Value:0x000000000305c730 @important=false, @order=1, @value="blue">
      #
      # @example
      #   declarations['margin'] = '0px auto !important'
      #
      #   puts declarations['margin']
      #   => #<CssParser::RuleSet::Declarations::Value:0x00000000030c1838 @important=true, @order=2, @value="0px auto">
      #
      # If the property already exists its value will be over-written unless it was !important and the new value
      # is not !important.
      # If the value is empty - property will be deleted
      def []=(property, value)
        property = normalize_property(property)
        currently_important = declarations[property]&.important

        if value.is_a?(Value) && (!currently_important || value.important)
          declarations[property] = value
        elsif value.to_s.match?(BLANK_VALUE_RX)
          delete property
        else
          value = Value.new(value)
          declarations[property] = value if !currently_important || value.important
        end
      rescue ArgumentError => e
        raise e.exception, "#{property} #{e.message}"
      end
      alias add_declaration! []=

      def [](property)
        declarations[normalize_property(property)]
      end
      alias get_value []

      def key?(property)
        declarations.key?(normalize_property(property))
      end

      def size
        declarations.size
      end

      # Remove CSS declaration
      # @param [#to_s] property property to be removed
      #
      # @example
      #   declarations.delete('color')
      def delete(property)
        declarations.delete(normalize_property(property))
      end
      alias remove_declaration! delete

      # Replace CSS property with multiple declarations
      # @param [#to_s] property property name to be replaces
      # @param [Hash<String => [String, Value]>] replacements hash with properties to replace with
      #
      # @example
      #  declarations = Declarations.new('line-height' => '0.25px', 'font' => 'small-caps', 'font-size' => '12em')
      #  declarations.replace_declaration!('font', {'line-height' => '1px', 'font-variant' => 'small-caps', 'font-size' => '24px'})
      #  declarations
      #  => #<CssParser::RuleSet::Declarations:0x00000000029c3018
      #  @declarations=
      #  {"line-height"=>#<CssParser::RuleSet::Declarations::Value:0x00000000038ac458 @important=false, @value="1px">,
      #   "font-variant"=>#<CssParser::RuleSet::Declarations::Value:0x00000000039b3ec8 @important=false, @value="small-caps">,
      #   "font-size"=>#<CssParser::RuleSet::Declarations::Value:0x00000000029c2c80 @important=false, @value="12em">}>
      def replace_declaration!(property, replacements, preserve_importance: false)
        property = normalize_property(property)
        raise ArgumentError, "property #{property} does not exist" unless key?(property)

        replacement_declarations = self.class.new(replacements)

        if preserve_importance
          importance = get_value(property).important
          replacement_declarations.each_value { |value| value.important = importance }
        end

        replacement_keys = declarations.keys
        replacement_values = declarations.values
        property_index = replacement_keys.index(property)

        # We should preserve subsequent declarations of the same properties
        # and prior important ones if replacement one is not important
        replacements = {}
        replacement_declarations.declarations.each do |key, replacement|
          existing = declarations[key]

          # No existing -> set
          unless existing
            replacements[key] = replacement
            next
          end

          # Replacement more important than existing -> replace
          if replacement.important && !existing.important
            replacements[key] = replacement
            replaced_index = replacement_keys.index(key)
            replacement_keys.delete_at(replaced_index)
            replacement_values.delete_at(replaced_index)
            property_index -= 1 if replaced_index < property_index
            next
          end

          # Existing is more important than replacement -> keep
          next if !replacement.important && existing.important

          # Existing and replacement importance are the same,
          # value which is declared later wins
          replacements[key] = replacement if property_index > replacement_keys.index(key)
        end

        return if replacements.empty?

        replacement_keys.delete_at(property_index)
        replacement_keys.insert(property_index, *replacements.keys)

        replacement_values.delete_at(property_index)
        replacement_values.insert(property_index, *replacements.values)

        self.declarations = {}
        replacement_keys.each_with_index { |key, index| declarations[key] = replacement_values[index] }
      end

      def to_s(options = {})
        str = +''
        declarations.each do |prop, value|
          importance = options[:force_important] || value.important ? ' !important' : ''
          str << prop << ': ' << value.value << importance << '; '
        end
        str.gsub!(/^[\s^({)]+|[\n\r\f\t]+/, '')
        str.strip!
        str
      end

      def ==(other)
        return false unless other.is_a?(self.class)

        declarations == other.declarations && declarations.keys == other.declarations.keys
      end

    protected

      attr_reader :declarations

    private

      attr_writer :declarations

      def normalize_property(property)
        property = property.to_s
        return property if property.match?(NORMALIZED_PROPERTY_RX)

        property = property.downcase
        property.strip!
        property
      end
    end

    extend Forwardable

    # optional field for storing source reference
    # File offset range
    attr_reader :offset
    # the local or remote location
    attr_accessor :filename

    # Array of selector strings.
    attr_reader :selectors

    # Integer with the specificity to use for this RuleSet.
    attr_accessor :specificity

    # @!method add_declaration!
    #   @see CssParser::RuleSet::Declarations#add_declaration!
    # @!method delete
    #   @see CssParser::RuleSet::Declarations#delete
    def_delegators :declarations, :add_declaration!, :delete
    alias []= add_declaration!
    alias remove_declaration! delete

    def initialize(*args, selectors: nil, block: nil, offset: nil, filename: nil, specificity: nil) # rubocop:disable Metrics/ParameterLists
      if args.any?
        if selectors || block || offset || filename || specificity
          raise ArgumentError, "don't mix positional and keyword arguments"
        end

        warn '[DEPRECATION] positional arguments are deprecated use keyword instead.', uplevel: 1

        case args.length
        when 2
          selectors, block = args
        when 3
          selectors, block, specificity = args
        when 4
          filename, offset, selectors, block = args
        when 5
          filename, offset, selectors, block, specificity = args
        else
          raise ArgumentError
        end
      end

      @selectors = []
      @specificity = specificity

      unless offset.nil? == filename.nil?
        raise ArgumentError, 'require both offset and filename or no offset and no filename'
      end

      @offset = offset
      @filename = filename

      parse_selectors!(selectors) if selectors
      parse_declarations!(block)
    end

    # Get the value of a property
    def get_value(property)
      return '' unless (value = declarations[property])

      "#{value};"
    end
    alias [] get_value

    # Iterate through selectors.
    #
    # Options
    # -  +force_important+ -- boolean
    #
    # ==== Example
    #   ruleset.each_selector do |sel, dec, spec|
    #     ...
    #   end
    def each_selector(options = {}) # :yields: selector, declarations, specificity
      decs = declarations.to_s(options)
      if @specificity
        @selectors.each { |sel| yield sel.strip, decs, @specificity }
      else
        @selectors.each { |sel| yield sel.strip, decs, CssParser.calculate_specificity(sel) }
      end
    end

    # Iterate through declarations.
    def each_declaration # :yields: property, value, is_important
      declarations.each do |property_name, value|
        yield property_name, value.value, value.important
      end
    end

    # Return all declarations as a string.
    def declarations_to_s(options = {})
      declarations.to_s(options)
    end

    # Return the CSS rule set as a string.
    def to_s
      "#{@selectors.join(',')} { #{declarations} }"
    end

    # Split shorthand declarations (e.g. +margin+ or +font+) into their constituent parts.
    def expand_shorthand!
      # border must be expanded before dimensions
      expand_border_shorthand!
      expand_dimensions_shorthand!
      expand_font_shorthand!
      expand_background_shorthand!
      expand_list_style_shorthand!
    end

    # Convert shorthand background declarations (e.g. <tt>background: url("chess.png") gray 50% repeat fixed;</tt>)
    # into their constituent parts.
    #
    # See http://www.w3.org/TR/CSS21/colors.html#propdef-background
    def expand_background_shorthand! # :nodoc:
      return unless (declaration = declarations['background'])

      value = declaration.value.dup

      replacement =
        if value.match(CssParser::RE_INHERIT)
          BACKGROUND_PROPERTIES.to_h { |key| [key, 'inherit'] }
        else
          # take the colour function out first, its arguments can look like other values, e.g. oklch(50% none 0)
          colour = value.slice!(CssParser::RE_COLOUR_FUNCTION)
          {
            'background-image' => value.slice!(CssParser::RE_IMAGE),
            'background-attachment' => value.slice!(CssParser::RE_SCROLL_FIXED),
            'background-repeat' => value.slice!(CssParser::RE_REPEAT),
            'background-color' => colour || value.slice!(CssParser::RE_COLOUR),
            'background-size' => extract_background_size_from(value),
            'background-position' => value.slice!(CssParser::RE_BACKGROUND_POSITION)
          }
        end

      declarations.replace_declaration!('background', replacement, preserve_importance: true)
    end

    def extract_background_size_from(value)
      size = value.slice!(CssParser::RE_BACKGROUND_SIZE)

      size.sub(%r{^\s*/\s*}, '') if size
    end

    # Split shorthand border declarations (e.g. <tt>border: 1px red;</tt>)
    # Additional splitting happens in expand_dimensions_shorthand!
    def expand_border_shorthand! # :nodoc:
      BORDER_PROPERTIES.each do |k|
        next unless (declaration = declarations[k])

        value = declaration.value.dup

        # take the colour function out first, its arguments can look like a width, e.g. rgb(0 0 0)
        colour = value.slice!(CssParser::RE_COLOUR_FUNCTION)
        replacement = {
          "#{k}-width" => value.slice!(CssParser::RE_BORDER_UNITS),
          "#{k}-color" => colour || value.slice!(CssParser::RE_COLOUR),
          "#{k}-style" => value.slice!(CssParser::RE_BORDER_STYLE)
        }

        declarations.replace_declaration!(k, replacement, preserve_importance: true)
      end
    end

    # Split shorthand dimensional declarations (e.g. <tt>margin: 0px auto;</tt>)
    # into their constituent parts.  Handles margin, padding, border-color, border-style and border-width.
    def expand_dimensions_shorthand! # :nodoc:
      DIMENSIONS.each do |property, (top, right, bottom, left)|
        next unless (declaration = declarations[property])

        value = declaration.value

        # RGB and HSL values in borders are the only units that can have spaces (within params).
        # We cheat a bit here by stripping spaces after commas in RGB and HSL values so that we
        # can split easily on spaces.
        #
        # TODO: rgba, hsl, hsla
        value = value.gsub(RE_COLOUR) { |c| c.gsub(/(\s*,\s*)/, ',') } if value.include?(',')

        matches = split_value_preserving_function_whitespace(value)

        case matches.length
        when 1
          values = matches.to_a * 4
        when 2
          values = matches.to_a * 2
        when 3
          values = matches.to_a
          values << matches[1] # left = right
        when 4
          values = matches.to_a
        else
          raise ArgumentError, "Cannot parse #{value}"
        end

        replacement = {top => values[0], right => values[1], bottom => values[2], left => values[3]}

        declarations.replace_declaration!(property, replacement, preserve_importance: true)
      end
    end

    # Convert shorthand font declarations (e.g. <tt>font: 300 italic 11px/14px verdana, helvetica, sans-serif;</tt>)
    # into their constituent parts.
    def expand_font_shorthand! # :nodoc:
      return unless (declaration = declarations['font'])

      replacement =
        if CSS_WIDE_KEYWORDS_RX.match?(declaration.value)
          FONT_STYLE_PROPERTIES.to_h { |key| [key, declaration.value] }
        else
          parse_font_shorthand(declaration.value)
        end

      # has no equivalent longhand declarations, e.g. the system font in "font: caption"
      return unless replacement

      declarations.replace_declaration!('font', replacement, preserve_importance: true)
    end

    # Convert shorthand list-style declarations (e.g. <tt>list-style: lower-alpha outside;</tt>)
    # into their constituent parts.
    #
    # See http://www.w3.org/TR/CSS21/generate.html#lists
    def expand_list_style_shorthand! # :nodoc:
      return unless (declaration = declarations['list-style'])

      value = declaration.value.dup

      replacement =
        if CssParser::RE_INHERIT.match?(value)
          LIST_STYLE_PROPERTIES.to_h { |key| [key, 'inherit'] }
        else
          # take the url() out first, its file name may contain a keyword, e.g. url(circle.png)
          image = value.slice!(CssParser::URI_RX)
          {
            'list-style-type' => value.slice!(CssParser::RE_LIST_STYLE_TYPE),
            'list-style-position' => value.slice!(CssParser::RE_INSIDE_OUTSIDE),
            'list-style-image' => image || value.slice!(CssParser::RE_NONE)
          }
        end

      declarations.replace_declaration!('list-style', replacement, preserve_importance: true)
    end

    # Create shorthand declarations (e.g. +margin+ or +font+) whenever possible.
    def create_shorthand!
      create_background_shorthand!
      create_dimensions_shorthand!
      # border must be shortened after dimensions
      create_border_shorthand!
      create_font_shorthand!
      create_list_style_shorthand!
    end

    # Combine several properties into a shorthand one
    def create_shorthand_properties!(properties, shorthand_property) # :nodoc:
      properties_to_delete = properties.select do |property|
        (declaration = declarations[property]) && !declaration.important
      end

      return if properties_to_delete.length <= 1

      values = properties_to_delete.map { |property| declarations[property].value }

      properties_to_delete.each do |property|
        declarations.delete(property)
      end

      declarations[shorthand_property] = values.join(' ')
    end

    # Looks for long format CSS background properties (e.g. <tt>background-color</tt>) and
    # converts them into a shorthand CSS <tt>background</tt> property.
    #
    # Leaves properties declared !important alone.
    def create_background_shorthand! # :nodoc:
      # When we have a background-size property we must separate it and distinguish it from
      # background-position by preceding it with a backslash. In this case we also need to
      # have a background-position property, so we set it if it's missing.
      # http://www.w3schools.com/cssref/css3_pr_background.asp
      if (declaration = declarations['background-size']) && !declaration.important
        declarations['background-position'] ||= '0% 0%'
        declaration.value = "/ #{declaration.value}"
      end

      create_shorthand_properties! BACKGROUND_PROPERTIES, 'background'
    end

    # Combine border-color, border-style and border-width into border
    # Should be run after create_dimensions_shorthand!
    #
    # TODO: this is extremely similar to create_background_shorthand! and should be combined
    def create_border_shorthand! # :nodoc:
      return unless combinable?(BORDER_STYLE_PROPERTIES)

      important = declarations['border-width'].important
      values = BORDER_STYLE_PROPERTIES.filter_map do |property|
        declaration = declarations[property]
        # can't merge if any value contains a space (i.e. has multiple values)
        # we temporarily remove any spaces after commas for the check (inside rgba, etc...)
        next if /\s/.match?(declaration.value.gsub(/,\s/, ',').strip)

        declaration.value
      end

      return if values.size != BORDER_STYLE_PROPERTIES.size

      BORDER_STYLE_PROPERTIES.each do |property|
        declarations.delete(property)
      end

      declarations['border'] = Declarations::Value.new(values.join(' '), important: important)
    end

    # Looks for long format CSS dimensional properties (margin, padding, border-color, border-style and border-width)
    # and converts them into shorthand CSS properties.
    def create_dimensions_shorthand! # :nodoc:
      return if declarations.size < NUMBER_OF_DIMENSIONS

      DIMENSIONS.each do |property, dimensions|
        # All four dimensions must be present
        next unless combinable?(dimensions)

        important = declarations[dimensions.first].important
        top, right, bottom, left = dimensions.map { |dimension| declarations[dimension].value }
        values = {top: top, right: right, bottom: bottom, left: left}

        new_value = values.values_at(*compute_dimensions_shorthand(values)).join(' ').strip
        declarations[property] = Declarations::Value.new(new_value, important: important) unless new_value.empty?

        # Delete the longhand values
        dimensions.each { |d| declarations.delete(d) }
      end
    end

    # Looks for long format CSS font properties (e.g. <tt>font-weight</tt>) and
    # tries to convert them into a shorthand CSS <tt>font</tt> property.  All
    # font properties must be present in order to create a shorthand declaration.
    def create_font_shorthand! # :nodoc:
      # a font that could not be expanded has to keep its position
      return if declarations['font']
      return unless combinable?(FONT_STYLE_PROPERTIES)

      important = declarations['font-size'].important
      values = FONT_STYLE_PROPERTIES.map { |property| declarations[property].value }

      # keywords like inherit are only valid as the value of the whole shorthand
      if values.any?(CSS_WIDE_KEYWORDS_RX)
        return if values.uniq.size > 1

        FONT_STYLE_PROPERTIES.each { |prop| declarations.delete(prop) }
        declarations['font'] = Declarations::Value.new(values.first, important: important)
        return
      end

      new_value = +''
      ['font-style', 'font-variant', 'font-weight'].each do |property|
        unless declarations[property].value == 'normal'
          new_value << declarations[property].value << ' '
        end
      end

      new_value << declarations['font-size'].value

      unless declarations['line-height'].value == 'normal'
        new_value << '/' << declarations['line-height'].value
      end

      new_value << ' ' << declarations['font-family'].value

      declarations['font'] = Declarations::Value.new(new_value.gsub(/\s+/, ' '), important: important)

      FONT_STYLE_PROPERTIES.each { |prop| declarations.delete(prop) }
    end

    # Looks for long format CSS list-style properties (e.g. <tt>list-style-type</tt>) and
    # converts them into a shorthand CSS <tt>list-style</tt> property.
    #
    # Leaves properties declared !important alone.
    def create_list_style_shorthand! # :nodoc:
      create_shorthand_properties! LIST_STYLE_PROPERTIES, 'list-style'
    end

  private

    attr_accessor :declarations

    # All properties must be present, and a shorthand is !important for all of them or for none
    def combinable?(properties)
      return false unless (first = declarations[properties.first])

      properties.all? do |property|
        (declaration = declarations[property]) && declaration.important == first.important
      end
    end

    def compute_dimensions_shorthand(values)
      # All four sides are equal, returning single value
      return [:top] if values[:top] == values[:right] && values[:right] == values[:bottom] && values[:bottom] == values[:left]

      # `/* top | right | bottom | left */`
      return DIMENSION_DIRECTIONS if values[:left] != values[:right]

      # Vertical are the same & horizontal are the same, `/* vertical | horizontal */`
      return [:top, :left] if values[:top] == values[:bottom]

      [:top, :left, :bottom]
    end

    def parse_declarations!(block) # :nodoc:
      self.declarations = Declarations.new

      return unless block

      pending = nil
      block.split(SEMICOLON) do |segment|
        if pending
          # append in place and only scan the new segment, to stay linear
          pending << SEMICOLON << segment
          next unless segment.include?(RPAREN)

          decs = pending
          pending = nil
        elsif unmatched_open_parenthesis?(segment)
          # Semicolon happened within parenthesis, so it is a part of the value
          # the rest of the value is in the next segment
          pending = segment.dup
          next
        else
          decs = segment
        end

        next unless (colon = decs.index(COLON))

        property = decs[0, colon]
        value = decs[colon + 1, decs.length]
        property.strip!
        value.strip!
        # casecmp? case-folds both strings, allocating two of them per declaration
        next if property.empty? || value.empty? || value.casecmp(IMPORTANT).zero?

        add_declaration!(property, value.freeze)
      end
    end

    def unmatched_open_parenthesis?(declarations)
      (lparen_index = declarations.index(LPAREN)) && !declarations.index(RPAREN, lparen_index)
    end

    #--
    # TODO: way too simplistic
    #++
    def parse_selectors!(selectors) # :nodoc:
      @selectors = selectors.split(',').map! do |s|
        s.gsub!(/\s+/, ' ')
        s.strip!
        s
      end
    end

    # Longhand values of <tt>[style || variant || weight] size[/line-height] family</tt>,
    # or nil when the value does not have this form.
    def parse_font_shorthand(value)
      # reset properties to 'normal' per http://www.w3.org/TR/CSS21/fonts.html#font-shorthand
      font_props = {
        'font-style' => 'normal',
        'font-variant' => 'normal',
        'font-weight' => 'normal'
      }

      parts = split_value_preserving_function_whitespace(value)

      while (part = parts.shift)
        case part
        when /\Anormal\z/i then next
        when /\A(?:italic|oblique)\z/i then font_props['font-style'] = part
        when /\Asmall-caps\z/i then font_props['font-variant'] = part
        when /\A(?:[1-9]\d*|bold|bolder|lighter)\z/i then font_props['font-weight'] = part
        else break
        end
      end

      return unless part && FONT_SIZE_RX.match?(part)

      size, line_height = split_font_size(part)

      # handle spaces around the slash, e.g. 14px / 16px
      line_height = parts.shift[1..] if line_height.nil? && parts.first&.start_with?('/')
      line_height = parts.shift if line_height&.empty?

      return if parts.empty?

      font_props['font-size'] = size
      font_props['line-height'] = line_height || 'normal'
      font_props['font-family'] = parts.join(' ')
      font_props
    end

    # Split at the first slash that is not part of a function like calc()
    def split_font_size(value)
      depth = 0
      value.each_char.with_index do |char, i|
        case char
        when '(' then depth += 1
        when ')' then depth -= 1
        when '/' then return [value[0, i], value[(i + 1)..]] if depth.zero?
        end
      end

      [value, nil]
    end

    def split_value_preserving_function_whitespace(value)
      # hostile values can still hit the regexp timeout, then split without protecting functions
      split_value =
        begin
          value.gsub(RE_FUNCTIONS) do |c|
            c.gsub!(/\s+/, WHITESPACE_REPLACEMENT)
            c
          end
        rescue Regexp::TimeoutError
          value
        end

      matches = split_value.strip.split(/\s+/)

      matches.each do |c|
        c.gsub!(WHITESPACE_REPLACEMENT, ' ')
      end
    end
  end
end
