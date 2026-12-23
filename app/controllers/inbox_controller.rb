class InboxController < ApplicationController
  def index
    @items = JSON.parse(Rails.root.join("output.json").read).map { |item| item.transform_keys(&:to_sym) }
    @counts = @items.group_by { |item| item[:route] }.transform_values(&:size)
    @urgent_count = @items.count { |item| item[:priority] == "Urgent" }
    @filter = %w[all urgent human drafts].include?(params[:filter]) ? params[:filter] : "all"
    @visible_items = @items.select do |item|
      case @filter
      when "urgent" then item[:priority] == "Urgent"
      when "human" then item[:route] == "Human review"
      when "drafts" then item[:route] == "Draft for approval"
      else true
      end
    end
    @visible_items.sort_by! { |item| [%w[Urgent High Normal Low].index(item[:priority]) || 4, item[:message]["received"]] }
    @selected = @visible_items.find { |item| item[:message]["id"] == params[:id] } || @visible_items.first
  end
end
