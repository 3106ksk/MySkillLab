require "rails_helper"

RSpec.describe "LearningSkills", type: :request do
  describe "GET /learning_skills" do
    it "ログインユーザーの学習スキルだけを新しい順に表示する" do
      user = create(:user)
      sign_in(user)
      create(:learning_skill, user: user, name: "前からある工夫")
      create(:learning_skill, user: user, name: "最近の工夫")
      create(:learning_skill, name: "他の人の工夫")

      get learning_skills_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("最近の工夫", "前からある工夫")
      expect(response.body).not_to include("他の人の工夫")
      expect(response.body.index("最近の工夫")).to be < response.body.index("前からある工夫")
    end
  end

  describe "POST /learning_skills" do
    it "他ユーザーと同じ名前でも登録でき、気づきの画面に戻って登録成功の通知を出す" do
      other_user = create(:user)
      create(:learning_skill, user: other_user, name: "復習5分")
      user = create(:user)
      sign_in(user)

      before_count = user.learning_skills.count

      post learning_skills_path,
           params: { learning_skill: { name: "復習5分" } }

      expect(user.learning_skills.count).to eq(before_count + 1)
      expect(user.learning_skills.last.name).to eq("復習5分")
      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(insights_path)
      expect(flash[:success]).to eq(I18n.t("learning_skills.create.success"))
    end

    it "同じ名前の Tips がある場合は登録せず、422で気づきの一覧とエラー付きフォームを表示する" do
      user = create(:user)
      create(:learning_skill, user: user, name: "復習5分")
      study_record = create(:study_record, user: user, status: :evaluated, rank: :a, actual_seconds: 20.minutes)
      create(:insight, study_record: study_record, kind: "went_well", body: "よかったことの気づき")
      create(:insight, study_record: study_record, kind: "to_improve", body: "次への改善点の気づき")
      other_study_record = create(:study_record, user: create(:user), status: :evaluated, rank: :a, actual_seconds: 20.minutes)
      create(:insight, study_record: other_study_record, kind: "went_well", body: "他の人の気づき")
      sign_in(user)

      before_count = user.learning_skills.count

      post learning_skills_path,
           params: { learning_skill: { name: "復習5分" } }

      expect(user.learning_skills.count).to eq(before_count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("よかったことの気づき")
      expect(response.body).not_to include("次への改善点の気づき")
      expect(response.body).not_to include("他の人の気づき")
      error = response.parsed_body.at_css("#learning-skill-name-error")
      expect(error&.text).to eq(I18n.t("insights.tip_form.name_errors.taken"))
      name_input = response.parsed_body.at_css("input[name='learning_skill[name]']")
      expect(name_input["value"]).to eq("復習5分")
    end

    it "同時送信でDBの一意制約に当たった場合は、気づきの画面に戻って同じ名前があることを通知する" do
      user = create(:user)
      sign_in(user)
      allow_any_instance_of(LearningSkill).to receive(:save).and_raise(ActiveRecord::RecordNotUnique)

      post learning_skills_path,
           params: { learning_skill: { name: "復習5分" } }

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(insights_path)
      expect(flash[:danger]).to eq(I18n.t("learning_skills.create.danger"))
    end
  end
end
