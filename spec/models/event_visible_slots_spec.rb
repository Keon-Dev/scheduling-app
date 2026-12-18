require "rails_helper"

# 画面のグリッドに出す候補を決める判定（db_design.md 補足5-1）
RSpec.describe Event, "#visible_slots", type: :model do
  let(:event) { create(:event) }

  # 日本時間の日時で候補を作る
  def slot_at(month, day, hour, minutes: 60)
    start_at = Time.zone.local(2026, month, day, hour)
    create(:slot, event: event, start_at: start_at, end_at: start_at + minutes.minutes)
  end

  def hide_date(month, day)
    create(:event_hidden_axis, event: event, hidden_date: Date.new(2026, month, day))
  end

  def hide_time_band(start_time, end_time)
    create(:event_hidden_axis, :time_band, event: event, hidden_start_time: start_time, hidden_end_time: end_time)
  end

  it "何も隠していなければ、全部の候補が出る" do
    slots = [ slot_at(6, 20, 10), slot_at(6, 21, 10) ]
    expect(event.visible_slots).to match_array(slots)
  end

  it "開始日時の早い順に並ぶ" do
    later = slot_at(6, 21, 10)
    earlier = slot_at(6, 20, 10)
    expect(event.visible_slots).to eq([ earlier, later ])
  end

  describe "日付を隠したとき" do
    it "その日の候補が出なくなり、他の日は出る" do
      hidden = slot_at(6, 21, 10)
      shown = slot_at(6, 22, 10)
      hide_date(6, 21)
      expect(event.visible_slots).to eq([ shown ])
      expect(event.visible_slots).not_to include(hidden)
    end

    it "日付は日本時間で照合する。日本時間の 0:00 の候補は、その日として隠れる" do
      # 日本時間 6/21 0:00 は UTC では 6/20 15:00。UTC の日付で照合すると 6/20 になってしまう
      hidden = slot_at(6, 21, 0)
      shown = slot_at(6, 20, 23)
      hide_date(6, 21)
      expect(event.visible_slots).to eq([ shown ])
      expect(event.visible_slots).not_to include(hidden)
    end
  end

  describe "時間帯を隠したとき" do
    it "全部の日の、その時間帯の候補が出なくなる" do
      slot_at(6, 20, 12)
      slot_at(6, 21, 12)
      shown = slot_at(6, 20, 13)
      hide_time_band("12:00", "13:00")
      expect(event.visible_slots).to eq([ shown ])
    end

    it "開始と終了の両方が一致した候補だけ隠れる。開始だけ同じで幅が違う候補は残る" do
      hidden = slot_at(6, 20, 12, minutes: 60)
      shown = slot_at(6, 21, 12, minutes: 15)
      hide_time_band("12:00", "13:00")
      expect(event.visible_slots).to eq([ shown ])
      expect(event.visible_slots).not_to include(hidden)
    end
  end

  describe "日付と時間帯の両方を隠したとき" do
    it "どちらかに当たる候補は出ない" do
      slot_at(6, 21, 10)
      slot_at(6, 22, 12)
      shown = slot_at(6, 22, 10)
      hide_date(6, 21)
      hide_time_band("12:00", "13:00")
      expect(event.visible_slots).to eq([ shown ])
    end

    it "日付だけを戻しても、時間帯の非表示は効き続ける" do
      date_record = hide_date(6, 21)
      hide_time_band("12:00", "13:00")
      slot_at(6, 21, 12)
      back = slot_at(6, 21, 10)
      date_record.destroy
      expect(event.reload.visible_slots).to eq([ back ])
    end
  end

  it "別のイベントで隠した日付や時間帯は、影響しない" do
    shown = slot_at(6, 21, 12)
    other = create(:event)
    create(:event_hidden_axis, event: other, hidden_date: Date.new(2026, 6, 21))
    create(:event_hidden_axis, :time_band, event: other, hidden_start_time: "12:00", hidden_end_time: "13:00")
    expect(event.visible_slots).to eq([ shown ])
  end
end
