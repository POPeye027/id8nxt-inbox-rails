require "minitest/autorun"
require "minitest/mock"
require_relative "../app/services/open_ai_draft"

class OpenAiDraftTest < Minitest::Test
  def test_structured_request_uses_only_one_ticket_and_disables_storage
    response = Net::HTTPOK.new("1.1", "200", "OK")
    response.define_singleton_method(:body) { JSON.generate(status: "completed", output: [{ content: [{ type: "output_text", text: JSON.generate(draft: "SR-40087 is scheduled for 2026-12-12, 14:00-17:00. Please verify the current status.") }] }]) }
    http = Object.new
    http.define_singleton_method(:request) do |request|
      payload = JSON.parse(request.body)
      raise "Stored response" unless payload.fetch("store") == false
      raise "Wrong model" unless payload.fetch("model") == OpenAiDraft::MODEL
      input = JSON.parse(payload.fetch("input"))
      raise "Sent unrelated ticket" unless input.fetch("ticket_facts").fetch("ticket") == "SR-40087"
      response
    end
    Net::HTTP.stub(:start, ->(*args, **kwargs, &block) { block.call(http) }) do
      draft = OpenAiDraft.new(key: "test-key").call(message: { "subject" => "Status", "body" => "SR-40087 status?" }, ticket: { "ticket" => "SR-40087", "status" => "scheduled", "visit_date" => "2026-12-12", "slot" => "14:00-17:00" }, export_time: "2026-12-11T07:00:00+05:30")
      assert_includes draft, "SR-40087"
    end
  end

  def test_draft_mentioning_an_agent_check_is_rejected
    response = Net::HTTPOK.new("1.1", "200", "OK")
    response.define_singleton_method(:body) { JSON.generate(status: "completed", output: [{ content: [{ type: "output_text", text: JSON.generate(draft: "SR-40087 is scheduled for 2026-12-12, 14:00-17:00. An agent will check the current status.") }] }]) }
    http = Object.new
    http.define_singleton_method(:request) { |_| response }
    Net::HTTP.stub(:start, ->(*args, **kwargs, &block) { block.call(http) }) do
      assert_raises(OpenAiDraft::InvalidDraft) do
        OpenAiDraft.new(key: "test-key").call(message: { "subject" => "Status", "body" => "SR-40087 status?" }, ticket: { "ticket" => "SR-40087", "status" => "scheduled", "visit_date" => "2026-12-12", "slot" => "14:00-17:00" }, export_time: "2026-12-11T07:00:00+05:30")
      end
    end
  end
end
