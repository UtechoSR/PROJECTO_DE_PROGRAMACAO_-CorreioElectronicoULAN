class MailingList < Sequel::Model(:mailing_lists)
  many_to_one :profile
  many_to_many :members,
    class: :Account,
    join_table: :memberships,
    left_key: :mailing_list_id,
    right_key: :account_id

  def self.by_address(address)
    where(Sequel.function(:lower, :address) => address.to_s.strip.downcase).first
  end
end
