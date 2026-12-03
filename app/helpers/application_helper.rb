module ApplicationHelper
  def nav_current(*target_controllers)
    "page" if target_controllers.include?(nav_controller_name)
  end

  private

  # Tips の登録に失敗すると、learning_skills#create が気づきの画面（insights/index）を表示する
  def nav_controller_name
    return "insights" if controller_name == "learning_skills" && action_name == "create"

    controller_name
  end
end
