class CreateVisits < ActiveRecord::Migration[8.1]
  def change
    create_table :visits do |t|
      t.datetime :created_at, null: false, default: -> { "CURRENT_TIMESTAMP" }, index: true
    end
  end
end
