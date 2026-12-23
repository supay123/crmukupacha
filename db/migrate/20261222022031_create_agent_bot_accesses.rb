class CreateAgentBotAccesses < ActiveRecord::Migration[8.0]
  def change
    create_table :agent_bot_accesses do |t|
      t.references :agent_bot, null: false, index: false
      t.references :account, null: false, index: true
      t.timestamps
    end

    add_index :agent_bot_accesses, [:agent_bot_id, :account_id], unique: true
  end
end
