## Ruby CSS Parser CHANGELOG

### Unreleased
* Fix `expand_shorthand!` and `CssParser.merge` dropping space separated `rgb()`/`hsl()` and newer color functions such as `oklch()` and `color-mix()` from `background` and `border` (e.g. `border: 1px solid rgb(0 0 0)` lost its color)

### Version 3.11.0
* Test on ruby 4.1
* Fix `expand_shorthand!` and `CssParser.merge` cutting the position of a `background` after two values (e.g. `url(a.png) right 10px top 20px` became `background-position: right 10px`)
* Fix at-rule statements such as `@namespace url(...);` and `@layer a, b;` becoming part of the next rule's selector
* Fix `expand_shorthand!` and `CssParser.merge` raising `ArgumentError` for parentheses inside a function (e.g. `margin: calc((1em + 2px) / 2)`)

### Version 3.10.0
* Fix expanding `list-style` when the image file name contains a keyword (e.g. `url(circle.png)` became `list-style-type: circle` and `url(.png)`)
* Fix `expand_shorthand!` dropping 4 and 8 digit hex colors with alpha (e.g. `#ffffff80`) from `background` and `border`
* Fix `expand_shorthand!` taking a `0` at the end of a colour for the width of a `border` (e.g. `border: solid #000 1px` became `border-width: 0` without a colour)
* Fix `expand_shorthand!` and `CssParser.merge` changing the meaning of `font`: sizes without a leading zero (`.9rem` became `9rem`), spaces before the slash (`12px / 1.5 Arial` became `font-family: 1.5, Arial`), unquoted families with spaces, `inherit`; a `font` without equivalent longhand declarations (e.g. `caption`) is kept

### Version 3.9.0
* Fix quadratic parsing of `@media` preludes with many `)` (GHSA-2vfj-fhgw-27g2)
* Limit remote stylesheets to 5 MiB after decompression, raising `RemoteFileError` when exceeded (GHSA-7rpm-64v2-9pw9)
* Fix `CssParser.calculate_specificity` counting a `#` or `.` in a quoted attribute value as an ID or a class (e.g. `a[href="#top"]` got 111 instead of 11)
* Fix `expand_shorthand!` dropping `0` and lengths in `rem`, `vw`, `vh`, `vmin` and `vmax` from the position and size of a `background` (e.g. `url(a.png) 0 -20px` became `background-position: -20px`)

### Version 3.8.0
* Fix `CssParser.merge` and `RuleSet#create_shorthand!` dropping `!important` from `margin`, `padding`, `border` and `font` (e.g. `margin: 0 !important` became `margin: 0`)

### Version 3.7.0
* Fix exponential backtracking of `RE_STRING` on unclosed quoted strings (GHSA-2pj9-fq5m-29hg)
* Fix quadratic parsing of declarations with an open parenthesis and many semicolons (CVE-2026-152881)
* Fix `@import` containment in `base_dir` being bypassable via symlinks pointing outside of the import root (GHSA-hf2p-p54j-m3gq)

### Version 3.6.0
* Speedup matching by skiping unused specificity in find_by_selector, to_s and to_h

### Version 3.5.0
* Fix `CssParser.convert_uris` keeping the optional white space inside `url( ... )` in the converted URI (e.g. `url( 'a.png' )` became `url('http://example.org/ a.png ')`)

### Version 3.4.0
* Speed up `RuleSet::Declarations#to_s` ~20x: its clean-up regexp matched the empty string at every character (`[\n\r\f\t]*`), making `gsub!` replace at every position; the unreachable `\s+$` branch is dropped, output unchanged
* Allocate less in `RuleSet`: skip the downcased copy of already normalized property names, and build dimension shorthands without enumerators
* Allocate less when expanding and creating dimension shorthands, and skip the colour regexp on values without a comma
* Return already sanitized media types as-is from `sanitize_media_query`, and allocate less when splitting selectors and counting ids
* Allocate less than half the objects when parsing and serializing declarations: values are copied only when they need cleaning, and hashes are iterated without building `[key, value]` pairs

### Version 3.3.0
* Fix Arbitrary local-file read via attacker-controlled `@import`

### Version 3.2.0
* Fix ReDoS hang when expanding dimension shorthands containing unclosed CSS functions (e.g. `margin: x() calc(aaaa...)`): RE_FUNCTIONS now uses possessive quantifiers plus a 10ms regexp timeout with fallback to plain whitespace splitting

### Version 3.1.0
* `Parser#load_uri!` accepts an `integrity:` option (Subresource Integrity, https://www.w3.org/TR/SRI/) to verify a fetched remote stylesheet before it is parsed

### Version 3.0.0
* Harden read_remote_file, use `allow_local_network: true` and `allow_file_uris: true` to bypass

### Version 2.2.0
* Accept CSS `<number>` values with an omitted integer part (e.g. `.1`) inside `rgb()`/`rgba()`/`hsl()`/`hsla()`. Previously `RE_COLOUR_NUMERIC` and `RE_COLOUR_NUMERIC_ALPHA` required at least one digit before the decimal point, which caused colours such as `rgba(0,0,0,.1)` to be silently dropped during shorthand expansion (`background-color` from `background:`, `border-*-color` from `border:`).

### Version 2.1.0
* Validate ssl when pulling files via https

### Version 2.0.0
* Drop ruby <3.2, fix a memory leak

### Version v1.21.1

* Prefer `!important` rules over non-`!important` rules in the same ruleset
* Minor performance improvements

### Version v1.21.0

* Minor performance improvements

### Version v1.20.0

* Remove `iconv` conditional require

### Version v1.19.1

* Fix error when parsing values consisting of `!important` only

### Version v1.19.0

* Deprecate `load_uri!`, `load_file!` and `load_string!` positional arguments over keyword argument
* Deprecate `add_rule!` (positional arguments)and `add_rule_with_offsets!` for `add_rule!` (keyword argument)
* RuleSet initialize now takes keyword argument, positional arguments are still supported but deprecated
* Removed OffsetAwareRuleSet, it's a RuleSet with optional attributes filename and offset
* Improved performance of block parsing by using StringScanner
* Improve `RuleSet#parse_declarations!` performance by using substring search istead of regexps
* Fix error when parsing values consisting of `!important` only

### Version v1.18.0

 * Drop Ruby 2.7 compatibility for parity with Premailer [#149](https://github.com/premailer/css_parser/pull/149)

### Version v1.17.1

 * Improve security by using `File.read` instead of `IO.read` [#149](https://github.com/premailer/css_parser/pull/149)

### Version v1.17.0

 * Added `user_agent` as an option to Parser [#146](https://github.com/premailer/css_parser/pull/146)

### Version v1.16.0

 * Fix parsing space-less media query features like `@media(width:123px)` [#141](https://github.com/premailer/css_parser/pull/141)

### Version v1.15.0

 * Fix parsing background shorthands in ruby 3.2 [#140](https://github.com/premailer/css_parser/pull/140)

### Version v1.14.0

 * Fix parsing of multiline URL values for rule sets [#97](https://github.com/premailer/css_parser/pull/97)

### Version v1.13.0

 * Drop suppor for EOL ruby versions
 * fix regex deprecation

### Version v1.12.0

 * Improve exception message for missing value [#131](https://github.com/premailer/css_parser/pull/131)
 * `:rule_set_exceptions` option added [#132](https://github.com/premailer/css_parser/pull/132)

### Version 1.11.0

 * Do not combine border styles width/color/style are not all present

### Version 1.10.0

 * Allow CSS functions to be used in CssParser::RuleSet#expand_dimensions_shorthand! [#126](https://github.com/premailer/css_parser/pull/126)

### Version 1.9.0

 * Misc cleanup [#122](https://github.com/premailer/css_parser/pull/122)

### Version 1.8.0

 * Internal refactoring around ruleset [diff](https://github.com/premailer/css_parser/compare/v1.7.1...v1.8.0)

### Version 1.7.1

 * Force UTF-8 encoding; do not strip out UTF-8 chars. [#106](https://github.com/premailer/css_parser/pull/106)

### Version 1.7.0

 * No longer support ruby versions 1.9 2.0 2.1
 * Memory allocation improvements

### Version 1.6.0

 * Handles font-size/ line-height shorthand with spaces

### Version 1.5.0

 * Extended color keywords support (https://www.w3.org/TR/css3-color/).
 * `remove_rule_set!` method added.
 * `:capture_offsets` feature added.

### Version 1.4.10

 * Include uri in RemoteFileError message.
 * Prevent to convert single declarations to their respective shorthand.
 * Fix Ruby warnings.

### Version 1.4.9

 * Support for vrem, vh, vw, vmin, vmax and vm box model units.
 * Replace obsolete calls with actual ones.
 * Fix some Ruby warnings.

### Version 1.4.8

 * Allow to get CSS rules as Hash using `to_hash` method.
 * Updates to support Ruby 1.9 and JRuby.
 * utf-8 related update.

### Version 1.4.7

 * background-position shorthand fix.

### Version 1.4.6

 * Normalize whitespace in selectors and queries.
 * Strip spaces from keys.
 * More checks on ordering.

### Version 1.4.5

 * Maintenance release.

### Version 1.4.4

 * More robust redirection handling, refs #47.

### Version 1.4.3

 * Look for redirects, MAX_REDIRECTS set to 3, refs #36.
 * Fix border style expanding, refs #58.
 * load_string! described, refs #70.

### Version 1.4.2

 * Ship license with package, refs #69.

### Version 1.4.1

 * Fix background shorthands, refs #66.

### Version 1.4.0

 * Add support for background-size in the shorthand property @mitio

### Version 1.3.6

 * Fix bug not setting general rules after media query @jievans.
 * We doesn't support Ruby 1.8 anymore.
 * Run tests on Ruby 2.0 and Ruby 2.1.
 * Respect the :import option.

### Version 1.3.5

 * Use URI#request_uri instead of URI#path @duckinator.
 * Media_query_support @mzsanford
 * Don't require open-uri @aripollak
 * Symbols not sortable on 1.8.7 @morten
 * Improve create_dimensions_shorthand performance @aaronjensen
 * Fixes hash ordering in tests @morten

### Version 1.3.4

 * Enable code highlighting for tests @grosser
 * Fix error in media query parsing @smgt
 * Add test to missing cleaning of media type in parsing @smgt

### Version 1.3.3

 * Require version before requiring classes that depend on it @morten

### Version 1.3.2

 * Fix them crazy requires and only define version once @grosser
 * Apply ocd @grosser

### Version 1.3.1

 * More tests (and fixes) for background gradients @fortnightlabs
 * Support declarations with `;` in them @flavorpill
 * Stricter detection of !important @flavorpill

### Version 1.3.0

 * Updates of gem by @grosser
 * Multiple selectors should properly calculate specificity @alexdunae
 * Specificity: The selector with the highest specificity may be in a compound selector statement? @morten
 * Selectors should not be registered with surrounding whitespace. @morten
 * Fix RE_GRADIENT reference @alexdunae
 * Add load_string! method tests @alexdunae
 * Gradient regexp tests @alexdunae
 * Edited rule set @mccuskk

### Version 1.2.6

 * JRuby and Ruby 1.9.3-preview1 compat

### Version 1.2.5

 * Fix merging of multiple !important rules to match the spec

### Version 1.2.3

 * First pass of media query support

### Version 1.2.2

 * Fix merging of multiple !important rules to match the spec

### Version 1.2.1

 * Better border shorthand handling
 * List shorthand handling
 * Malformed URI handling improvements
 * Use Bundler

### Version 1.2.0

 * Specificity improvements
 * RGBA, HSL and HSLA support
 * Bug fixes

### Version 1.1.9

 * Add remove_declaration! to RuleSet

### Version 1.1.8

 * Fix syntax error

### Version 1.1.7

 * Automatically close missing braces at the end of a block

### Version 1.1.6

 * Fix media type handling in add_block! and load_uri!

### Version 1.1.5

 * Fix merging of !important declarations

### Version 1.1.4

 * Ruby 1.9.2 compat

### Version 1.1.3

 * allow limiting by media type in add_block!

### Version 1.1.2

 * improve parsing of malformed declarations
 * improve support for local files
 * added support for loading over SSL
 * added support for deflate

### Version 1.1.1

 * Ruby 1.9 compatibility
 * @import regexp updates
 * various bug fixes

### Version 1.1.0

 * Added support for local @import
 * Better remote @import handling

### Version 1.0.1

 * Fallback for declarations without sort order

### Version 1.0.0

 * Various test fixes and udpate for Ruby 1.9 (thanks to Tyler Cunnion)
 * Allow setting CSS declarations to nil

### Version 0.9

 * Initial version forked from Premailer project

### TODO: Future

 * re-implement caching on CssParser.merge
 * correctly parse http://www.webstandards.org/files/acid2/test.html
