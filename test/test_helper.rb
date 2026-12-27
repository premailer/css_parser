# frozen_string_literal: true

require 'bundler/setup'
require 'maxitest/autorun'
require 'mocha/minitest'
require 'ostruct'
require 'net/http'
require 'webrick'
require 'css_parser'

module AllocationCounting
  def allocations
    skip 'GC.stat(:total_allocated_objects) is MRI only' unless RUBY_ENGINE == 'ruby'

    yield
    GC.disable
    Array.new(3) do
      before = GC.stat(:total_allocated_objects)
      yield
      GC.stat(:total_allocated_objects) - before
    end.min
  ensure
    GC.enable
  end
end

module NetworkRetry
  # Retries a block that talks to a real external host, since those fail intermittently on CI
  def with_network_retries(attempts: 3)
    tries = 0
    begin
      tries += 1
      yield
    rescue CssParser::RemoteFileError
      raise if tries >= attempts

      sleep tries
      retry
    end
  end
end

Minitest::Test.include NetworkRetry
