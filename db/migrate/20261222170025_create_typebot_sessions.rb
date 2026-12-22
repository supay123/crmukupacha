class CreateTypebotSessions < ActiveRecord::Migration[8.0]
  def change
    create_table :typebot_sessions do |t|
      t.references :conversation, null: false, index: { unique: true }
      t.references :agent_bot, null: false, index: true
      t.string :session_id, null: false
      t.bigint :last_message_id
      t.timestamps
    end
  end
end
