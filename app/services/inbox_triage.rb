require "json"
require_relative "open_ai_draft"

class InboxTriage
  def initialize(path, drafter: nil)
    @data = JSON.parse(File.read(path))
    @drafter = drafter
  end

  def call
    export = @data.fetch("open_tickets_export")
    tickets = export.fetch("tickets").to_h { |ticket| [ticket.fetch("ticket"), ticket] }
    seen = []
    @data.fetch("inbox").map do |message|
      text = "#{message.fetch('subject')} #{message.fetch('body')}"
      ids = text.scan(/\bSR[-\s]*(\d{5})\b/i).flatten.map { |n| "SR-#{n}" }.uniq
      id = ids.one? ? ids.first : nil
      item = { message: message, ticket: id, route: "Human review", priority: "Normal", reason: nil, draft: nil, draft_source: nil }
      lower = text.downcase

      reason, priority = if lower.match?(/burning|smoke|fire|shock/)
        ["Possible appliance safety issue", "Urgent"]
      elsif lower.match?(/rude|extra in cash|consumer forum/)
        ["Conduct complaint or threatened escalation", "Urgent"]
      elsif lower.include?("aadhaar") || (lower.include?("attaching") && lower.include?("document"))
        ["Identity document or attachment needs secure handling", "Urgent"]
      elsif ids.length > 1 || (text.match?(/\bSR[-\s]*\d+\b/i) && id.nil?)
        ["Ticket reference is ambiguous or malformed", "Normal"]
      elsif id && seen.include?(id)
        ["Repeat message on the same ticket; check the conversation", "High"]
      elsif lower.match?(/refund|returned|cancel/)
        ["Refund or cancellation requires a system action", "Normal"]
      elsif lower.include?("invoice") && lower.include?("payment")
        ["Supplier payment request belongs with accounts", "Normal"]
      elsif lower.match?(/partnership|platform/)
        ["Sales enquiry, not customer support", "Low"]
      elsif lower.include?("installation") && id.nil?
        ["New booking needs availability and policy check", "Normal"]
      elsif id.nil?
        ["No service ticket reference", "Normal"]
      elsif !tickets.key?(id)
        ["Ticket absent from the supplied export; verify in live system", "Normal"]
      else
        [nil, nil]
      end

      if reason
        item[:reason], item[:priority] = reason, priority
      else
        ticket = tickets.fetch(id)
        detail = case ticket.fetch("status")
        when "scheduled" then "scheduled for #{ticket.fetch('visit_date')} during #{ticket.fetch('slot')}"
        when "awaiting_part" then "waiting for a part; no visit date is shown"
        when "unassigned" then "not yet assigned to a technician; no visit date is shown"
        end
        if detail
          item[:route] = "Draft for approval"
          item[:reason] = "Matched #{id} in the #{export.fetch('exported_at')} ticket export"
          item[:draft] = "Hello, our available record shows #{id} as #{detail}."
          item[:draft_source] = "Rule template"
          if @drafter
            begin
              item[:draft] = @drafter.call(message: message, ticket: ticket, export_time: export.fetch("exported_at"))
              item[:draft_source] = "GPT (#{OpenAiDraft::MODEL})"
            rescue OpenAiDraft::InvalidDraft
              item[:draft_source] = "Rule template (GPT draft failed fact check)"
            end
          end
        else
          item[:reason] = "Ticket status needs a person to interpret"
        end
      end
      seen << id if id
      item
    end
  end
end
