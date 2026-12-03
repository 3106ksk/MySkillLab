class InsightsController < ApplicationController
  def index
    @insights = current_user.insights.where(kind: insight_params[:kind] || "went_well").includes(:study_record).order(created_at: :desc)
    @learning_skill = current_user.learning_skills.build
  end

  def destroy
    insight = current_user.insights.find(params[:id])
    insight.destroy!

    redirect_to insights_path(kind: insight.kind), success: t(".success"), status: :see_other
  end

  private

  def insight_params
    params.permit(:kind)
  end
end
