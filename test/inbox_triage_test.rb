require "minitest/autorun"
require "minitest/mock"
require_relative "../app/services/inbox_triage"

class InboxTriageTest < Minitest::Test
  def setup
    @results = InboxTriage.new(File.expand_path("../client-inbox.json", __dir__)).call.to_h { |item| [item[:message]["id"], item] }
  end

  def test_all_24_messages_are_present
    assert_equal 24, @results.size
    assert_equal 9, @results.values.count { |item| item[:route] == "Draft for approval" }
  end

  def test_sensitive_and_ambiguous_messages_have_no_draft
    %w[m03 m08 m11 m14 m15 m20 m22].each do |id|
      assert_equal "Human review", @results.fetch(id)[:route]
      assert_nil @results.fetch(id)[:draft]
    end
    assert_equal "SR-40133", @results.fetch("m24")[:ticket]
  end

  def test_model_only_receives_safe_status_messages
    drafter = Object.new
    calls = []
    drafter.define_singleton_method(:call) { |**args| calls << args; "Model draft" }
    results = InboxTriage.new(File.expand_path("../client-inbox.json", __dir__), drafter: drafter).call
    assert_equal 9, results.count { |item| item[:draft] == "Model draft" }
    assert_nil results.find { |item| item[:message]["id"] == "m08" }[:draft]
    assert_equal 9, calls.size
    refute calls.any? { |call| call[:message]["id"] == "m08" }
  end

  def test_invalid_model_draft_falls_back_to_ticket_facts
    drafter = Object.new
    drafter.define_singleton_method(:call) { |**| raise OpenAiDraft::InvalidDraft }
    results = InboxTriage.new(File.expand_path("../client-inbox.json", __dir__), drafter: drafter).call
    assert_equal 9, results.count { |item| item[:draft_source] == "Rule template (GPT draft failed fact check)" }
    assert_includes results.first[:draft], "SR-40112"
    refute_match(/\bagents?\b|एजेंट/i, results.first[:draft])
  end
end
