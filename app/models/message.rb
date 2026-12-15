class Message < Sequel::Model(:messages)
  many_to_one :sender, class: :Account, key: :sender_id
end
