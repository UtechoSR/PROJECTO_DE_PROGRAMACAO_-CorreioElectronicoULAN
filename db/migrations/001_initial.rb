Sequel.migration do
  change do
    create_table?(:profiles) do
      primary_key :id
      String :name, null: false, unique: true
      String :domain, null: false, unique: true
      String :send_to, text: true, null: false, default: '[]'
      String :list_access, null: false, default: 'member'
    end
    create_table?(:accounts) do
      primary_key :id
      String :name, null: false
      String :address, null: false, unique: true
      foreign_key :profile_id, :profiles, null: false
      String :password_hash, null: false
      TrueClass :active, null: false, default: true
      DateTime :created_at, null: false, default: Sequel::CURRENT_TIMESTAMP
    end
    create_table?(:mailing_lists) do
      primary_key :id
      String :name, null: false
      String :address, null: false, unique: true
      String :send_rule, null: false, default: 'staff'
      foreign_key :profile_id, :profiles, null: false
      String :allowed_profile_ids, text: true, null: false, default: '[]'
    end
    create_table?(:memberships) do
      primary_key :id
      unique [:mailing_list_id, :account_id]
      foreign_key :mailing_list_id, :mailing_lists, null: false, on_delete: :cascade
      foreign_key :account_id, :accounts, null: false, on_delete: :cascade
    end
    create_table?(:messages) do
      primary_key :id
      foreign_key :sender_id, :accounts, null: false
      String :subject, null: false, default: ''
      String :body, text: true, null: false
      DateTime :sent_at, null: false, default: Sequel::CURRENT_TIMESTAMP
      foreign_key :reply_to_id, :messages
    end
    create_table?(:deliveries) do
      primary_key :id
      foreign_key :message_id, :messages, null: false, on_delete: :cascade
      foreign_key :account_id, :accounts, null: false, on_delete: :cascade
      String :folder, null: false
      TrueClass :read, null: false, default: false
      TrueClass :deleted, null: false, default: false
      unique [:message_id, :account_id, :folder]
    end
    alter_table(:deliveries) do
      add_index [:account_id, :folder, :deleted]
    end
  end
end
