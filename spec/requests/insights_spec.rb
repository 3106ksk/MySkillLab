require "rails_helper"

RSpec.describe "Insights", type: :request do
  describe "GET /insights" do
    it "ログインユーザーの気づきだけを表示する" do
      user = create(:user)
      other_user = create(:user)
      study_record = create(:study_record, user: user, status: :evaluated, rank: :a, actual_seconds: 20.minutes)
      other_study_record = create(:study_record, user: other_user, status: :evaluated, rank: :a, actual_seconds: 20.minutes)
      create(:insight, study_record: study_record, kind: "went_well", body: "自分の気づき")
      create(:insight, study_record: other_study_record, kind: "went_well", body: "他の人の気づき")
      sign_in(user)

      get insights_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("自分の気づき")
      expect(response.body).not_to include("他の人の気づき")
    end

    it "気づきを新しい順に表示する" do
      user = create(:user)
      goal = create(:goal, user: user)
      older_study_record = create(:study_record, user: user, goal: goal, status: :evaluated, rank: :a, actual_seconds: 20.minutes)
      newer_study_record = create(:study_record, user: user, goal: goal, status: :evaluated, rank: :a, actual_seconds: 20.minutes)
      create(:insight, study_record: older_study_record, kind: "went_well", body: "前に書いた気づき", created_at: 2.days.ago)
      create(:insight, study_record: newer_study_record, kind: "went_well", body: "最近書いた気づき", created_at: 1.day.ago)
      sign_in(user)

      get insights_path

      expect(response).to have_http_status(:ok)
      bodies = response.body.scan(/最近書いた気づき|前に書いた気づき/)
      expect(bodies).to eq([ "最近書いた気づき", "前に書いた気づき" ])
    end

    context "よかったこと・次への改善点を切り替えるとき" do
      let(:user) { create(:user) }

      before do
        study_record = create(:study_record, user: user, status: :evaluated, rank: :a, actual_seconds: 20.minutes)
        create(:insight, study_record: study_record, kind: "went_well", body: "よかったことの気づき")
        create(:insight, study_record: study_record, kind: "to_improve", body: "次への改善点の気づき")
        sign_in(user)
      end

      it "kind=went_well のとき、よかったことだけを表示する" do
        get insights_path(kind: "went_well")

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("よかったことの気づき")
        expect(response.body).not_to include("次への改善点の気づき")
      end

      it "kind=to_improve のとき、次への改善点だけを表示する" do
        get insights_path(kind: "to_improve")

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("次への改善点の気づき")
        expect(response.body).not_to include("よかったことの気づき")
      end

      it "kind が無いとき、よかったことだけを表示する" do
        get insights_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("よかったことの気づき")
        expect(response.body).not_to include("次への改善点の気づき")
      end
    end

    it "気づきごとに、学習した日付・学習内容・本文を表示する" do
      user = create(:user)
      study_record = create(
        :study_record,
        user: user,
        status: :evaluated,
        rank: :a,
        actual_seconds: 20.minutes,
        activity: "英単語を10個復習",
        started_at: Time.zone.local(2026, 11, 20, 9, 0)
      )
      create(:insight, study_record: study_record, kind: "went_well", body: "朝は集中できた", created_at: Time.zone.local(2026, 11, 25, 9, 0))
      sign_in(user)

      get insights_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("朝は集中できた")
      expect(response.body).to include("英単語を10個復習")
      expect(response.body).to include("11/20")
      expect(response.body).not_to include("11/25")
    end

    context "気づきが0件の時" do
      let(:user) { create(:user) }

      before do
        study_record = create(:study_record, user: user, status: :evaluated, rank: :a, actual_seconds: 20.minutes)
        create(:insight, study_record: study_record, kind: "went_well", body: "よかったことの気づき")
        sign_in(user)
      end

      it "専用メッセージを表示する" do
        get insights_path(kind: "to_improve")

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("学習のあと、評価の画面で書いた気づきがここに並びます")
      end

      it "専用メッセージを表示しない" do
        get insights_path(kind: "went_well")

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include("学習のあと、評価の画面で書いた気づきがここに並びます")
      end
    end
  end

  describe "DELETE /insights/:id" do
    it "自分の気づきを1つだけ削除し、削除した気づきのタブに戻って通知する" do
      user = create(:user)
      study_record = create(:study_record, user: user, status: :evaluated, rank: :a, actual_seconds: 20.minutes)
      went_well = create(:insight, study_record: study_record, kind: "went_well", body: "よかったことの気づき")
      to_improve = create(:insight, study_record: study_record, kind: "to_improve", body: "次への改善点の気づき")
      sign_in(user)

      delete insight_path(to_improve)

      expect(user.insights).to contain_exactly(went_well)
      expect(StudyRecord.exists?(study_record.id)).to be(true)
      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(insights_path(kind: "to_improve"))
      expect(flash[:success]).to eq(I18n.t("insights.destroy.success"))
    end

    it "他の人の気づきは削除せず、404を返す" do
      other_study_record = create(:study_record, user: create(:user), status: :evaluated, rank: :a, actual_seconds: 20.minutes)
      other_insight = create(:insight, study_record: other_study_record, kind: "went_well", body: "他の人の気づき")
      sign_in(create(:user))

      delete insight_path(other_insight)

      expect(response).to have_http_status(:not_found)
      expect(Insight.exists?(other_insight.id)).to be(true)
    end
  end
end
