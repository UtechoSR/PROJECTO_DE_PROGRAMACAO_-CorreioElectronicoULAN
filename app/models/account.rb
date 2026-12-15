class Account < Sequel::Model(:accounts)
  many_to_one :profile

  def self.by_address(address)
    where(Sequel.function(:lower, :address) => address.to_s.strip.downcase).first
  end
end
