class InsightsController < ApplicationController
  def index
    @insights = current_user.insights.order(created_at: :desc)
  end
end
